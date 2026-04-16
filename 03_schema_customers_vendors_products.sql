-- Customers, vendors, products and their contacts/addresses

-- Customers
CREATE TABLE customers (
  customer_id    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id      UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  customer_code  TEXT,
  customer_name  TEXT NOT NULL,
  company_name   TEXT,
  display_name   TEXT,
  customer_type  TEXT NOT NULL DEFAULT 'Business' CHECK (customer_type IN ('Business','Individual')),
  status         TEXT NOT NULL DEFAULT 'new' CHECK (status IN ('new','verified','inactive','blocked')),
  email          TEXT,
  phone          TEXT,
  mobile         TEXT,
  country        TEXT,
  gst_treatment  TEXT,
  pan            TEXT,
  currency_code  CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES currencies(currency_code),
  payment_terms  TEXT DEFAULT 'Net 30',
  remarks        TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, customer_code)
);

CREATE UNIQUE INDEX ux_customers_email_per_tenant
  ON customers (tenant_id, lower(email))
  WHERE email IS NOT NULL AND email <> '';

CREATE TABLE customer_contacts (
  customer_contact_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id         UUID NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
  contact_name        TEXT NOT NULL,
  email               TEXT,
  phone               TEXT,
  is_primary          BOOLEAN NOT NULL DEFAULT FALSE,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE customer_addresses (
  customer_address_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id         UUID NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
  address_type        address_type NOT NULL,
  address_line1       TEXT,
  address_line2       TEXT,
  city                TEXT,
  state               TEXT,
  postal_code         TEXT,
  country             TEXT,
  is_default          BOOLEAN NOT NULL DEFAULT FALSE,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Vendors
CREATE TABLE vendors (
  vendor_id     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id     UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  vendor_code   TEXT,
  vendor_name   TEXT NOT NULL,
  company_name  TEXT,
  display_name  TEXT,
  status        TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','inactive','blocked')),
  email         TEXT,
  phone         TEXT,
  mobile        TEXT,
  country       TEXT,
  gst_treatment TEXT,
  pan           TEXT,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD' REFERENCES currencies(currency_code),
  payment_terms TEXT,
  remarks       TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, vendor_code)
);

CREATE UNIQUE INDEX ux_vendors_email_per_tenant
  ON vendors (tenant_id, lower(email))
  WHERE email IS NOT NULL AND email <> '';

CREATE TABLE vendor_contacts (
  vendor_contact_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  vendor_id         UUID NOT NULL REFERENCES vendors(vendor_id) ON DELETE CASCADE,
  contact_name      TEXT NOT NULL,
  email             TEXT,
  phone             TEXT,
  is_primary        BOOLEAN NOT NULL DEFAULT FALSE,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE vendor_addresses (
  vendor_address_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  vendor_id         UUID NOT NULL REFERENCES vendors(vendor_id) ON DELETE CASCADE,
  address_type      address_type NOT NULL,
  address_line1     TEXT,
  address_line2     TEXT,
  city              TEXT,
  state             TEXT,
  postal_code       TEXT,
  country           TEXT,
  is_default        BOOLEAN NOT NULL DEFAULT FALSE,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Products
CREATE TABLE products (
  product_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id           UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  product_no          TEXT NOT NULL,
  product_name        TEXT NOT NULL,
  brand_name          TEXT,
  generic_name        TEXT,
  strength            TEXT,
  normalized_strength TEXT,
  form                TEXT,
  category            TEXT,
  storage             TEXT,
  unit                TEXT,
  hsn_code            TEXT,
  tax_preference      TEXT DEFAULT 'Taxable',
  selling_price       NUMERIC(14,4),
  cost_price          NUMERIC(14,4),
  approval_no         TEXT,
  preferred_vendor_id UUID REFERENCES vendors(vendor_id) ON DELETE SET NULL,
  description         TEXT,
  is_active           BOOLEAN NOT NULL DEFAULT TRUE,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, product_no)
);

-- Vendor Offers
CREATE TABLE vendor_offers (
  vendor_offer_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id                UUID NOT NULL REFERENCES tenants(tenant_id) ON DELETE CASCADE,
  vendor_id                UUID NOT NULL REFERENCES vendors(vendor_id) ON DELETE RESTRICT,
  product_id               UUID REFERENCES products(product_id) ON DELETE SET NULL,
  generic_name_snapshot    TEXT,
  trade_name_snapshot      TEXT NOT NULL,
  strength_snapshot        TEXT,
  quantity_text            TEXT,
  unit                     TEXT,
  price_original           NUMERIC(14,4) NOT NULL CHECK (price_original >= 0),
  original_currency        CHAR(3) NOT NULL REFERENCES currencies(currency_code),
  price_usd                NUMERIC(14,4) CHECK (price_usd >= 0),
  tax_pct                  NUMERIC(5,2) DEFAULT 0 CHECK (tax_pct BETWEEN 0 AND 100),
  shipping_cost            NUMERIC(14,4) DEFAULT 0 CHECK (shipping_cost >= 0),
  grand_total              NUMERIC(14,4) DEFAULT 0 CHECK (grand_total >= 0),
  lead_time_text           TEXT,
  validity_date            DATE,
  payment_terms            TEXT,
  warranty                 TEXT,
  approval_no              TEXT,
  documents                TEXT,
  has_docx                 BOOLEAN NOT NULL DEFAULT FALSE,
  remarks                  TEXT,
  source_email             TEXT,
  extraction_date          DATE NOT NULL DEFAULT CURRENT_DATE,
  created_at               TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX ix_vendor_offers_product ON vendor_offers (product_id);
CREATE INDEX ix_vendor_offers_vendor  ON vendor_offers (vendor_id);
