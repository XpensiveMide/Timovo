-- The comprehensive dispatch-offer trigger already handles new offers,
-- counteroffers, declines and acceptance notifications. These older triggers
-- duplicate the same notifications for every offer event.
DROP TRIGGER IF EXISTS trg_notify_driver_offer_changes ON public.driver_offers;
DROP TRIGGER IF EXISTS trg_notify_new_driver_offer ON public.driver_offers;