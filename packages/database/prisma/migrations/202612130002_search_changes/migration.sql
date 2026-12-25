ALTER TABLE "SearchControl" ADD COLUMN "trackChanges" boolean NOT NULL DEFAULT false;
CREATE TABLE "SearchChange" (
  transaction_id bigint NOT NULL, scope text NOT NULL,
  "createdAt" timestamptz(3) NOT NULL DEFAULT now(), PRIMARY KEY(transaction_id,scope)
);
-- A scope marker contains neither the payload nor a customer's identity.
CREATE FUNCTION slotswap_search_dirty() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE oldrow jsonb; newrow jsonb; before_scope text; after_scope text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "SearchControl" WHERE id=1 AND "trackChanges") THEN RETURN NULL; END IF;
  IF TG_OP <> 'INSERT' THEN oldrow := to_jsonb(OLD); END IF;
  IF TG_OP <> 'DELETE' THEN newrow := to_jsonb(NEW); END IF;
  IF TG_TABLE_NAME='BusinessBranch' THEN before_scope:=oldrow->>'id'; after_scope:=newrow->>'id';
  ELSIF TG_TABLE_NAME IN ('Slot','Service','Resource','BusinessHoliday') THEN before_scope:=oldrow->>'branchId'; after_scope:=newrow->>'branchId';
  ELSE after_scope:='*'; END IF;
  INSERT INTO "SearchChange"(transaction_id,scope)
    SELECT txid_current(),s FROM (SELECT DISTINCT s FROM unnest(ARRAY[before_scope,after_scope]) s WHERE s IS NOT NULL) scopes
    ON CONFLICT DO NOTHING;
  RETURN NULL;
END $$;
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['Business','BusinessBranch','Category','Service','Resource','Slot','Deal','Review','BusinessHoliday'] LOOP
    EXECUTE format('CREATE TRIGGER search_dirty AFTER INSERT OR UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION slotswap_search_dirty()',t);
  END LOOP;
END $$;
