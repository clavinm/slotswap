-- NOTIFY is emitted at commit. Duplicate invalidations within a transaction coalesce.
CREATE FUNCTION slotswap_live_outbox() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  business_id text := NEW.payload->>'businessId';
  user_id text := COALESCE(NEW.payload->>'customerId', NEW.payload->>'userId');
  market_event text;
  personal_event text;
BEGIN
  CASE
    WHEN NEW.kind IN ('booking.reserved','booking.expired','booking.cancelled','booking.confirmed') THEN
      market_event := 'availability.changed';
      personal_event := 'booking.updated';
    WHEN NEW.kind IN ('booking.payment_pending','booking.refund_pending','booking.refunded','booking.completed','payment.refunded') THEN
      personal_event := 'booking.updated';
    WHEN NEW.kind IN ('deal.published','deal.withdrawn','deal.expired','deal.price_changed','deal.price_reduced') THEN
      market_event := 'deal.updated';
    WHEN NEW.kind IN ('catalog.updated','business.approved') THEN
      market_event := 'marketplace.updated';
    WHEN NEW.kind IN ('notification.created','notification.read') THEN
      personal_event := NEW.kind;
    ELSE RETURN NEW;
  END CASE;
  IF market_event IS NOT NULL THEN
    PERFORM pg_notify('slotswap_live', json_build_array('marketplace',market_event)::text);
  END IF;
  IF business_id IS NOT NULL THEN
    PERFORM pg_notify('slotswap_live', json_build_array('business/' || business_id,'calendar.updated')::text);
  END IF;
  IF personal_event IS NOT NULL AND user_id IS NOT NULL THEN
    PERFORM pg_notify('slotswap_live', json_build_array('user/' || user_id,personal_event)::text);
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER slotswap_notify_after_event AFTER INSERT ON "OutboxEvent"
FOR EACH ROW EXECUTE FUNCTION slotswap_live_outbox();
