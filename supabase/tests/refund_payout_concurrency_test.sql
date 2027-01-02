\set ON_ERROR_STOP on
-- Two-session integration is orchestrated by the workflow. Session A holds the
-- booking lock while inserting a refund; session B must wait on that same
-- booking lock and then observe the committed refund before payout can proceed.
CREATE TABLE public.timovo_refund_payout_race_booking(id integer PRIMARY KEY);
CREATE TABLE public.timovo_refund_payout_race_request(booking_id integer PRIMARY KEY,status text NOT NULL);
INSERT INTO public.timovo_refund_payout_race_booking VALUES(1);
