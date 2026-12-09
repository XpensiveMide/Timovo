create table if not exists public.trip_reviews (
 id uuid primary key default gen_random_uuid(),
 booking_id uuid not null references public.bookings(id) on delete cascade,
 reviewer_id uuid not null references auth.users(id) on delete cascade,
 reviewee_id uuid not null references auth.users(id) on delete cascade,
 rating smallint not null check (rating between 1 and 5),
 comment text check (comment is null or char_length(btrim(comment))<=1000),
 created_at timestamptz not null default now(),
 constraint trip_reviews_one_per_person unique(booking_id,reviewer_id),
 constraint trip_reviews_no_self check(reviewer_id<>reviewee_id)
);
create index if not exists trip_reviews_reviewee_idx on public.trip_reviews(reviewee_id,created_at desc);
alter table public.trip_reviews enable row level security;
drop policy if exists "Reviewers view own trip reviews" on public.trip_reviews;
create policy "Reviewers view own trip reviews" on public.trip_reviews for select to authenticated using(reviewer_id=(select auth.uid()));
drop policy if exists "Reviewees view received trip reviews" on public.trip_reviews;
create policy "Reviewees view received trip reviews" on public.trip_reviews for select to authenticated using(reviewee_id=(select auth.uid()));
drop policy if exists "Admins view trip reviews" on public.trip_reviews;
create policy "Admins view trip reviews" on public.trip_reviews for select to authenticated using(exists(select 1 from public.admin_users a where a.user_id=(select auth.uid())));
grant select on public.trip_reviews to authenticated;
revoke all on public.trip_reviews from anon;
create or replace function public.submit_trip_review(p_booking_id uuid,p_rating integer,p_comment text default null)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid:=auth.uid();
 v_booking public.bookings%rowtype;
 v_reviewee uuid;
 v_id uuid;
begin
 if v_user is null then raise exception 'Sign in to rate a completed trip.'; end if;
 if p_rating is null or p_rating<1 or p_rating>5 then raise exception 'Choose a rating from 1 to 5 stars.'; end if;
 if p_comment is not null and char_length(btrim(p_comment))>1000 then raise exception 'Review must be no longer than 1,000 characters.'; end if;
 select * into v_booking from public.bookings where id=p_booking_id for share;
 if not found or v_booking.status<>'completed' then raise exception 'Only completed trips can be rated.'; end if;
 if v_booking.customer_id=v_user then v_reviewee:=v_booking.driver_id;
 elsif v_booking.driver_id=v_user then v_reviewee:=v_booking.customer_id;
 else raise exception 'Only the passenger or assigned driver can rate this trip.'; end if;
 if v_reviewee is null then raise exception 'This trip has no assigned counterpart to rate.'; end if;
 insert into public.trip_reviews(booking_id,reviewer_id,reviewee_id,rating,comment)
 values(p_booking_id,v_user,v_reviewee,p_rating,nullif(btrim(p_comment),''))
 returning id into v_id;
 return jsonb_build_object('review_id',v_id,'rating',p_rating);
exception when unique_violation then
 raise exception 'You have already rated this trip.';
end;
$function$;
revoke all on function public.submit_trip_review(uuid,integer,text) from public,anon;
grant execute on function public.submit_trip_review(uuid,integer,text) to authenticated;

create or replace function public.notify_trip_review_submitted()
returns trigger language plpgsql security definer set search_path=''
as $function$
begin
 insert into public.notifications(user_id,notification_type,title,body,booking_id)
 values(new.reviewee_id,'trip_review_received','You received a trip rating','A passenger or driver has rated a completed TIMOVO trip ('||new.rating||' out of 5 stars).',new.booking_id);
 return new;
end;
$function$;
revoke all on function public.notify_trip_review_submitted() from public,anon,authenticated;
drop trigger if exists trg_notify_trip_review_submitted on public.trip_reviews;
create trigger trg_notify_trip_review_submitted after insert on public.trip_reviews for each row execute function public.notify_trip_review_submitted();

create or replace function public.get_my_trip_rating_summary()
returns jsonb language plpgsql stable security definer set search_path=''
as $function$
declare v_user uuid:=auth.uid(); v_result jsonb;
begin
 if v_user is null then raise exception 'Sign in required.'; end if;
 select jsonb_build_object('average',round(avg(rating)::numeric,2),'count',count(*))
 into v_result from public.trip_reviews where reviewee_id=v_user;
 return coalesce(v_result,jsonb_build_object('average',null,'count',0));
end;
$function$;
revoke all on function public.get_my_trip_rating_summary() from public,anon;
grant execute on function public.get_my_trip_rating_summary() to authenticated;

