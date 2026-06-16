#!/bin/bash
set -e

ICON_DIR="/Users/sanjay/.opensrc/repos/github.com/itshover/itshover/master/icons"
OUTPUT_DIR="../icon-specs"
FAILURES=0

mkdir -p "$OUTPUT_DIR"

echo "Starting compilation of all itshover icons..."
echo "--------------------------------------------------"

# Look for tsx files
for file in "$ICON_DIR"/*.tsx; do
  # Exclude types.ts
  if [[ "$(basename "$file")" == "types.ts" ]]; then
    continue
  fi
  
  name=$(basename "$file" .tsx)
  echo -n "Compiling $name... "
  
  # Run transpile and capture errors
  if npx tsx bin/transpile.ts -i "$file" -o "$OUTPUT_DIR/$name.json" > /dev/null 2>&1; then
    echo "OK"
  else
    echo "FAILED"
    echo "Error compiling $file:"
    # Re-run to print output to stderr/stdout
    npx tsx bin/transpile.ts -i "$file" -o "$OUTPUT_DIR/$name.json" || true
    FAILURES=$((FAILURES + 1))
    exit 1
  fi
done

echo "--------------------------------------------------"
echo "Compilation complete. All icons compiled successfully!"
exit 0
