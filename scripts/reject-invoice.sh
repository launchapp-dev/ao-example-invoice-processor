#!/usr/bin/env bash
# reject-invoice.sh — Logs invoice rejection and generates a vendor notification
# Usage: bash scripts/reject-invoice.sh <invoice-id>
set -euo pipefail

INVOICE_ID="${1:?Usage: reject-invoice.sh <invoice-id>}"
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

WORKSPACE_DIR="$PROJECT_ROOT/workspace"
OUTPUT_DIR="$PROJECT_ROOT/output"
TEMPLATE_FILE="$PROJECT_ROOT/templates/rejection-notice.md"
TIMESTAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

echo "[reject] Processing rejection for invoice: $INVOICE_ID"

mkdir -p "$OUTPUT_DIR/rejections"

# Read the rejection reason from workspace if it exists
REJECTION_FILE="$WORKSPACE_DIR/$INVOICE_ID-rejection.json"
VALIDATION_FILE="$WORKSPACE_DIR/$INVOICE_ID-validation.json"

REJECTION_REASON="Rejection reason not specified"
VENDOR_NAME="Unknown Vendor"
INVOICE_NUMBER="Unknown"

if [[ -f "$REJECTION_FILE" ]]; then
  REJECTION_REASON="$(python3 -c "import json,sys; d=json.load(open('$REJECTION_FILE')); print(d.get('reason', 'See rejection file'))" 2>/dev/null || echo "See $REJECTION_FILE")"
  echo "[reject] Read rejection reason from $REJECTION_FILE"
elif [[ -f "$VALIDATION_FILE" ]]; then
  REJECTION_REASON="$(python3 -c "import json,sys; d=json.load(open('$VALIDATION_FILE')); issues=d.get('blocking_issues',[]); print('; '.join(issues) if issues else d.get('reasoning','See validation file'))" 2>/dev/null || echo "See $VALIDATION_FILE")"
  echo "[reject] Read rejection reason from $VALIDATION_FILE"
fi

# Try to read vendor info from extracted data
EXTRACTED_FILE="$WORKSPACE_DIR/$INVOICE_ID-extracted.json"
if [[ -f "$EXTRACTED_FILE" ]]; then
  VENDOR_NAME="$(python3 -c "import json; d=json.load(open('$EXTRACTED_FILE')); print(d.get('vendor_name','Unknown Vendor'))" 2>/dev/null || echo "Unknown Vendor")"
  INVOICE_NUMBER="$(python3 -c "import json; d=json.load(open('$EXTRACTED_FILE')); print(d.get('invoice_number','Unknown'))" 2>/dev/null || echo "Unknown")"
fi

# Write rejection log
LOG_FILE="$OUTPUT_DIR/rejections/$INVOICE_ID-rejection-log.json"
cat > "$LOG_FILE" <<JSON
{
  "invoice_id": "$INVOICE_ID",
  "invoice_number": "$INVOICE_NUMBER",
  "vendor_name": "$VENDOR_NAME",
  "rejected_at": "$TIMESTAMP",
  "rejection_reason": "$REJECTION_REASON",
  "status": "rejected"
}
JSON
echo "[reject] Rejection log written to: $LOG_FILE"

# Generate vendor notification from template
NOTICE_FILE="$OUTPUT_DIR/rejections/$INVOICE_ID-rejection-notice.md"
if [[ -f "$TEMPLATE_FILE" ]]; then
  sed \
    -e "s/{{INVOICE_ID}}/$INVOICE_ID/g" \
    -e "s/{{INVOICE_NUMBER}}/$INVOICE_NUMBER/g" \
    -e "s/{{VENDOR_NAME}}/$VENDOR_NAME/g" \
    -e "s/{{REJECTION_REASON}}/$REJECTION_REASON/g" \
    -e "s/{{TIMESTAMP}}/$TIMESTAMP/g" \
    "$TEMPLATE_FILE" > "$NOTICE_FILE"
  echo "[reject] Vendor rejection notice written to: $NOTICE_FILE"
else
  cat > "$NOTICE_FILE" <<MD
# Invoice Rejection Notice

**Date:** $TIMESTAMP
**Vendor:** $VENDOR_NAME
**Invoice Number:** $INVOICE_NUMBER
**Invoice ID:** $INVOICE_ID

Dear $VENDOR_NAME,

We are unable to process your invoice ($INVOICE_NUMBER) for the following reason:

$REJECTION_REASON

Please review the details and resubmit a corrected invoice if applicable.

Regards,
Accounts Payable
Horizon Tech Solutions
MD
  echo "[reject] Vendor rejection notice generated (no template found)"
fi

echo "[reject] Invoice $INVOICE_ID rejection processing complete."
