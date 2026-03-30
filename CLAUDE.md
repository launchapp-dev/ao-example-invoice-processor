# Invoice Processor — Agent Context

This is an accounts payable automation pipeline built on the AO framework. Agents process
invoice documents through a multi-stage pipeline with tiered approval routing.

## What This Project Does

Invoices dropped into `input/` are:
1. Ingested (assigned a tracking ID)
2. Data-extracted (structured JSON from raw document)
3. PO-matched (compared against purchase orders in `data/purchase-orders/`)
4. Validated (math checks, policy checks, duplicate detection)
5. Approval-routed (by dollar amount and vendor risk tier)
6. Approved (auto, manager gate, or director gate)
7. Payment-generated (structured payment instruction file)
8. Reconciled (final audit cross-check)
9. Finalized (archived with processing summary)

## Directory Structure

```
input/          — Drop invoice files here (.md, .txt)
workspace/      — Intermediate artifacts created during processing
output/
  payments/     — Generated payment instruction files
  reports/      — Reconciliation audit reports
  rejections/   — Rejection logs and vendor notices
archive/        — Processed invoices with full audit trail
data/
  purchase-orders/  — PO database (YAML files, one per PO)
  vendors/          — Vendor master registry
config/
  approval-thresholds.yaml  — Dollar thresholds for approval tiers
  vendor-tiers.yaml         — Risk tier definitions
  validation-rules.yaml     — Business validation rules
scripts/        — Shell scripts for command phases
templates/      — Output document templates
```

## Invoice ID Convention

The invoice ID (and task title) is the filename of the invoice WITHOUT the extension.
For example, `input/sample-invoice-small.md` → invoice ID = `sample-invoice-small`.

All workspace files for an invoice use this ID as a prefix:
- `workspace/sample-invoice-small-extracted.json`
- `workspace/sample-invoice-small-po-match.json`
- `workspace/sample-invoice-small-validation.json`
- `workspace/sample-invoice-small-routing.json`

## Agents

| Agent | Model | Reads | Writes |
|---|---|---|---|
| data-extractor | claude-haiku-4-5 | input/<id>.md | workspace/<id>-extracted.json |
| po-matcher | claude-sonnet-4-6 | extracted.json, data/purchase-orders/ | workspace/<id>-po-match.json |
| validator | claude-sonnet-4-6 | extracted.json, po-match.json, config/ | workspace/<id>-validation.json |
| approval-router | claude-haiku-4-5 | extracted.json, validation.json, vendor-registry.yaml | workspace/<id>-routing.json |
| payment-generator | claude-sonnet-4-6 | all workspace files, vendor-registry.yaml | output/payments/<id>-payment.{json,md} |
| reconciler | claude-opus-4-6 | all workspace + output/payments files | output/reports/<id>-reconciliation.{json,md} |

## Approval Tiers

| Tier | Conditions |
|---|---|
| auto-approve | Amount < $1,000 AND vendor risk_tier = trusted |
| manager-approve | Amount $1,000–$25,000 OR vendor tier = standard/new |
| director-approve | Amount > $25,000 OR vendor tier = high-risk |

## PO Database

Purchase orders live in `data/purchase-orders/` as YAML files named `PO-YYYY-NNN.yaml`.
Each contains ordered line items with quantities, unit prices, and GL codes.
The po-matcher agent reads these to verify invoice line items match.

## Vendor Registry

`data/vendors/vendor-registry.yaml` contains all known vendors with:
- `risk_tier`: trusted | standard | new | high-risk
- `payment_method`: ACH | Wire | Check
- Banking details (last 4 digits shown; full details assumed in payment system)

## Notes for Agents

- NEVER modify the original invoice file in `input/`
- Write all intermediate work to `workspace/`
- When writing JSON output, ensure all amounts are numbers (not strings)
- The reconciler is the final quality gate — be thorough and honest about discrepancies
- If a check fails during reconciliation, set status to "reconciliation-failed" — do not approve
