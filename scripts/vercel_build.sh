#!/usr/bin/env bash
set -euo pipefail

echo "=== Vercel Flutter Web Build Engine ==="
if [ ! -d "flutter" ]; then
  echo "Cloning Flutter SDK stable branch..."
  git clone https://github.com/flutter/flutter.git -b stable --depth 1 flutter
fi

export PATH="$(pwd)/flutter/bin:$PATH"
bash scripts/build_web.sh

echo "=== Build Web Complete ==="
