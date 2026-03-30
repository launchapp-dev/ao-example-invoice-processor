# Invoice Processor — Example Plan

## Overview

An accounts payable automation pipeline that receives invoice documents, extracts structured data, matches invoices to purchase orders, validates amounts and terms, routes for approval based on value thresholds, generates payment instructions, and performs reconciliation. Demonstrates command phases mixed with agent phases, decision contracts with multi-verdict routing, and manual approval gates for high-value invoices.

This example showcases AO as a **business operations automation system** — processing financial documents through a multi-gate pipeline with hard validation rules, tiered approval authority, and audit-trail generation.

---

## Agents

| Agent | Model | Role |
|---|---|---|
| **data-extractor** | `claude-haiku-4-5` | Fast extraction — reads raw invoice files, pulls structured fields (vendor, line items, amounts, dates, PO references) |
| **po-matcher** | `claude-sonnet-4-6` | Matches invoice line items against purchase orders, flags discrepancies in quantities, pricing, or terms |
| **validator** | `claude-sonnet-4-6` | Validates invoice against business rules — checks math, tax calculations, duplicate detection, policy compliance |
| **approval-router** | `claude-haiku-4-5` | Determines approval path based on amount thresholds and vendor risk tier. Issues routing verdict. |
| **payment-generator** | `claude-sonnet-4-6` | Generates payment instructions (bank transfer details, payment date, GL coding) from approved invoices |
| **reconciler** | `claude-opus-4-6` | Final reconciliation — cross-checks payment against PO, invoice, and receipt. Produces audit-ready reconciliation report. |

**Models used:** 3 different models — Haiku for fast commodity tasks (extraction, routing), Sonnet for analytical work (matching, validation, payment), Opus for the high-stakes final reconciliation.

---

## Phase Pipeline

```
1. ingest-invoice       (command)   — Copy invoice file, assign tracking ID, write manifest
2. extract-data         (agent)     — data-extractor reads invoice, outputs structured JSON
3. match-purchase-order (agent)     — po-matcher compares invoice to PO database
                                      Decision contract: { verdict: matched|partial|unmatched, reasoning }
   on_verdict:
     matched   → validate-invoice
     partial   → validate-invoice (with discrepancy flags)
     unmatched → manual-po-review (human must locate PO or confirm no-PO invoice)
4. manual-po-review     (manual)    — Human reviews unmatched invoices, provides PO or approves as non-PO
5. validate-invoice     (agent)     — validator checks math, taxes, duplicates, policy
                                      Decision contract: { verdict: valid|invalid|needs-correction, reasoning }
   on_verdict:
     valid            → route-approval
     needs-correction → extract-data (rework — re-extract with corrections noted)
     invalid          → reject-invoice (command — log rejection, notify vendor)
6. reject-invoice       (command)   — Log rejection reason, generate vendor notification
7. route-approval       (agent)     — approval-router determines approval path
                                      Decision contract: { verdict: auto-approve|manager-approve|director-approve, reasoning }
   on_verdict:
     auto-approve     → generate-payment (< $1,000 from trusted vendors)
     manager-approve  → manager-gate ($1,000–$25,000 or medium-risk vendors)
     director-approve → director-gate (> $25,000 or high-risk vendors)
8. manager-gate         (manual)    — Manager reviews and approves/rejects
9. director-gate        (manual)    — Director reviews and approves/rejects (high-value)
10. generate-payment    (agent)     — payment-generator creates payment instruction file
11. reconcile           (agent)     — reconciler cross-checks everything, produces audit report
12. finalize            (command)   — Move outputs to archive, generate summary
```

### Key Routing

- **PO matching** has 3 verdicts: matched (clean), partial (discrepancies flagged), unmatched (human intervention)
- **Validation** can rework back to extraction if corrections are needed (max 2 rework attempts)
- **Invalid invoices** exit the pipeline via reject-invoice command phase
- **Approval routing** is tiered by dollar amount and vendor risk:
  - Under $1,000 from trusted vendors: auto-approved
  - $1,000–$25,000 or medium-risk: manager approval gate
  - Over $25,000 or high-risk: director approval gate
- **Both manual gates** can approve or reject — rejection routes to reject-invoice

---

## Workflows

### `process-invoice` (default)
Full pipeline: ingest → extract → match → validate → route → approve → pay → reconcile → finalize

### `reprocess-invoice`
Skip ingest, start from extract-data — for invoices that need re-extraction after corrections.

---

## MCP Servers

| Server | Package | Purpose |
|---|---|---|
| filesystem | @modelcontextprotocol/server-filesystem | Read invoices from input/, write workspace and output files, access PO database |
| sequential-thinking | @modelcontextprotocol/server-sequential-thinking | Structured reasoning for reconciliation and complex validation |

---

## Supporting Files

```
examples/invoice-processor/
├── .ao/workflows/
│   ├── agents.yaml
│   ├── phases.yaml
│   ├── workflows.yaml
│   └── mcp-servers.yaml
├── config/
│   ├── approval-thresholds.yaml   # Dollar thresholds for auto/manager/director approval
│   ├── vendor-tiers.yaml          # Vendor risk tiers: trusted, standard, high-risk, new
│   └── validation-rules.yaml      # Business rules: tax rates, duplicate windows, required fields
├── data/
│   ├── purchase-orders/           # Sample PO database (YAML files)
│   │   ├── PO-2024-001.yaml
│   │   ├── PO-2024-002.yaml
│   │   └── PO-2024-003.yaml
│   └── vendors/                   # Vendor master data
│       └── vendor-registry.yaml
├── input/                         # Drop invoice files here
│   ├── sample-invoice-small.md    # Under $1,000 — auto-approve path
│   ├── sample-invoice-medium.md   # $5,000 — manager approval path
│   └── sample-invoice-large.md    # $50,000 — director approval path
├── workspace/                     # Intermediate artifacts (created by workflow)
├── output/                        # Final deliverables (created by workflow)
├── archive/                       # Processed invoices (created by finalize)
├── scripts/
│   ├── ingest-invoice.sh          # Assigns tracking ID, creates manifest
│   ├── reject-invoice.sh          # Logs rejection, generates vendor notification
│   └── finalize.sh                # Archives outputs, generates summary
├── templates/
│   ├── payment-instruction.md     # Template for payment files
│   └── rejection-notice.md        # Template for vendor rejection notices
├── PLAN.md
├── CLAUDE.md
└── README.md
```

---

## AO Features Demonstrated

1. **Command phases** — Shell scripts for ingest, rejection, and finalization (3 command phases)
2. **Decision contracts** — Three decision points with multi-verdict routing:
   - PO matching: matched/partial/unmatched
   - Validation: valid/invalid/needs-correction
   - Approval routing: auto-approve/manager-approve/director-approve
3. **Manual approval gates** — Two separate gates at different authority levels (manager, director) plus a PO review gate
4. **Rework loops** — Validation failure sends back to extraction for correction (max 2 attempts)
5. **Multi-agent pipeline** — 6 specialized agents across the invoice lifecycle
6. **Multi-model routing** — Haiku for extraction/routing, Sonnet for analysis, Opus for reconciliation
7. **Verdict-based routing** — Complex branching: auto-approve skips gates, invalid exits pipeline, unmatched triggers human review
8. **Filesystem MCP** — Read invoices, write structured outputs, access PO database
9. **Sequential-thinking MCP** — Used by reconciler for structured cross-checking

---

## Design Decisions

- **No real payment APIs** — this is a demo. Payment instructions are written as files. The README notes where you'd plug in payment gateways (Stripe, banking APIs).
- **Three sample invoices** — each triggers a different approval path, so you can see all three routing outcomes without configuration changes.
- **Opus only for reconciliation** — the highest-stakes check (does everything add up?) gets the most capable model. Everything else uses Haiku or Sonnet.
- **Rejection exits the pipeline** — invalid invoices don't get stuck in limbo. They route to a command phase that logs the rejection and generates a vendor notification.
- **Vendor tiers drive approval routing** — not just dollar amount. A $500 invoice from a new vendor still gets manager review. This shows how business rules shape workflow routing.
- **PO database is YAML files** — simple, readable, and demonstrates filesystem MCP for data access. In production you'd query an ERP system.

---

## README Outline

1. One-liner: "AI-powered invoice processing pipeline with tiered approval routing and audit-ready reconciliation"
2. What it does (paragraph)
3. Workflow diagram (ASCII showing the phase flow with all decision branches)
4. Quick start: `cd examples/invoice-processor && ao daemon start`
5. Try all three paths: drop sample-invoice-small/medium/large into input/
6. Agents table
7. How approval routing works (threshold table)
8. Decision contracts explained (3 decision points)
9. Configuration (thresholds, vendor tiers, validation rules)
10. AO features demonstrated
11. Requirements (no API keys needed — uses sample data)
