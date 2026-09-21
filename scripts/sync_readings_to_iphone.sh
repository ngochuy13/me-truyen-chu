#!/usr/bin/env bash
#
# Sync danh sách "Đang đọc" (local_readings) từ máy Mac (desktop) sang iPhone.
#
# Kho "Đang đọc" giờ là một kho chung cho mọi nguồn, lưu trong SharedPreferences
# của app (khoá `flutter.local_readings`). Script này:
#   1. Tắt app trên iPhone (tránh NSUserDefaults ghi đè lại file khi tắt app).
#   2. Đọc kho đang có trên iPhone (cả bản chung) + kho trên desktop.
#   3. Trộn theo đúng luật của app — với mỗi cặp (source, bookId) giữ bản có
#      updatedAt MỚI NHẤT; vừa đẩy desktop→iPhone vừa KHÔNG làm mất bản mới hơn
#      trên iPhone.
#   4. Ghi file prefs trộn lại vào container của app rồi mở lại app.
#
# Cách dùng:
#   scripts/sync_readings_to_iphone.sh [device] [flags]
#     device : tên hoặc UDID iPhone (mặc định: tự dò máy đang cắm)
#   Flags:
#     --full        Đẩy luôn toàn bộ trạng thái desktop sang iPhone (settings,
#                   backend, token login...). Mặc định chỉ sync mục "Đang đọc".
#     --no-kill     Không tắt app trước khi ghi (có thể bị app ghi đè).
#     --no-relaunch Không tự mở app sau khi sync.
#     -h|--help     In hướng dẫn này.
#   Ghi đè bằng biến môi trường: DEVICE, BUNDLE_ID (iOS), DESKTOP_BUNDLE_ID (macOS),
#   DESKTOP_PREFS, SYNC_MODE
#
# LƯU Ý: cần Xcode 15+ (devicectl). App nên được tắt trước khi ghi; mặc định
# script tự tắt và mở lại.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=lib/detect_iphone.sh
source "$SCRIPT_DIR/lib/detect_iphone.sh"

BUNDLE_ID="${BUNDLE_ID:-ai.autonomous.metruyenchu}"
# macOS và iOS giờ dùng CHUNG bundle id (ai.autonomous.metruyenchu) — trước kia
# lệch nhau vì App ID cũ kẹt team khác. Vẫn cho override để chạy với bản cũ.
DESKTOP_BUNDLE_ID="${DESKTOP_BUNDLE_ID:-$BUNDLE_ID}"
MODE="${SYNC_MODE:-readings}"
DESKTOP_PREFS="${DESKTOP_PREFS:-$HOME/Library/Preferences/$DESKTOP_BUNDLE_ID.plist}"
PREFS_REL="Library/Preferences/$BUNDLE_ID.plist"

usage() { sed -n '1,30p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' | sed -n '/Cách dùng:/,$p'; }

# --- Đọc tham số ---
DEVICE_ARG=""
DO_KILL=1
DO_RELAUNCH=1
for arg in "$@"; do
  case "$arg" in
    --full)        MODE="full" ;;
    --no-kill)     DO_KILL=0 ;;
    --no-relaunch) DO_RELAUNCH=0 ;;
    -h|--help)     usage; exit 0 ;;
    -*)            echo "❌ Cờ không hiểu: $arg" >&2; usage >&2; exit 1 ;;
    *)             DEVICE_ARG="$arg" ;;
  esac
done

DEVICE="${DEVICE_ARG:-${DEVICE:-$(detect_iphone || true)}}"
if [[ -z "$DEVICE" ]]; then
  echo "❌ Không tìm thấy iPhone. Cắm máy (đã mở khoá + tin tưởng) rồi thử lại," >&2
  echo "   hoặc truyền UDID: $0 <udid>" >&2
  exit 1
fi
[[ -f "$DESKTOP_PREFS" ]] || { echo "❌ Không thấy kho desktop: $DESKTOP_PREFS" >&2; exit 1; }

echo "📱 iPhone: $DEVICE"
echo "📄 Desktop prefs: $DESKTOP_PREFS"
echo "🗂  Chế độ: ${MODE} (${MODE} == readings ? chỉ \"Đang đọc\" : toàn bộ trạng thái)"
echo

# --- (1) Tắt app để NSUserDefaults không ghi đè ---
if (( DO_KILL )); then
  echo "⏹️  Tắt app trên iPhone…"
  xcrun devicectl device process terminate --device "$DEVICE" "$BUNDLE_ID" >/dev/null 2>&1 || true
fi

# --- (2) Kéo kho hiện có trên iPhone (nếu app từng mở -> có file) ---
TMP="$(mktemp -d)"
PHONE_PREFS="$TMP/phone.plist"
MERGED="$TMP/merged.plist"
echo "📥 Đọc kho đang có trên iPhone…"
if ! xcrun devicectl device copy from \
      --device "$DEVICE" --domain-type appDataContainer \
      --domain-identifier "$BUNDLE_ID" \
      --source "$PREFS_REL" --destination "$PHONE_PREFS" >/dev/null 2>&1; then
  echo "   (app chưa từng mở trên iPhone — sẽ bắt đầu chỉ từ dữ liệu desktop)"
  PHONE_PREFS=""
fi

echo "🔀 Trộn (giữ bản mới nhất)…"
"$SCRIPT_DIR/lib/merge_readings.py" "$DESKTOP_PREFS" "$PHONE_PREFS" "$MODE" "$MERGED"

# --- (3) Đẩy lại vào container ---
echo "📤 Ghi kho đã trộn vào app…"
if ! xcrun devicectl device copy to \
      --device "$DEVICE" --domain-type appDataContainer \
      --domain-identifier "$BUNDLE_ID" \
      --source "$MERGED" --destination "$PREFS_REL" >/dev/null 2>&1; then
  echo "❌ Không ghi được vào container app. Kiểm tra app đã cài chưa / máy đã mở khoá." >&2
  rm -rf "$TMP"
  exit 1
fi
rm -rf "$TMP"

# --- (4) Mở lại app ---
if (( DO_RELAUNCH )); then
  echo "🚀 Mở app…"
  if ! xcrun devicectl device process launch --device "$DEVICE" "$BUNDLE_ID" >/dev/null 2>&1; then
    echo "   (không tự mở được — máy đang khoá hoặc profile chưa tin cậy; bấm icon app)"
  fi
fi

echo
echo "✅ Xong: đã sync \"Đang đọc\" từ desktop lên iPhone."
echo "   Mở tab Đang đọc để thấy danh sách mới."
