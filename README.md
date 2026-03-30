# Invoice Processor

AI-powered invoice processing pipeline with tiered approval routing and audit-ready reconciliation.

---

## What It Does

Drop an invoice file into `input/` and the pipeline handles everything: data extraction,
purchase order matching, business-rule validation, tiered approval routing (auto / manager /
director), payment instruction generation, and final reconciliation — all with a complete
audit trail in `output/reports/`.

Three sample invoices are included — one for each approval path.

---

## Workflow Diagram

```
                          ┌─────────────────┐
                          │  ingest-invoice  │  (command: assign ID, create manifest)
                          └────────┬────────┘
                                   │
                          ┌────────▼────────┐
                          │  extract-data   │  data-extractor (Haiku)
                          └────────┬────────┘
                                   │
                          ┌────────▼─────────────┐
                          │ match-purchase-order  │  po-matcher (Sonnet)
                          └──┬──────────┬─────┬──┘
                             │          │     │
                         matched    partial  unmatched
                             │          │     │
                             └────┬─────┘     │
                                  │           │
                                  │      ┌────▼──────────────┐
                                  │      │  manual-po-review  │  (human gate)
                                  │      └────┬──────────┬───┘
                                  │        approved    rejected
                                  │           │            │
                                  └─────┬─────┘           │
                                        │                  │
                          ┌─────────────▼───────┐         │
                          │   validate-invoice   │  validator (Sonnet)
                          └──┬─────────┬──────┬─┘         │
                             │         │      │            │
                           valid  needs-   invalid         │
                             │   correction   │            │
                             │       │        │            │
                             │  ┌────▼──┐     └────────────┼──►┌───────────────┐
                             │  │(rework│                  │   │ reject-invoice│ (command)
                             │  │back to│  ◄───────────────┘   └───────────────┘
                             │  │extract│
                             │  └───────┘
                             │
                    ┌────────▼────────┐
                    │  route-approval │  approval-router (Haiku)
                    └──┬──────┬─────┬─┘
                       │      │     │
                  auto- manager director
                 approve approve approve
                       │      │     │
                       │  ┌───▼──┐ ┌▼────────────────┐
                       │  │mgr   │ │director-gate     │
                       │  │gate  │ │(human: high-value)│
                       │  └──┬───┘ └────┬─────────────┘
                       │  approved    approved
                       │     │           │
                       │  rejected    rejected ──► reject-invoice
                       │     │           │
                       └──┬──┘───────────┘
                          │
                 ┌────────▼────────┐
                 │ generate-payment│  payment-generator (Sonnet)
                 └────────┬────────┘
                          │
                 ┌────────▼────────┐
                 │    reconcile    │  reconciler (Opus) + sequential-thinking
                 └────────┬────────┘
                          │
                 ┌────────▼────────┐
                 │    finalize     │  (command: archive, summary)
                 └─────────────────┘
```

---

## Quick Start

```bash
cd examples/invoice-processor
ao daemon start

# Try the auto-approval path (< $1,000, trusted vendor)
ao queue enqueue \
  --title "sample-invoice-small" \
  --description "Office supplies from Acme — auto-approve path" \
  --workflow-ref process-invoice

# Try the manager-approval path ($5,400, standard vendor)
ao queue enqueue \
  --title "sample-invoice-medium" \
  --description "Cloud hosting from CloudHost Pro — manager approval path" \
  --workflow-ref process-invoice

# Try the director-approval path ($46,800, high-risk vendor)
ao queue enqueue \
  --title "sample-invoice-large" \
  --description "Construction Phase 1 from BuildRight — director approval path" \
  --workflow-ref process-invoice
```

---

## Agents

| Agent | Model | Role |
|---|---|---|
| **data-extractor** | claude-haiku-4-5 | Reads raw invoice, extracts structured JSON fields (vendor, line items, amounts, dates, PO reference) |
| **po-matcher** | claude-sonnet-4-6 | Compares invoice line items against PO database, flags quantity/price discrepancies |
| **validator** | claude-sonnet-4-6 | Validates math, taxes, required fields, date sanity, duplicate detection, policy rules |
| **approval-router** | claude-haiku-4-5 | Determines approval tier (auto/manager/director) based on amount and vendor risk |
| **payment-generator** | claude-sonnet-4-6 | Generates structured payment instruction files with GL coding and payment details |
| **reconciler** | claude-opus-4-6 | Final audit — cross-checks payment against invoice, PO, and validation. Produces audit report. |

---

## Approval Routing

The `approval-router` applies these rules in order (first match wins):

| Tier | Conditions | Approval Path |
|---|---|---|
| **director-approve** | Amount > $25,000 **OR** vendor = high-risk | Director manual gate |
| **manager-approve** | Amount $1,000–$25,000 **OR** vendor = standard/new | Manager manual gate |
| **auto-approve** | Amount < $1,000 **AND** vendor = trusted | No human gate — proceeds directly |

The three sample invoices each trigger a different path:
- `sample-invoice-small.md` — $807.30, Acme (trusted) → **auto-approve**
- `sample-invoice-medium.md` — $5,400.00, CloudHost Pro (standard) → **manager-approve**
- `sample-invoice-large.md` — $46,800.00, BuildRight (high-risk) → **director-approve**

---

## Decision Contracts

Three agents issue routing verdicts:

### 1. PO Matching (`match-purchase-order`)
| Verdict | Meaning | Next Phase |
|---|---|---|
| `matched` | All line items match within tolerance | → validate-invoice |
| `partial` | PO found but discrepancies exist | → validate-invoice (with flags) |
| `unmatched` | No PO found or blocking discrepancies | → manual-po-review (human) |

### 2. Validation (`validate-invoice`)
| Verdict | Meaning | Next Phase |
|---|---|---|
| `valid` | All checks pass | → route-approval |
| `needs-correction` | Minor fixable issues | → extract-data (rework, max 2x) |
| `invalid` | Blocking failure (bad math, duplicate, etc.) | → reject-invoice |

### 3. Approval Routing (`route-approval`)
| Verdict | Meaning | Next Phase |
|---|---|---|
| `auto-approve` | No gate needed | → generate-payment |
| `manager-approve` | Manager review required | → manager-gate |
| `director-approve` | Director review required | → director-gate |

---

## Configuration

### `config/approval-thresholds.yaml`
Dollar thresholds for each approval tier and special-case rules (first invoice from new vendor, non-PO invoice minimums).

### `config/vendor-tiers.yaml`
Definitions and criteria for each vendor risk tier: trusted, standard, new, high-risk.

### `config/validation-rules.yaml`
Business rules: math tolerances, required fields, duplicate detection window, policy flags, GL coding defaults.

### `data/vendors/vendor-registry.yaml`
Vendor master data including risk tier assignment, payment method preference, and banking details.

### `data/purchase-orders/`
PO database — one YAML file per PO with line items, quantities, unit prices, and GL codes.

---

## Output Artifacts

After a successful run, find artifacts at:

```
output/
  payments/
    <invoice-id>-payment.json   — Structured payment data
    <invoice-id>-payment.md     — Human-readable payment instruction
  reports/
    <invoice-id>-reconciliation.json   — Audit reconciliation data
    <invoice-id>-reconciliation.md     — Human-readable audit report
archive/
  YYYYMMDD-<invoice-id>/
    workspace/    — All intermediate artifacts
    output/       — Payment and report copies
    processing-summary.json   — One-page processing summary
```

---

## AO Features Demonstrated

| Feature | Where |
|---|---|
| **Command phases** | `ingest-invoice`, `reject-invoice`, `finalize` — shell scripts for non-AI work |
| **Decision contracts** | PO matching (3 verdicts), validation (3 verdicts), approval routing (3 verdicts) |
| **Manual approval gates** | `manual-po-review`, `manager-gate`, `director-gate` |
| **Rework loops** | `needs-correction` verdict loops back to `extract-data` (max 2 attempts) |
| **Multi-agent pipeline** | 6 specialized agents across the invoice lifecycle |
| **Multi-model routing** | Haiku for extraction/routing, Sonnet for analysis, Opus for reconciliation |
| **Verdict-based routing** | Complex branching — 9 distinct routing paths through the pipeline |
| **Filesystem MCP** | Reading invoices, PO database, writing workspace and output artifacts |
| **Sequential-thinking MCP** | Used by reconciler for structured step-by-step cross-checking |

---

## Requirements

No external API keys needed — this example uses local files only.

**Runtime requirements:**
- `ao` CLI with daemon support
- Node.js (for MCP servers via npx)
- Python 3 (used by shell scripts for JSON parsing)
- `@modelcontextprotocol/server-filesystem` (auto-installed by npx)
- `@modelcontextprotocol/server-sequential-thinking` (auto-installed by npx)

**To add real invoices:**
1. Drop your invoice as a `.md` or `.txt` file in `input/`
2. Add your vendor to `data/vendors/vendor-registry.yaml`
3. Add the referenced PO to `data/purchase-orders/`
4. Run: `ao queue enqueue --title "<invoice-filename-without-extension>" --workflow-ref process-invoice`

**To connect real payment systems:**
The `payment-generator` agent writes structured JSON to `output/payments/`. In production,
replace or extend the payment generation step to submit to your payment gateway (Stripe,
banking API, ERP system). The JSON schema is intentional — it's designed to be consumed
by downstream integrations.
