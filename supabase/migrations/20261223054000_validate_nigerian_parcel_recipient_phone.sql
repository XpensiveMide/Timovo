alter table public.booking_parcel_recipient_contacts
  add constraint booking_parcel_recipient_phone_ng
  check (recipient_phone ~ '^(\\+234|0)[789][0-9]{9}$');