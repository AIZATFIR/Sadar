#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
bash scripts/prepare_browser_storage.sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
python3 scripts/normalize_isar_web_ids.py
flutter build web --release -t lib/main_sadar.dart --no-wasm-dry-run
cp version.json build/web/version.json
