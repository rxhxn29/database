
-- Quotes, line items, charges, approvals, comments,
-- status history, follow-ups

-- Quotes

CREATE TABLE quotes (
  quote_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id        UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  rfq_id           UUID NOT NULL REFERENCES rfqs(rfq_id) ON DELETE CASCADE,
  quote_code       TEXT NOT NULL UNIQUE,
  version_no       INTEGER NOT NULL DEFAULT 1 CHECK (version_no > 0),
  status           quote_status NOT NULL DEFAULT 'draft',
  currency_code    CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES currencies(currency_code),
  subtotal         NUMERIC(14,4) NOT NULL DEFAULT 0 CHECK (subtotal >= 0),
  margin_pct       NUMERIC(5,2) NOT NULL DEFAULT 0 CHECK (margin_pct BETWEEN 0 AND 100),
  margin_amount    NUMERIC(14,4) NOT NULL DEFAULT 0 CHECK (margin_amount >= 0),
  tax_pct          NUMERIC(5,2) NOT NULL DEFAULT 0 CHECK (tax_pct BETWEEN 0 AND 100),
  tax_amount       NUMERIC(14,4) NOT NULL DEFAULT 0 CHECK (tax_amount >= 0),
  grand_total      NUMERIC(14,4) NOT NULL DEFAULT 0 CHECK (grand_total >= 0),
  output_structure JSONB NOT NULL DEFAULT '{}'::JSONB,
  conversion_meta  JSONB NOT NULL DEFAULT '{}'::JSONB,
  approved_by      UUID REFERENCES app_users(user_id),
  approved_at      TIMESTAMPTZ,
  sent_at          TIMESTAMPTZ,
  discarded_by     UUID REFERENCES app_users(user_id),
  discarded_at     TIMESTAMPTZ,
  discard_reason   TEXT,
  created_by       UUID REFERENCES app_users(user_id),
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (rfq_id, version_no)
);

CREATE INDEX ix_quotes_status_created ON quotes (tenant_id, status, created_at DESC);


-- Quote Items

CREATE TABLE quote_items (
  quote_item_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  quote_id              UUID NOT NULL REFERENCES quotes(quote_id) ON DELETE CASCADE,
  rfq_item_id           UUID REFERENCES rfq_items(rfq_item_id) ON DELETE SET NULL,
  line_no               INTEGER NOT NULL CHECK (line_no > 0),
  product_id            UUID REFERENCES products(product_id) ON DELETE SET NULL,
  vendor_id             UUID REFERENCES vendors(vendor_id) ON DELETE SET NULL,
  product_name_snapshot TEXT NOT NULL,
  strength_snapshot     TEXT,
  quantity              NUMERIC(14,3) NOT NULL CHECK (quantity > 0),
  unit                  TEXT DEFAULT 'units',
  unit_price            NUMERIC(14,4) NOT NULL CHECK (unit_price >= 0),
  total_price           NUMERIC(14,4) NOT NULL CHECK (total_price >= 0),
  lead_time_days        NUMERIC(10,2),
  documents             TEXT,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (quote_id, line_no)
);


-- Quote Charges

CREATE TABLE quote_charges (
  quote_charge_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  quote_id        UUID NOT NULL REFERENCES quotes(quote_id) ON DELETE CASCADE,
  charge_type     charge_type NOT NULL,
  amount          NUMERIC(14,4) NOT NULL,
  currency_code   CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES currencies(currency_code),
  remarks         TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (quote_id, charge_type),
  CONSTRAINT chk_quote_charge_sign
    CHECK ((charge_type = 'discounts' AND amount <= 0) OR (charge_type <> 'discounts' AND amount >= 0))
);


-- Approvals

CREATE TABLE approvals (
  approval_id    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id      UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  quote_id       UUID REFERENCES quotes(quote_id) ON DELETE CASCADE,
  rfq_id         UUID REFERENCES rfqs(rfq_id) ON DELETE SET NULL,
  approval_stage approval_stage NOT NULL,
  action         approval_action NOT NULL,
  reason         TEXT,
  actor_id       UUID REFERENCES app_users(user_id),
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);


-- Quote Comments

CREATE TABLE quote_comments (
  quote_comment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id        UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  quote_id         UUID NOT NULL REFERENCES quotes(quote_id) ON DELETE CASCADE,
  rfq_id           UUID REFERENCES rfqs(rfq_id) ON DELETE SET NULL,
  actor_id         UUID REFERENCES app_users(user_id),
  actor_name       TEXT,
  comment_text     TEXT NOT NULL CHECK (length(trim(comment_text)) > 0),
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX ix_quote_comments_quote_created ON quote_comments (quote_id, created_at DESC);


-- Quote Status History

CREATE TABLE quote_status_history (
  quote_status_history_id BIGSERIAL PRIMARY KEY,
  tenant_id               UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  quote_id                UUID NOT NULL REFERENCES quotes(quote_id) ON DELETE CASCADE,
  old_status              quote_status,
  new_status              quote_status NOT NULL,
  changed_by              UUID REFERENCES app_users(user_id),
  reason                  TEXT,
  changed_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);


-- Follow-Ups

CREATE TABLE follow_ups (
  follow_up_id    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id       UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  quote_id        UUID NOT NULL REFERENCES quotes(quote_id) ON DELETE CASCADE,
  customer_id     UUID REFERENCES customers(customer_id) ON DELETE SET NULL,
  assigned_to     UUID REFERENCES app_users(user_id),
  follow_up_type  TEXT NOT NULL CHECK (follow_up_type IN ('post_quote','payment','delivery','renewal','other')),
  status          follow_up_status NOT NULL DEFAULT 'open',
  due_at          TIMESTAMPTZ NOT NULL,
  completed_at    TIMESTAMPTZ,
  notes           TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (quote_id, follow_up_type, due_at)
);
