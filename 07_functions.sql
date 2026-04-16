
-- Utility functions and stored procedures

-- Generic updated_at setter (used by multiple triggers)

CREATE OR REPLACE FUNCTION fn_set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;


-- Recalculate quote totals (subtotal, margin, tax, grand total)

CREATE OR REPLACE FUNCTION fn_recalculate_quote_totals(p_quote_id UUID)
RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
  v_subtotal      NUMERIC(14,4) := 0;
  v_charges_total NUMERIC(14,4) := 0;
  v_margin_pct    NUMERIC(5,2)  := 0;
  v_tax_pct       NUMERIC(5,2)  := 0;
  v_margin_amount NUMERIC(14,4) := 0;
  v_tax_amount    NUMERIC(14,4) := 0;
  v_grand_total   NUMERIC(14,4) := 0;
BEGIN
  SELECT COALESCE(SUM(total_price), 0) INTO v_subtotal
  FROM quote_items WHERE quote_id = p_quote_id;

  SELECT COALESCE(SUM(amount), 0) INTO v_charges_total
  FROM quote_charges WHERE quote_id = p_quote_id;

  SELECT margin_pct, tax_pct INTO v_margin_pct, v_tax_pct
  FROM quotes WHERE quote_id = p_quote_id FOR UPDATE;

  v_margin_amount := ROUND(v_subtotal * (v_margin_pct / 100.0), 4);
  v_tax_amount    := ROUND((v_subtotal + v_charges_total + v_margin_amount) * (v_tax_pct / 100.0), 4);
  v_grand_total   := ROUND(v_subtotal + v_charges_total + v_margin_amount + v_tax_amount, 4);

  UPDATE quotes
     SET subtotal      = v_subtotal,
         margin_amount = v_margin_amount,
         tax_amount    = v_tax_amount,
         grand_total   = GREATEST(v_grand_total, 0),
         updated_at    = now()
   WHERE quote_id = p_quote_id;
END;
$$;


-- Trigger function: recalculate quote when items/charges change

CREATE OR REPLACE FUNCTION fn_trg_quote_recalc()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  PERFORM fn_recalculate_quote_totals(COALESCE(NEW.quote_id, OLD.quote_id));
  RETURN NULL;
END;
$$;


-- Trigger function: log status changes to history + audit

CREATE OR REPLACE FUNCTION fn_trg_quote_status_change_log()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.status IS DISTINCT FROM NEW.status THEN
    INSERT INTO quote_status_history (
      tenant_id, quote_id, old_status, new_status, changed_by, reason, changed_at
    )
    VALUES (NEW.tenant_id, NEW.quote_id, OLD.status, NEW.status, NEW.approved_by, NEW.discard_reason, now());

    INSERT INTO audit_logs (
      tenant_id, entity_type, entity_id, rfq_id, quote_id, stage, action, reason, payload, actor_id
    )
    VALUES (
      NEW.tenant_id, 'quotes', NEW.quote_id, NEW.rfq_id, NEW.quote_id,
      'status_change', 'STATUS_CHANGED', 'Quote status changed',
      jsonb_build_object('old_status', OLD.status, 'new_status', NEW.status),
      NEW.approved_by
    );
  END IF;
  RETURN NEW;
END;
$$;


-- Trigger function: auto-create follow-up after quote is sent

CREATE OR REPLACE FUNCTION fn_trg_create_followup_after_sent()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  v_days        INT := 7;
  v_customer_id UUID;
BEGIN
  IF OLD.status IS DISTINCT FROM NEW.status AND NEW.status = 'sent' THEN
    SELECT setting_value::INT INTO v_days
    FROM system_settings
    WHERE tenant_id = NEW.tenant_id AND setting_key = 'quote_follow_up_days';

    IF v_days IS NULL OR v_days < 1 THEN
      v_days := 7;
    END IF;

    SELECT customer_id INTO v_customer_id
    FROM rfqs WHERE rfq_id = NEW.rfq_id;

    INSERT INTO follow_ups (
      tenant_id, quote_id, customer_id, follow_up_type, status, due_at, notes, created_at
    )
    VALUES (
      NEW.tenant_id, NEW.quote_id, v_customer_id, 'post_quote', 'open',
      COALESCE(NEW.sent_at, now()) + make_interval(days => v_days),
      'Auto-created by trigger after quote sent', now()
    )
    ON CONFLICT DO NOTHING;
  END IF;
  RETURN NEW;
END;
$$;


-- Trigger function: prevent illegal updates on sent/discarded quotes

CREATE OR REPLACE FUNCTION fn_trg_prevent_invalid_quote_updates()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.status = 'sent' THEN
    IF NEW.status IS DISTINCT FROM OLD.status
       OR NEW.subtotal IS DISTINCT FROM OLD.subtotal
       OR NEW.grand_total IS DISTINCT FROM OLD.grand_total
       OR NEW.output_structure IS DISTINCT FROM OLD.output_structure THEN
      RAISE EXCEPTION 'Sent quotes are immutable. Create a new version instead.';
    END IF;
  END IF;

  IF OLD.status = 'discarded' AND NEW.status NOT IN ('discarded','draft') THEN
    RAISE EXCEPTION 'Discarded quote can only be restored to draft.';
  END IF;

  RETURN NEW;
END;
$$;


-- Trigger function: generic row-level audit logging

CREATE OR REPLACE FUNCTION fn_trg_audit_row_changes()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  v_entity_id UUID;
  v_rfq_id    UUID;
  v_quote_id  UUID;
  v_tenant_id UUID;
BEGIN
  v_tenant_id := COALESCE(NEW.tenant_id, OLD.tenant_id);

  IF TG_TABLE_NAME = 'rfqs' THEN
    v_entity_id := COALESCE(NEW.rfq_id, OLD.rfq_id);
    v_rfq_id    := v_entity_id;
  ELSIF TG_TABLE_NAME = 'rfq_items' THEN
    v_entity_id := COALESCE(NEW.rfq_item_id, OLD.rfq_item_id);
    v_rfq_id    := COALESCE(NEW.rfq_id, OLD.rfq_id);
  ELSIF TG_TABLE_NAME = 'quotes' THEN
    v_entity_id := COALESCE(NEW.quote_id, OLD.quote_id);
    v_quote_id  := v_entity_id;
    v_rfq_id    := COALESCE(NEW.rfq_id, OLD.rfq_id);
  ELSIF TG_TABLE_NAME = 'quote_items' THEN
    v_entity_id := COALESCE(NEW.quote_item_id, OLD.quote_item_id);
    v_quote_id  := COALESCE(NEW.quote_id, OLD.quote_id);
  ELSIF TG_TABLE_NAME = 'approvals' THEN
    v_entity_id := COALESCE(NEW.approval_id, OLD.approval_id);
    v_quote_id  := COALESCE(NEW.quote_id, OLD.quote_id);
    v_rfq_id    := COALESCE(NEW.rfq_id, OLD.rfq_id);
  ELSIF TG_TABLE_NAME = 'quote_comments' THEN
    v_entity_id := COALESCE(NEW.quote_comment_id, OLD.quote_comment_id);
    v_quote_id  := COALESCE(NEW.quote_id, OLD.quote_id);
    v_rfq_id    := COALESCE(NEW.rfq_id, OLD.rfq_id);
  END IF;

  INSERT INTO audit_logs (
    tenant_id, entity_type, entity_id, rfq_id, quote_id, stage, action, payload, created_at
  )
  VALUES (
    v_tenant_id,
    TG_TABLE_NAME,
    v_entity_id,
    v_rfq_id,
    v_quote_id,
    'db_trigger',
    TG_OP,
    jsonb_build_object(
      'operation', TG_OP,
      'old', CASE WHEN TG_OP IN ('UPDATE','DELETE') THEN to_jsonb(OLD) ELSE NULL END,
      'new', CASE WHEN TG_OP IN ('INSERT','UPDATE') THEN to_jsonb(NEW) ELSE NULL END
    ),
    now()
  );

  RETURN COALESCE(NEW, OLD);
END;
$$;
