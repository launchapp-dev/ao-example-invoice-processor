#!/usr/bin/env bash
# ingest-invoice.sh — Assigns a tracking ID and creates the workspace manifest
# Usage: bash scripts/ingest-invoice.sh <invoice-id>
set -euo pipefail

INVOICE_ID="${1:?Usage: ingest-invoice.sh <invoice-id>}"
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

INPUT_DIR="$PROJECT_ROOT/input"
WORKSPACE_DIR="$PROJECT_ROOT/workspace"
TIMESTAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
RUN_DATE="$(date -u +%Y%m%d)"

echo "[ingest] Starting ingestion for: $INVOICE_ID"
echo "[ingest] Timestamp: $TIMESTAMP"

# Create required directories
mkdir -p "$WORKSPACE_DIR"
mkdir -p "$PROJECT_ROOT/output/payments"
mkdir -p "$PROJECT_ROOT/output/reports"
mkdir -p "$PROJECT_ROOT/archive"

# Find the invoice file
INVOICE_FILE=""
for ext in md txt pdf; do
  candidate="$INPUT_DIR/$INVOICE_ID.$ext"
  if [[ -f "$candidate" ]]; then
    INVOICE_FILE="$candidate"
    break
  fi
done

if [[ -z "$INVOICE_FILE" ]]; then
  echo "[ingest] ERROR: No invoice file found in $INPUT_DIR for id: $INVOICE_ID"
  echo "[ingest] Expected: $INPUT_DIR/$INVOICE_ID.{md,txt,pdf}"
  exit 1
fi

echo "[ingest] Found invoice file: $INVOICE_FILE"

# Copy invoice to workspace for processing
cp "$INVOICE_FILE" "$WORKSPACE_DIR/$INVOICE_ID-source$(basename "$INVOICE_FILE" | sed 's/^[^.]*//')"
echo "[ingest] Copied invoice to workspace"

# Write the manifest
MANIFEST_FILE="$WORKSPACE_DIR/$INVOICE_ID-manifest.json"
cat > "$MANIFEST_FILE" <<JSON
{
  "invoice_id": "$INVOICE_ID",
  "source_file": "$INVOICE_FILE",
  "workspace_copy": "$WORKSPACE_DIR/${INVOICE_ID}-source$(basename "$INVOICE_FILE" | sed 's/^[^.]*//')",
  "ingested_at": "$TIMESTAMP",
  "run_date": "$RUN_DATE",
  "status": "ingested",
  "pipeline_version": "1.0"
}
JSON

echo "[ingest] Manifest written to: $MANIFEST_FILE"
echo "[ingest] Ingestion complete. Invoice $INVOICE_ID is ready for extraction."
