#!/usr/bin/env bash
# finalize.sh — Moves processed artifacts to archive and generates a processing summary
# Usage: bash scripts/finalize.sh <invoice-id>
set -euo pipefail

INVOICE_ID="${1:?Usage: finalize.sh <invoice-id>}"
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

WORKSPACE_DIR="$PROJECT_ROOT/workspace"
OUTPUT_DIR="$PROJECT_ROOT/output"
ARCHIVE_DIR="$PROJECT_ROOT/archive"
TIMESTAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
RUN_DATE="$(date -u +%Y%m%d)"

echo "[finalize] Starting finalization for invoice: $INVOICE_ID"

# Create archive directory for this invoice
INVOICE_ARCHIVE="$ARCHIVE_DIR/$RUN_DATE-$INVOICE_ID"
mkdir -p "$INVOICE_ARCHIVE/workspace"
mkdir -p "$INVOICE_ARCHIVE/output"

# Archive workspace files
echo "[finalize] Archiving workspace artifacts..."
for f in "$WORKSPACE_DIR"/$INVOICE_ID-*.json "$WORKSPACE_DIR"/$INVOICE_ID-*.md; do
  [[ -f "$f" ]] && cp "$f" "$INVOICE_ARCHIVE/workspace/" && echo "[finalize]   Archived: $(basename "$f")"
done

# Archive output files (payments and reports)
echo "[finalize] Archiving output files..."
for f in "$OUTPUT_DIR/payments"/$INVOICE_ID-* "$OUTPUT_DIR/reports"/$INVOICE_ID-*; do
  [[ -f "$f" ]] && cp "$f" "$INVOICE_ARCHIVE/output/" && echo "[finalize]   Archived: $(basename "$f")"
done

# Collect summary data
PAYMENT_AMOUNT="N/A"
VENDOR_NAME="Unknown"
INVOICE_NUMBER="Unknown"
APPROVED_BY="N/A"

EXTRACTED_FILE="$WORKSPACE_DIR/$INVOICE_ID-extracted.json"
PAYMENT_FILE="$OUTPUT_DIR/payments/$INVOICE_ID-payment.json"
RECONCILIATION_FILE="$OUTPUT_DIR/reports/$INVOICE_ID-reconciliation.json"

if [[ -f "$EXTRACTED_FILE" ]]; then
  VENDOR_NAME="$(python3 -c "import json; d=json.load(open('$EXTRACTED_FILE')); print(d.get('vendor_name','Unknown'))" 2>/dev/null || echo "Unknown")"
  INVOICE_NUMBER="$(python3 -c "import json; d=json.load(open('$EXTRACTED_FILE')); print(d.get('invoice_number','Unknown'))" 2>/dev/null || echo "Unknown")"
fi

if [[ -f "$PAYMENT_FILE" ]]; then
  PAYMENT_AMOUNT="$(python3 -c "import json; d=json.load(open('$PAYMENT_FILE')); print(d.get('payment_amount','N/A'))" 2>/dev/null || echo "N/A")"
  APPROVED_BY="$(python3 -c "import json; d=json.load(open('$PAYMENT_FILE')); print(d.get('approved_by','N/A'))" 2>/dev/null || echo "N/A")"
fi

RECON_STATUS="unknown"
if [[ -f "$RECONCILIATION_FILE" ]]; then
  RECON_STATUS="$(python3 -c "import json; d=json.load(open('$RECONCILIATION_FILE')); print(d.get('status','unknown'))" 2>/dev/null || echo "unknown")"
fi

# Write processing summary
SUMMARY_FILE="$INVOICE_ARCHIVE/processing-summary.json"
cat > "$SUMMARY_FILE" <<JSON
{
  "invoice_id": "$INVOICE_ID",
  "invoice_number": "$INVOICE_NUMBER",
  "vendor_name": "$VENDOR_NAME",
  "payment_amount": "$PAYMENT_AMOUNT",
  "approved_by": "$APPROVED_BY",
  "reconciliation_status": "$RECON_STATUS",
  "finalized_at": "$TIMESTAMP",
  "archive_path": "$INVOICE_ARCHIVE",
  "pipeline_status": "completed"
}
JSON

echo "[finalize] Processing summary written to: $SUMMARY_FILE"
echo "[finalize] Archive location: $INVOICE_ARCHIVE"
echo ""
echo "[finalize] ============================================"
echo "[finalize] Invoice Processing Complete"
echo "[finalize] Invoice ID:     $INVOICE_ID"
echo "[finalize] Invoice Number: $INVOICE_NUMBER"
echo "[finalize] Vendor:         $VENDOR_NAME"
echo "[finalize] Payment Amount: $PAYMENT_AMOUNT"
echo "[finalize] Approved By:    $APPROVED_BY"
echo "[finalize] Recon Status:   $RECON_STATUS"
echo "[finalize] ============================================"
