-- Email ingestion pipeline + RFQ tables

-- Email Sync Jobs

CREATE TABLE email_sync_jobs (
  sync_job_id      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id        UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  job_type         sync_job_type NOT NULL,
  status           sync_job_status NOT NULL,
  host             TEXT,
  port             INTEGER,
  username         TEXT,
  folder           TEXT,
  use_ssl          BOOLEAN,
  limit_requested  INTEGER,
  fetched_count    INTEGER DEFAULT 0,
  imported_count   INTEGER DEFAULT 0,
  skipped_count    INTEGER DEFAULT 0,
  failed_count     INTEGER DEFAULT 0,
  error_message    TEXT,
  started_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  finished_at      TIMESTAMPTZ,
  created_by       UUID REFERENCES app_users(user_id)
);


-- Inbound Emails

CREATE TABLE inbound_emails (
  email_id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id                  UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  sync_job_id                UUID REFERENCES email_sync_jobs(sync_job_id) ON DELETE SET NULL,
  mailbox_message_id         TEXT,
  sender_raw                 TEXT,
  sender_name                TEXT,
  sender_email               TEXT,
  subject                    TEXT NOT NULL,
  body_text                  TEXT,
  attachment_text            TEXT,
  received_at                TIMESTAMPTZ,
  is_rfq                     BOOLEAN,
  rfq_classification         TEXT,
  classification_confidence  NUMERIC(5,4) CHECK (classification_confidence BETWEEN 0 AND 1),
  processing_status          email_status NOT NULL DEFAULT 'new',
  error_message              TEXT,
  created_at                 TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, mailbox_message_id)
);

CREATE INDEX ix_inbound_emails_received_at ON inbound_emails (tenant_id, received_at DESC);


-- Email Attachments

CREATE TABLE email_attachments (
  email_attachment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email_id            UUID NOT NULL REFERENCES inbound_emails(email_id) ON DELETE CASCADE,
  filename            TEXT NOT NULL,
  file_type           TEXT,
  content_hash        TEXT,
  extracted_text      TEXT,
  table_data          JSONB,
  confidence_score    NUMERIC(5,4) CHECK (confidence_score BETWEEN 0 AND 1),
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);


-- RFQs

CREATE TABLE rfqs (
  rfq_id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id               UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  rfq_code                TEXT NOT NULL UNIQUE,
  email_id                UUID REFERENCES inbound_emails(email_id) ON DELETE SET NULL,
  customer_id             UUID REFERENCES customers(customer_id) ON DELETE SET NULL,
  customer_name_snapshot  TEXT NOT NULL,
  destination_country     TEXT,
  status                  rfq_status NOT NULL DEFAULT 'draft',
  extraction_source       TEXT NOT NULL DEFAULT 'llm' CHECK (extraction_source IN ('llm','fallback','manual','sync')),
  confidence              NUMERIC(5,4) CHECK (confidence BETWEEN 0 AND 1),
  margin_pct              NUMERIC(5,2) NOT NULL DEFAULT 8 CHECK (margin_pct BETWEEN 0 AND 100),
  tax_pct                 NUMERIC(5,2) NOT NULL DEFAULT 5 CHECK (tax_pct BETWEEN 0 AND 100),
  currency_code           CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES currencies(currency_code),
  bill_to_text            TEXT,
  ship_to_text            TEXT,
  payment_terms           TEXT,
  expiry_date             DATE,
  shipping_terms          TEXT,
  customer_notes          TEXT,
  internal_notes          TEXT,
  terms_conditions        TEXT,
  risk_warnings           JSONB NOT NULL DEFAULT '[]'::JSONB,
  stage_trace             JSONB NOT NULL DEFAULT '[]'::JSONB,
  quote_preview           JSONB NOT NULL DEFAULT '{}'::JSONB,
  output_structure        JSONB NOT NULL DEFAULT '{}'::JSONB,
  approved_by             UUID REFERENCES app_users(user_id),
  approved_at             TIMESTAMPTZ,
  sent_at                 TIMESTAMPTZ,
  discarded_by            UUID REFERENCES app_users(user_id),
  discarded_at            TIMESTAMPTZ,
  discard_reason          TEXT,
  created_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX ix_rfqs_status_created ON rfqs (tenant_id, status, created_at DESC);


-- RFQ Items

CREATE TABLE rfq_items (
  rfq_item_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  rfq_id               UUID NOT NULL REFERENCES rfqs(rfq_id) ON DELETE CASCADE,
  line_no              INTEGER NOT NULL CHECK (line_no > 0),
  product_id           UUID REFERENCES products(product_id) ON DELETE SET NULL,
  product_name         TEXT NOT NULL,
  strength             TEXT,
  quantity             NUMERIC(14,3) NOT NULL CHECK (quantity > 0),
  quantity_unit        TEXT DEFAULT 'units',
  required_docs        TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  vendor_id_selected   UUID REFERENCES vendors(vendor_id) ON DELETE SET NULL,
  unit_price_selected  NUMERIC(14,4) DEFAULT 0 CHECK (unit_price_selected >= 0),
  lead_time_days       NUMERIC(10,2),
  has_docs             BOOLEAN,
  available_quantity   NUMERIC(14,3),
  expiry_check         BOOLEAN,
  selection_reasoning  TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  validation           JSONB NOT NULL DEFAULT '{}'::JSONB,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (rfq_id, line_no)
);


-- RFQ Item Candidates

CREATE TABLE rfq_item_candidates (
  rfq_item_candidate_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  rfq_item_id           UUID NOT NULL REFERENCES rfq_items(rfq_item_id) ON DELETE CASCADE,
  vendor_id             UUID REFERENCES vendors(vendor_id) ON DELETE SET NULL,
  candidate_source      candidate_source NOT NULL,
  vendor_name_snapshot  TEXT,
  price                 NUMERIC(14,4) NOT NULL CHECK (price >= 0),
  currency_code         CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES currencies(currency_code),
  lead_time_days        NUMERIC(10,2),
  has_docs              BOOLEAN NOT NULL DEFAULT FALSE,
  documents             TEXT,
  available_quantity    NUMERIC(14,3),
  similarity            NUMERIC(6,4) CHECK (similarity BETWEEN 0 AND 1),
  score                 NUMERIC(6,4) CHECK (score BETWEEN 0 AND 1),
  validation_issues     TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  is_selected           BOOLEAN NOT NULL DEFAULT FALSE,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (rfq_item_id, vendor_id, candidate_source, price)
);

CREATE UNIQUE INDEX ux_rfq_item_one_selected_candidate
  ON rfq_item_candidates (rfq_item_id)
  WHERE is_selected = TRUE;
