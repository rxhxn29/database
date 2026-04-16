
-- All trigger definitions (depends on 07_functions.sql)

-- updated_at auto-stamp triggers

CREATE TRIGGER trg_app_users_updated_at
  BEFORE UPDATE ON app_users
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_system_settings_updated_at
  BEFORE UPDATE ON system_settings
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_customers_updated_at
  BEFORE UPDATE ON customers
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_vendors_updated_at
  BEFORE UPDATE ON vendors
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_products_updated_at
  BEFORE UPDATE ON products
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_rfqs_updated_at
  BEFORE UPDATE ON rfqs
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_rfq_items_updated_at
  BEFORE UPDATE ON rfq_items
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_quotes_updated_at
  BEFORE UPDATE ON quotes
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TRIGGER trg_quote_items_updated_at
  BEFORE UPDATE ON quote_items
  FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();


-- Quote total recalculation triggers

CREATE TRIGGER trg_quote_items_recalc
  AFTER INSERT OR UPDATE OR DELETE ON quote_items
  FOR EACH ROW EXECUTE FUNCTION fn_trg_quote_recalc();

CREATE TRIGGER trg_quote_charges_recalc
  AFTER INSERT OR UPDATE OR DELETE ON quote_charges
  FOR EACH ROW EXECUTE FUNCTION fn_trg_quote_recalc();


-- Quote status change log trigger

CREATE TRIGGER trg_quote_status_change_log
  AFTER UPDATE OF status ON quotes
  FOR EACH ROW EXECUTE FUNCTION fn_trg_quote_status_change_log();


-- Auto follow-up after quote sent

CREATE TRIGGER trg_quote_followup_after_sent
  AFTER UPDATE OF status ON quotes
  FOR EACH ROW EXECUTE FUNCTION fn_trg_create_followup_after_sent();


-- Immutability guard for sent/discarded quotes

CREATE TRIGGER trg_prevent_invalid_quote_updates
  BEFORE UPDATE ON quotes
  FOR EACH ROW EXECUTE FUNCTION fn_trg_prevent_invalid_quote_updates();


-- Row-level audit triggers

CREATE TRIGGER trg_audit_rfqs
  AFTER INSERT OR UPDATE OR DELETE ON rfqs
  FOR EACH ROW EXECUTE FUNCTION fn_trg_audit_row_changes();

CREATE TRIGGER trg_audit_rfq_items
  AFTER INSERT OR UPDATE OR DELETE ON rfq_items
  FOR EACH ROW EXECUTE FUNCTION fn_trg_audit_row_changes();

CREATE TRIGGER trg_audit_quotes
  AFTER INSERT OR UPDATE OR DELETE ON quotes
  FOR EACH ROW EXECUTE FUNCTION fn_trg_audit_row_changes();

CREATE TRIGGER trg_audit_quote_items
  AFTER INSERT OR UPDATE OR DELETE ON quote_items
  FOR EACH ROW EXECUTE FUNCTION fn_trg_audit_row_changes();

CREATE TRIGGER trg_audit_approvals
  AFTER INSERT OR UPDATE OR DELETE ON approvals
  FOR EACH ROW EXECUTE FUNCTION fn_trg_audit_row_changes();

CREATE TRIGGER trg_audit_quote_comments
  AFTER INSERT OR UPDATE OR DELETE ON quote_comments
  FOR EACH ROW EXECUTE FUNCTION fn_trg_audit_row_changes();
