-- All custom ENUM types used across the schema
CREATE TYPE rfq_status       AS ENUM ('draft','ready_for_review','approved','rejected','sent','discarded');
CREATE TYPE quote_status     AS ENUM ('draft','ready_for_review','approved','rejected','sent','discarded');
CREATE TYPE candidate_source AS ENUM ('rag','csv','manual');
CREATE TYPE address_type     AS ENUM ('billing','shipping','registered','other');
CREATE TYPE charge_type      AS ENUM ('shipping','cold_chain','insurance','docs','discounts','other');
CREATE TYPE follow_up_status AS ENUM ('open','done','cancelled','snoozed');
CREATE TYPE user_role        AS ENUM ('admin','sales','procurement','approver','support','system');
CREATE TYPE sync_job_type    AS ENUM ('manual_import','live_sync','test_connection');
CREATE TYPE sync_job_status  AS ENUM ('started','completed','failed','stopped');
CREATE TYPE email_status     AS ENUM ('new','processed','skipped','failed');
CREATE TYPE approval_stage   AS ENUM ('draft_review','final_approval','send_quote','status_change');
CREATE TYPE approval_action  AS ENUM ('approved','rejected','sent','discarded','restored');
