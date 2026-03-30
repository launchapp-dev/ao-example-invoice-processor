# Payment Instruction

**Payment ID:** {{payment_id}}
**Generated:** {{generated_at}}

---

## Payment Details

| Field | Value |
|---|---|
| **Vendor** | {{vendor_name}} |
| **Invoice Number** | {{invoice_number}} |
| **Invoice ID** | {{invoice_id}} |
| **Payment Amount** | {{currency}} {{payment_amount}} |
| **Payment Method** | {{payment_method}} |
| **Payment Date** | {{payment_date}} |
| **Memo** | {{memo}} |

---

## Banking Details

| Field | Value |
|---|---|
| **Account** | {{vendor_bank_account}} |
| **Routing** | {{vendor_bank_routing}} |

---

## GL Coding

{{gl_coding_table}}

---

## Approval Chain

| Role | Approver | Status |
|---|---|---|
| **Approved By** | {{approved_by}} | Approved |

---

## Linked Documents

- Invoice: workspace/{{invoice_id}}-extracted.json
- PO Match: workspace/{{invoice_id}}-po-match.json
- Validation: workspace/{{invoice_id}}-validation.json
- Reconciliation: output/reports/{{invoice_id}}-reconciliation.md

---

*This payment instruction was generated automatically by the AO Invoice Processing Pipeline.*
*Do not modify this document. Contact AP with any questions.*
