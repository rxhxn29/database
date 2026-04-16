
-- Core / foundational tables: tenants, users, settings,
-- currencies, fx_rates


-- Tenants
CREATE TABLE tenants (
  tenant_id   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_code TEXT NOT NULL UNIQUE,
  tenant_name TEXT NOT NULL,
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- App Users
CREATE TABLE app_users (
  user_id    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id  UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  email      TEXT NOT NULL,
  full_name  TEXT NOT NULL,
  role       user_role NOT NULL DEFAULT 'sales',
  is_active  BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, lower(email))
);

-- System Settings
CREATE TABLE system_settings (
  tenant_id     UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  setting_key   TEXT NOT NULL,
  setting_value TEXT NOT NULL,
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, setting_key)
);

-- Currencies & FX Rates
CREATE TABLE currencies (
  currency_code CHAR(3) PRIMARY KEY CHECK (currency_code ~ '^[A-Z]{3}$'),
  currency_name TEXT NOT NULL,
  symbol        TEXT,
  is_active     BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE fx_rates (
  fx_rate_id    BIGSERIAL PRIMARY KEY,
  base_currency  CHAR(3) NOT NULL REFERENCES currencies(currency_code),
  quote_currency CHAR(3) NOT NULL REFERENCES currencies(currency_code),
  rate           NUMERIC(18,8) NOT NULL CHECK (rate > 0),
  rate_date      DATE NOT NULL,
  source         TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (base_currency, quote_currency, rate_date)
);
