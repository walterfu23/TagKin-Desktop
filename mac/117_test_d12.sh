#!/usr/bin/env bash
# 117_test_d12.sh — D12 Per-screen Undo/Redo regression:
# UndoController LIFO; Review correction undo/redo; read-only corrections history;
# R10/R1/R5/R8 §5 mandatory assertions.
# Naming: NNN_test_dN.sh for desktop subsystem regression mac entry points.
set -euo pipefail
MAC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_env.sh
source "${MAC_DIR}/_env.sh"

echo "==> flutter analyze"
flutter analyze

echo "==> flutter test (unit/widget + D12 undo)"
tagkin_flutter_test test/undo/undo_controller_test.dart test/undo/undo_depth_badge_test.dart test/undo/folders_undo_test.dart test/review_controller_test.dart test/knowledge_corrections_ui_test.dart

tagkin_r8_secret_scan

echo "==> integration smoke (knowledge corrections + screen undo on macOS)"
tagkin_macos_integration_test integration_test/knowledge_corrections_test.dart

echo "==> D12 regression complete"
