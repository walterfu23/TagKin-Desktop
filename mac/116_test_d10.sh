#!/usr/bin/env bash
# 116_test_d10.sh — D10 Knowledge Corrections & Comments UI regression:
# tag add/edit/remove/undo, captured-at, key-period bounds, comments;
# R10/R1/R5/R8 §5 mandatory assertions.
# Naming: NNN_test_dN.sh for desktop subsystem regression mac entry points.
set -euo pipefail
MAC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_env.sh
source "${MAC_DIR}/_env.sh"

echo "==> flutter analyze"
flutter analyze

echo "==> flutter test (unit/widget + D10 corrections/comments)"
tagkin_flutter_test

tagkin_r8_secret_scan

echo "==> integration smoke (knowledge corrections UI on macOS)"
tagkin_macos_integration_test integration_test/knowledge_corrections_test.dart

echo "==> D10 regression complete"
