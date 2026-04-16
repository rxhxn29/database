
-- AI agent tracking and audit log tables

-- AI Agents

CREATE TABLE ai_agents (
  ai_agent_id  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id    UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  agent_key    TEXT NOT NULL,
  display_name TEXT NOT NULL,
  provider     TEXT NOT NULL,
  model_name   TEXT NOT NULL,
  version      TEXT,
  is_active    BOOLEAN NOT NULL DEFAULT TRUE,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, agent_key)
);


-- AI Agent Runs

CREATE TABLE ai_agent_runs (
  ai_agent_run_id  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id        UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  ai_agent_id      UUID REFERENCES ai_agents(ai_agent_id) ON DELETE SET NULL,
  email_id         UUID REFERENCES inbound_emails(email_id) ON DELETE SET NULL,
  rfq_id           UUID REFERENCES rfqs(rfq_id) ON DELETE SET NULL,
  stage            TEXT NOT NULL,
  status           TEXT NOT NULL CHECK (status IN ('started','success','failed')),
  input_payload    JSONB,
  output_payload   JSONB,
  error_message    TEXT,
  confidence_score NUMERIC(5,4) CHECK (confidence_score BETWEEN 0 AND 1),
  started_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  finished_at      TIMESTAMPTZ
);


-- Audit Logs

CREATE TABLE audit_logs (
  audit_log_id BIGSERIAL PRIMARY KEY,
  tenant_id    UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  entity_type  TEXT NOT NULL,
  entity_id    UUID,
  rfq_id       UUID,
  quote_id     UUID,
  stage        TEXT,
  action       TEXT NOT NULL,
  reason       TEXT,
  payload      JSONB NOT NULL DEFAULT '{}'::JSONB,
  actor_id     UUID REFERENCES app_users(user_id),
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX ix_audit_logs_created_desc ON audit_logs (tenant_id, created_at DESC);
CREATE INDEX ix_audit_logs_rfq          ON audit_logs (rfq_id);
CREATE INDEX ix_audit_logs_quote        ON audit_logs (quote_id);
