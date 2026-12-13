-- Cover the driver_id foreign key on private fare minimum records.
CREATE INDEX IF NOT EXISTS driver_offer_private_terms_driver_id_idx
  ON public.driver_offer_private_terms (driver_id);
