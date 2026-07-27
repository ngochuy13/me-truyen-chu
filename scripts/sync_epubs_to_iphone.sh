#!/usr/bin/env bash
#
# Sync các file .epub đã tải trên máy Mac sang app Metruyen Moi trên iPhone
# (thư mục Documents/books) để đọc offline. Dùng `devicectl` của Xcode 15+.
#
# Cách dùng:
#   scripts/sync_epubs_to_iphone.sh [device] [books_dir]
#     device    : tên hoặc UDID iPhone (mặc định: tự dò iPhone đang cắm)
#     books_dir : thư mục chứa .epub trên Mac (mặc định: <repo>/books)
#
# Ghi đè bằng biến môi trường: DEVICE, BOOKS_DIR, BUNDLE_ID
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

BUNDLE_ID="${BUNDLE_ID:-com.metruyen.metruyenMoi}"
BOOKS_DIR="${2:-${BOOKS_DIR:-$REPO_DIR/books}}"
DEST="Documents/books"

# Tự dò iPhone đang kết nối (ưu tiên máy đang "connected").
detect_device() {
  local tmp
  tmp="$(mktemp)"
  if ! xcrun devicectl list devices --json-output "$tmp" >/dev/null 2>&1; then
    rm -f "$tmp"
    return 1
  fi
  python3 - "$tmp" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
devices = data.get("result", {}).get("devices", [])
fallback = None
for dev in devices:
    if dev.get("hardwareProperties", {}).get("platform") != "iOS":
        continue
    ident = dev.get("identifier") or dev.get("hardwareProperties", {}).get("udid", "")
    if dev.get("connectionProperties", {}).get("tunnelState") == "connected":
        print(ident)
        break
    fallback = fallback or ident
else:
    if fallback:
        print(fallback)
PY
  rm -f "$tmp"
}

DEVICE="${1:-${DEVICE:-$(detect_device || true)}}"
if [[ -z "${DEVICE}" ]]; then
  echo "❌ Không tìm thấy iPhone. Cắm máy (đã mở khoá + tin tưởng) rồi thử lại," >&2
  echo "   hoặc truyền UDID: $0 <udid>" >&2
  exit 1
fi

if [[ ! -d "$BOOKS_DIR" ]]; then
  echo "❌ Không thấy thư mục sách: $BOOKS_DIR" >&2
  exit 1
fi

shopt -s nullglob
files=("$BOOKS_DIR"/*.epub)
if (( ${#files[@]} == 0 )); then
  echo "⚠️  Không có file .epub nào trong: $BOOKS_DIR"
  exit 0
fi

echo "📚 Sync ${#files[@]} truyện → iPhone [$DEVICE]"
echo "   $BOOKS_DIR  →  $BUNDLE_ID : $DEST"
echo

ok=0
fail=0
for f in "${files[@]}"; do
  name="$(basename "$f")"
  printf '  • %s … ' "$name"
  if xcrun devicectl device copy to \
        --device "$DEVICE" \
        --domain-type appDataContainer \
        --domain-identifier "$BUNDLE_ID" \
        --source "$f" \
        --destination "$DEST/$name" >/dev/null 2>&1; then
    echo "OK"
    ok=$((ok + 1))
  else
    echo "LỖI"
    fail=$((fail + 1))
  fi
done

echo
echo "✅ Xong: $ok thành công, $fail lỗi."
echo "   Mở app → tab Tải xuống → nhấn ↻ để thấy truyện mới."
