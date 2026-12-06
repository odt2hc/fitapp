#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WEB_DIR="$ROOT_DIR/build/web"
PUBSPEC="$ROOT_DIR/pubspec.yaml"

if [ ! -d "$WEB_DIR" ]; then
  echo "❌ Không tìm thấy $WEB_DIR. Hãy chạy flutter build web trước." >&2
  exit 1
fi

VER_LINE=$(grep -E '^version:[[:space:]]*' "$PUBSPEC" | head -n 1 | sed -E 's/^version:[[:space:]]*//; s/[[:space:]]+$//')
VER_NAME="${VER_LINE%%+*}"
BUILD_NUM="${VER_LINE##*+}"
STAMP="$(date -u +%Y%m%d%H%M%S)"
DEPLOY_ID="${VER_NAME}+${BUILD_NUM}-${STAMP}"

python3 - "$WEB_DIR" "$DEPLOY_ID" <<'PY'
import json
import os
import re
import sys

web_dir, deploy_id = sys.argv[1], sys.argv[2]

# 1. Cập nhật build/web/version.json với deploy_id
ver_path = os.path.join(web_dir, "version.json")
with open(ver_path, "r", encoding="utf-8") as f:
    ver_data = json.load(f)
ver_data["deploy_id"] = deploy_id
with open(ver_path, "w", encoding="utf-8") as f:
    json.dump(ver_data, f, separators=(",", ":"))

# 2. Cache-bust mainJsPath trong build/web/flutter_bootstrap.js
boot_path = os.path.join(web_dir, "flutter_bootstrap.js")
with open(boot_path, "r", encoding="utf-8") as f:
    boot_js = f.read()

pattern = re.compile(r'"mainJsPath"\s*:\s*"main\.dart\.js(?:\?v=[^"]*)?"')
updated_boot, count = pattern.subn(f'"mainJsPath":"main.dart.js?v={deploy_id}"', boot_js)
if count == 0:
    raise SystemExit("ERROR: Không tìm thấy mainJsPath: main.dart.js trong build/web/flutter_bootstrap.js")

with open(boot_path, "w", encoding="utf-8") as f:
    f.write(updated_boot)

# 3. Cache-bust flutter_bootstrap.js & nhúng __FITAPP_DEPLOY_ID__ trong build/web/index.html
idx_path = os.path.join(web_dir, "index.html")
with open(idx_path, "r", encoding="utf-8") as f:
    idx_html = f.read()

idx_html = idx_html.replace("__FITAPP_DEPLOY_ID__", deploy_id)
idx_html = re.sub(
    r'src="flutter_bootstrap\.js(?:\?v=[^"]*)?"',
    f'src="flutter_bootstrap.js?v={deploy_id}"',
    idx_html,
)
with open(idx_path, "w", encoding="utf-8") as f:
    f.write(idx_html)

print(f"✓ Prepared Web cache-busting deploy_id={deploy_id}")
PY

APK_OR_IPA=$(find "$WEB_DIR" -type f \( -name "*.apk" -o -name "*.ipa" \))
if [ -n "$APK_OR_IPA" ]; then
  echo "❌ Phát hiện file .apk/.ipa trong $WEB_DIR:" >&2
  echo "$APK_OR_IPA" >&2
  exit 1
fi
echo "✓ Xác nhận build/web sạch (không chứa .apk/.ipa)"
