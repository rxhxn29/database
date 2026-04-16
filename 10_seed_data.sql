 
-- Initial seed / reference data (run last)
 

-- Default tenant
INSERT INTO tenants (tenant_code, tenant_name)
VALUES ('default', 'QuoteAI Demo Org')
ON CONFLICT (tenant_code) DO NOTHING;

-- Currencies
INSERT INTO currencies (currency_code, currency_name, symbol) VALUES
  ('USD', 'US Dollar',      '$'),
  ('INR', 'Indian Rupee',   '₹'),
  ('EUR', 'Euro',            '€'),
  ('GBP', 'Pound Sterling', '£'),
  ('CHF', 'Swiss Franc',    'CHF')
ON CONFLICT (currency_code) DO NOTHING;

-- System settings for default tenant
INSERT INTO system_settings (tenant_id, setting_key, setting_value)
SELECT tenant_id, 'quote_follow_up_days', '7'
FROM tenants WHERE tenant_code = 'default'
ON CONFLICT (tenant_id, setting_key) DO NOTHING;

INSERT INTO system_settings (tenant_id, setting_key, setting_value)
SELECT tenant_id, 'default_margin_pct', '8'
FROM tenants WHERE tenant_code = 'default'
ON CONFLICT (tenant_id, setting_key) DO NOTHING;

INSERT INTO system_settings (tenant_id, setting_key, setting_value)
SELECT tenant_id, 'default_tax_pct', '5'
FROM tenants WHERE tenant_code = 'default'
ON CONFLICT (tenant_id, setting_key) DO NOTHING;

COMMIT;
