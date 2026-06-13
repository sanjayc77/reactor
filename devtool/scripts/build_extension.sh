#!/bin/bash

# Exit on error
set -e

# Get the directory of this script (root/devtool/scripts)
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
REPO_ROOT="$( cd "$SCRIPT_DIR/../.." && pwd )"

EXT_PKG="$REPO_ROOT/devtool"
RUNTIME_DEVTOOLS="$REPO_ROOT/devtool/extension/devtools"

echo "==> Resolving extension dependencies..."
cd "$EXT_PKG"
flutter pub get

echo "==> Building DevTools extension web app..."
dart run devtools_extensions build_and_copy \
  --source="$EXT_PKG" \
  --dest="$RUNTIME_DEVTOOLS"

echo "==> Successfully bundled extension into $RUNTIME_DEVTOOLS/build/"
