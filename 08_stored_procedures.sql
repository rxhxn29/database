
-- Business-logic stored procedures (callable with CALL)

-- Generate a quote from an approved RFQ

CREATE OR REPLACE PROCEDURE sp_generate_quote_from_rfq(
  IN  p_rfq_id      UUID,
  IN  p_quote_code  TEXT,
  IN  p_actor_id    UUID,
  OUT o_quote_id    UUID
)
LANGUAGE plpgsql AS $$
DECLARE
  v_tenant_id   UUID;
  v_margin_pct  NUMERIC(5,2);
  v_tax_pct     NUMERIC(5,2);
  v_version_no  INT;
  v_quote_code  TEXT;
BEGIN
  SELECT tenant_id, margin_pct, tax_pct
    INTO v_tenant_id, v_margin_pct, v_tax_pct
  FROM rfqs WHERE rfq_id = p_rfq_id FOR UPDATE;

  SELECT COALESCE(MAX(version_no),0)+1 INTO v_version_no
  FROM quotes WHERE rfq_id = p_rfq_id;

  v_quote_code := COALESCE(NULLIF(p_quote_code,''), 'QT-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,8)));

  INSERT INTO quotes (tenant_id, rfq_id, quote_code, version_no, status, margin_pct, tax_pct, created_by)
  VALUES (v_tenant_id, p_rfq_id, v_quote_code, v_version_no, 'draft', v_margin_pct, v_tax_pct, p_actor_id)
  RETURNING quote_id INTO o_quote_id;

  INSERT INTO quote_items (
    quote_id, rfq_item_id, line_no, product_id, vendor_id, product_name_snapshot, strength_snapshot,
    quantity, unit, unit_price, total_price, lead_time_days, documents
  )
  SELECT
    o_quote_id, ri.rfq_item_id, ri.line_no, ri.product_id, COALESCE(sel.vendor_id, ri.vendor_id_selected),
    ri.product_name, ri.strength, ri.quantity, COALESCE(ri.quantity_unit,'units'),
    COALESCE(sel.price, ri.unit_price_selected, 0),
    ROUND(COALESCE(sel.price, ri.unit_price_selected, 0) * ri.quantity, 4),
    COALESCE(sel.lead_time_days, ri.lead_time_days),
    sel.documents
  FROM rfq_items ri
  LEFT JOIN LATERAL (
    SELECT c.vendor_id, c.price, c.lead_time_days, c.documents
    FROM rfq_item_candidates c
    WHERE c.rfq_item_id = ri.rfq_item_id
    ORDER BY c.is_selected DESC, c.score DESC NULLS LAST, c.created_at ASC
    LIMIT 1
  ) sel ON TRUE
  WHERE ri.rfq_id = p_rfq_id
  ORDER BY ri.line_no;

  PERFORM fn_recalculate_quote_totals(o_quote_id);
END;
$$;


-- Approve a quote

CREATE OR REPLACE PROCEDURE sp_approve_quote(
  IN p_quote_id UUID,
  IN p_actor_id UUID,
  IN p_reason   TEXT
)
LANGUAGE plpgsql AS $$
DECLARE
  v_status quote_status;
  v_rfq_id UUID;
  v_tenant UUID;
BEGIN
  SELECT status, rfq_id, tenant_id INTO v_status, v_rfq_id, v_tenant
  FROM quotes WHERE quote_id = p_quote_id FOR UPDATE;

  IF v_status IN ('sent','discarded') THEN
    RAISE EXCEPTION 'Cannot approve quote in status %', v_status;
  END IF;

  UPDATE quotes
     SET status      = 'approved',
         approved_by = p_actor_id,
         approved_at = now(),
         updated_at  = now()
   WHERE quote_id = p_quote_id;

  UPDATE rfqs
     SET status      = 'approved',
         approved_by = p_actor_id,
         approved_at = now(),
         updated_at  = now()
   WHERE rfq_id = v_rfq_id;

  INSERT INTO approvals (tenant_id, quote_id, rfq_id, approval_stage, action, reason, actor_id)
  VALUES (v_tenant, p_quote_id, v_rfq_id, 'final_approval', 'approved', p_reason, p_actor_id);
END;
$$;


-- Send a quote (must be in approved status)

CREATE OR REPLACE PROCEDURE sp_send_quote(
  IN p_quote_id UUID,
  IN p_actor_id UUID,
  IN p_reason   TEXT
)
LANGUAGE plpgsql AS $$
DECLARE
  v_status quote_status;
  v_rfq_id UUID;
  v_tenant UUID;
BEGIN
  SELECT status, rfq_id, tenant_id INTO v_status, v_rfq_id, v_tenant
  FROM quotes WHERE quote_id = p_quote_id FOR UPDATE;

  IF v_status <> 'approved' THEN
    RAISE EXCEPTION 'Quote must be approved before sending. Current status: %', v_status;
  END IF;

  UPDATE quotes
     SET status     = 'sent',
         sent_at    = now(),
         updated_at = now()
   WHERE quote_id = p_quote_id;

  UPDATE rfqs
     SET status     = 'sent',
         sent_at    = now(),
         updated_at = now()
   WHERE rfq_id = v_rfq_id;

  INSERT INTO approvals (tenant_id, quote_id, rfq_id, approval_stage, action, reason, actor_id)
  VALUES (v_tenant, p_quote_id, v_rfq_id, 'send_quote', 'sent', p_reason, p_actor_id);
END;
$$;


-- Convert quote currency using latest FX rate

CREATE OR REPLACE PROCEDURE sp_convert_quote_currency(
  IN p_quote_id        UUID,
  IN p_target_currency CHAR(3),
  IN p_actor_id        UUID
)
LANGUAGE plpgsql AS $$
DECLARE
  v_from_currency CHAR(3);
  v_rfq_id        UUID;
  v_tenant        UUID;
  v_rate          NUMERIC(18,8);
BEGIN
  SELECT currency_code, rfq_id, tenant_id INTO v_from_currency, v_rfq_id, v_tenant
  FROM quotes WHERE quote_id = p_quote_id FOR UPDATE;

  IF v_from_currency = p_target_currency THEN
    RETURN;
  END IF;

  SELECT rate INTO v_rate
  FROM fx_rates
  WHERE base_currency = v_from_currency AND quote_currency = p_target_currency
  ORDER BY rate_date DESC
  LIMIT 1;

  IF v_rate IS NULL THEN
    SELECT (1 / rate) INTO v_rate
    FROM fx_rates
    WHERE base_currency = p_target_currency AND quote_currency = v_from_currency
    ORDER BY rate_date DESC
    LIMIT 1;
  END IF;

  IF v_rate IS NULL OR v_rate <= 0 THEN
    RAISE EXCEPTION 'FX rate not found for % -> %', v_from_currency, p_target_currency;
  END IF;

  UPDATE quote_items
     SET unit_price  = ROUND(unit_price  * v_rate, 4),
         total_price = ROUND(total_price * v_rate, 4),
         updated_at  = now()
   WHERE quote_id = p_quote_id;

  UPDATE quote_charges
     SET amount = ROUND(amount * v_rate, 4)
   WHERE quote_id = p_quote_id;

  UPDATE quotes
     SET currency_code   = p_target_currency,
         conversion_meta = conversion_meta || jsonb_build_object(
           'from_currency', v_from_currency,
           'to_currency',   p_target_currency,
           'rate',          v_rate,
           'converted_at',  now(),
           'converted_by',  p_actor_id
         ),
         updated_at = now()
   WHERE quote_id = p_quote_id;

  UPDATE rfqs
     SET currency_code = p_target_currency,
         updated_at    = now()
   WHERE rfq_id = v_rfq_id;

  PERFORM fn_recalculate_quote_totals(p_quote_id);

  INSERT INTO audit_logs (
    tenant_id, entity_type, entity_id, rfq_id, quote_id, stage, action, reason, payload, actor_id
  )
  VALUES (
    v_tenant, 'quotes', p_quote_id, v_rfq_id, p_quote_id, 'currency_conversion', 'CONVERTED',
    'Converted quote currency',
    jsonb_build_object('from_currency', v_from_currency, 'to_currency', p_target_currency, 'rate', v_rate),
    p_actor_id
  );
END;
$$;
