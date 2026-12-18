-- Keep the customer support RPC category allow-list aligned with the partnership category constraint/UI.
-- This fixes business/fleet partnership cases being rejected by the server-side RPC.
begin;
create or replace function public.customer_open_support_case(p_booking_id uuid,p_category text,p_subject text,p_message text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_user uuid:=auth.uid(); v_case uuid; v_number bigint; v_booking public.bookings%rowtype;
begin
 if v_user is null then raise exception 'Sign in to contact TIMOVO support.'; end if;
 if exists(select 1 from public.admin_users a where a.user_id=v_user) then raise exception 'Administrator accounts cannot open customer support cases.' using errcode='42501'; end if;
 if p_category is null or p_category not in ('trip','payment','account','driver','partnership','safety','other') then raise exception 'Choose a valid support category.'; end if;
 if p_subject is null or char_length(btrim(p_subject)) not between 5 and 120 then raise exception 'Subject must be 5–120 characters.'; end if;
 if p_message is null or char_length(btrim(p_message)) not between 10 and 3000 then raise exception 'Message must be 10–3,000 characters.'; end if;
 if p_booking_id is not null then
  select * into v_booking from public.bookings where id=p_booking_id;
  if not found or (v_booking.customer_id is distinct from v_user and v_booking.driver_id is distinct from v_user) then raise exception 'You can only attach a booking that belongs to your account.' using errcode='42501'; end if;
 end if;
 insert into public.support_cases(user_id,booking_id,category,subject,priority) values(v_user,p_booking_id,p_category,btrim(p_subject),case when p_category='safety' then 'urgent' else 'normal' end) returning id,case_number into v_case,v_number;
 insert into public.support_case_messages(case_id,sender_id,body) values(v_case,v_user,btrim(p_message));
 insert into public.notifications(user_id,notification_type,title,body,booking_id) select a.user_id,'new_support_case','New support case','A new support case #'||v_number::text||' requires attention.',p_booking_id from public.admin_users a;
 return jsonb_build_object('case_id',v_case,'case_number',v_number,'status','open');
end; $$;
commit;
