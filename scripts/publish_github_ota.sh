#!/usr/bin/env bash
set -euo pipefail

# Kịch bản 1 lệnh xuất bản APK lên GitHub Releases 24/7 (odt2hc/fitapp)
# và đồng bộ Firestore system_config/app_release sau khi xác minh tải HTTP 200.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ -z "${GITHUB_TOKEN:-}" ] && [ -f "$SCRIPT_ROOT/token" ]; then
  GITHUB_TOKEN="$(tr -d '[:space:]' < "$SCRIPT_ROOT/token")"
  export GITHUB_TOKEN
fi

if [ -z "${GITHUB_TOKEN:-}" ]; then
  echo "❌ Thiếu biến môi trường GITHUB_TOKEN (Personal Access Token có quyền repo)."
  echo "Hãy tạo token tại https://github.com/settings/tokens hoặc lưu vào $SCRIPT_ROOT/token rồi chạy:"
  echo "  ./scripts/publish_github_ota.sh"
  exit 1
fi

REPO_SLUG="odt2hc/fitapp"
RAW_VER="$(grep '^version:' pubspec.yaml | head -n 1 | awk '{print $2}')"
VERSION_NAME="${RAW_VER%%+*}"
BUILD_NUM="${RAW_VER#*+}"
TAG_NAME="v${VERSION_NAME}"
APK_PATH="$ROOT_DIR/build/app/outputs/flutter-apk/app-release.apk"

if [ ! -f "$APK_PATH" ]; then
  echo "❌ Không tìm thấy file APK tại $APK_PATH. Hãy chạy 'flutter build apk --release' trước."
  exit 1
fi

echo "🚀 Xuất bản FitApp ${TAG_NAME} (Build ${BUILD_NUM}) lên GitHub Releases (${REPO_SLUG})..."

python3 - <<PY
import datetime
import json
import os
import subprocess
import urllib.error
import urllib.request

token = os.environ["GITHUB_TOKEN"]
repo = "${REPO_SLUG}"
version_name = "${VERSION_NAME}"
build_num = "${BUILD_NUM}"
tag = "${TAG_NAME}"
apk_path = "${APK_PATH}"

gh_headers = {
    "Authorization": f"Bearer {token}",
    "Accept": "application/vnd.github+json",
    "User-Agent": "FitApp-OTA-Publisher",
}

def gh_req(url, method="GET", data=None, content_type="application/json"):
    headers = dict(gh_headers)
    if data is not None:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    with urllib.request.urlopen(req, timeout=120) as resp:
        raw = resp.read().decode("utf-8") if resp.length != 0 else ""
        return resp.status, (json.loads(raw) if raw.strip() else {})

# 1. Tìm hoặc tạo GitHub Release cho tag vX.Y.Z
release = None
try:
    _, release = gh_req(f"https://api.github.com/repos/{repo}/releases/tags/{tag}")
    print(f"✓ Đã tìm thấy release {tag}")
except urllib.error.HTTPError as e:
    if e.code == 404:
        payload = json.dumps({
            "tag_name": tag,
            "name": f"FitApp {tag} (Build {build_num})",
            "body": f"FitApp {tag} (Build {build_num}) - Cập nhật OTA Cloud 24/7 qua HTTPS.",
            "draft": False,
            "prerelease": False,
        }).encode("utf-8")
        _, release = gh_req(f"https://api.github.com/repos/{repo}/releases", method="POST", data=payload)
        print(f"✓ Đã tạo mới release {tag}")
    else:
        raise

upload_base = release["upload_url"].split("{")[0]
existing_assets = {a["name"]: a["id"] for a in release.get("assets", [])}

with open(apk_path, "rb") as f:
    apk_bytes = f.read()

for asset_name in (f"FitApp-{tag}-release.apk", "FitApp-latest.apk"):
    if asset_name in existing_assets:
        asset_id = existing_assets[asset_name]
        del_req = urllib.request.Request(
            f"https://api.github.com/repos/{repo}/releases/assets/{asset_id}",
            headers=gh_headers,
            method="DELETE",
        )
        with urllib.request.urlopen(del_req, timeout=30):
            pass
    print(f"⬆️ Đang tải {asset_name} ({len(apk_bytes)} bytes) lên GitHub Releases...")
    _, uploaded = gh_req(
        f"{upload_base}?name={asset_name}",
        method="POST",
        data=apk_bytes,
        content_type="application/vnd.android.package-archive",
    )
    print(f"✓ Đã tải xong {asset_name}: {uploaded.get('browser_download_url')}")

download_url = f"https://github.com/{repo}/releases/download/{tag}/FitApp-{tag}-release.apk"

# 2. Xác minh link GitHub Releases trả HTTP 200 trước khi ghi lên Firestore
head_res = subprocess.run(
    ["curl", "-sIL", "-o", "/dev/null", "-w", "%{http_code}", download_url],
    capture_output=True,
    text=True,
)
if head_res.stdout.strip() != "200":
    raise SystemExit(f"❌ Link GitHub Releases chưa sẵn sàng (HTTP {head_res.stdout.strip()}): {download_url}")
print(f"✓ Xác minh tải công khai GitHub Releases: HTTP 200 OK")

# 3. Cập nhật Firestore system_config/app_release bằng Firebase CLI OAuth token
subprocess.run(
    ["/Users/odt2hc/.local/nodejs/node-v24.2.0-darwin-arm64/bin/firebase", "projects:list"],
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
)
cfg_path = os.path.expanduser("~/.config/configstore/firebase-tools.json")
with open(cfg_path, "r") as f:
    fb_token = json.load(f).get("tokens", {}).get("access_token", "")
if not fb_token:
    raise SystemExit("❌ Không tìm thấy Firebase token trong ~/.config/configstore/firebase-tools.json")

now_iso = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
release_date = datetime.datetime.now().strftime("%d/%m/%Y")
fs_url = "https://firestore.googleapis.com/v1/projects/olympicday/databases/(default)/documents/system_config/app_release"
fs_payload = {
    "fields": {
        "versionName": {"stringValue": version_name},
        "buildNumber": {"integerValue": str(build_num)},
        "releaseDate": {"stringValue": release_date},
        "downloadUrl": {"stringValue": download_url},
        "releaseNotes": {
            "arrayValue": {
                "values": [
                    {"stringValue": "Chuẩn Cơ sinh học S&C & Nắm bắt Mức Tạ: áp dụng Progressive Overload cho bài đa khớp chủ lực (Squat, RDL, DL...) và Double Progression cho bài cô lập, kèm trần an toàn theo Cân nặng & InBody (SMM, % mỡ, tuổi, chấn thương)."},
                    {"stringValue": "Chia sẻ Hồ sơ (Profile) Chế độ Chỉ Xem: tạo mã FIT-XXXXXX hoặc link Web (fitapp-pt.web.app/?share=...) để người nhận xem giáo án, InBody, dinh dưỡng & tiến độ mà không thể chỉnh sửa hay xóa dữ liệu."},
                    {"stringValue": "Gợi ý bài tập tiếp theo & Combo Thân trên / Thân dưới thông minh: tránh trùng nhóm cơ đang mỏi, cân bằng Thân trên–Thân dưới & Mặt trước–Mặt sau, kèm chuỗi Superset tập chung."},
                    {"stringValue": "Website trực tuyến 24/7 tại https://fitapp-pt.web.app đồng bộ hai chiều với App Android qua Firebase Firestore & Cloud OTA HTTPS."},
                ]
            }
        },
        "updatedAt": {"timestampValue": now_iso},
    }
}
fs_req = urllib.request.Request(
    fs_url,
    data=json.dumps(fs_payload).encode("utf-8"),
    headers={
        "Authorization": f"Bearer {fb_token}",
        "Content-Type": "application/json",
    },
    method="PATCH",
)
with urllib.request.urlopen(fs_req, timeout=20) as resp:
    print(f"✓ Đã đồng bộ Firestore system_config/app_release: HTTP {resp.status} -> {download_url}")
PY
