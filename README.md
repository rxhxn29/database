#  Quote – DBMS IA Project

## 📌 Project Overview

Quote is a database-driven quotation management system designed to automate the process of handling RFQs (Request for Quotations), generating quotes, and managing customer and vendor data.

---

## 🎯 Objective

* To design a structured relational database system
* To automate RFQ to Quote workflow
* To implement constraints, functions, and triggers
* To demonstrate real-world database usage

---

## 🏗️ Database Design

The system is built using PostgreSQL and follows a relational model.

### Main Tables:

* Tenants
* Customers
* Vendors
* Products
* RFQs
* Quotes

---

## 🔄 Workflow

1. Create Tenant
2. Add Customer
3. Generate RFQ
4. Create Quote
5. Track Status

---

## ⚙️ Functions Used

* fn_set_updated_at
* fn_recalculate_quote_totals
* fn_trg_quote_recalc
* fn_trg_quote_status_change_log
* fn_trg_create_followup_after_sent

---

## ⚡ Triggers Used

* trg_quotes_updated_at
* trg_quote_items_recalc
* trg_quote_status_change_log
* trg_quote_followup_after_sent
* trg_prevent_invalid_quote_updates

---

## 🧪 Sample Query

```sql
SELECT
    r.rfq_code,
    c.customer_name,
    r.status,
    r.currency_code
FROM rfqs r
JOIN customers c ON c.customer_id = r.customer_id;
```

---

## 📸 Output

* RFQ data is successfully inserted and displayed
* Workflow from RFQ to Quote is demonstrated

---

## 🧠 Conclusion

This project demonstrates the use of relational databases, constraints, joins, triggers, and functions to build a real-world business system.

---

## 🛠️ Technologies Used

* PostgreSQL
* SQL

---
