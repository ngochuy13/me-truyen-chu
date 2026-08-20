#!/bin/bash
# Night DEEP research loop — worker 2. Chạy bởi launchd com.metruyen.research
# (StartInterval ~90 phút). KHÁC night_loop.sh (probe HTTP status + pointer scan):
# script này viết Ý KIẾN THẬT (file:line + P1/P2/P3) bằng cách đọc code + proxy
# qua 1 lần chạy claude headless, và fingerprint sâu một nguồn alive/chưa tích hợp
# mỗi chu kỳ. KHÔNG sửa code — chỉ research + log + đề xuất.
#
# Vì chạy headless call claude tốn token, mỗi chu kỳ chỉ làm ĐÚNG MỘT task:
#  - chẵn: UI/UX/perf — 1 chủ đề rota, claude đọc code thật -> bảng P1/P2/P3
#  - lẻ:   nguồn mới — fingerprint sâu 1 nguồn alive -> engine/selector/đề xuất
set -u

export PATH="/Users/macbook/.local/bin:/Users/macbook/WorkPlace/Flutter/flutter/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
export LANG=en_US.UTF-8
CLAUDE="/Users/macbook/.local/bin/claude"
ROOT="/Users/macbook/WorkPlace/Hackathon/me-truyen-chu"
APP="$ROOT/metruyen_moi"
DOCS="$ROOT/docs"
DAY="$(date '+%Y-%m-%d')"
TS="$(date '+%Y-%m-%d %H:%M %Z')"

UIUX="$DOCS/research-loop-uiux-$DAY.md"
NGUON="$DOCS/research-loop-nguon-$DAY.md"
FPR="$DOCS/research-loop-nguon-agent-$DAY.md"   # fingerprint findings
ACTION="$DOCS/research-loop-log-$DAY.md"
STATE="$DOCS/nightloop-state-$DAY.txt"

mkdir -p "$DOCS"

# --- rota: dùng epoch/5400 giờ (5.4k ~ 1 lần/90') để chọn chẵn/lẻ + topic ---
SLOT=$(( $(date +%s) / 5400 ))
PARITY=$(( SLOT % 2 ))
TOPIC=$(( SLOT % 10 ))

log(){ printf -- "- %s\n" "$1" >> "$ACTION"; }

if [ "$PARITY" -eq 0 ]; then
  # ===== UI/UX / PERF — 1 chủ đề rota, claude đọc code thật → ý kiến =====
  case $TOPIC in
    0) FOCUS="Trong metruyen_moi/lib/services/source/source_http.dart: đánh giá dedup in-flight request, retry/backoff cho chapter GET, và thiếu gì để reader không lỗi khi sóng yếu. Cho file:line + P1/P2/P3.";;
    1) FOCUS="Trong metruyen_moi/lib/pages/reader_page.dart: đánh giá _navFuture không reset khi lỗi/rỗng (mục lục chết âm thầm). Cho file:line + cách sửa 2 dòng + P1.";;
    2) FOCUS="Trong metruyen_moi/lib/services/metruyen_api.dart: đánh giá bộ TTL-cache _Entry — có prune entry hết hạn không? Rò RAM phiên? Cho file:line + P1/P2/P3.";;
    3) FOCUS="Trong metruyen_moi/lib/pages/reader_page.dart: slider cỡ chữ setState rebuild toàn reader mỗi nấc — cách tách pane text để chỉ rebuild text. Cho file:line + đề xuất.";;
    4) FOCUS="Trong metruyen_moi/lib/pages/home_page.dart + services/source: đánh giá prefetch ảnh cover đúng cỡ, RepaintBoundary, Semantics. Cho file:line + còn thiếu gì.";;
    5) FOCUS="Trong metruyen_moi/lib/pages/reader/reader_scroll_keeper.dart + reading_progress.dart: đánh giá restore vị trí đọc theo layout — có rò/timer/render ngoài build? Cho file:line + P1/P2/P3.";;
    6) FOCUS="Trong metruyen_moi/lib/pages/reading_page.dart + search_page.dart + download_page.dart: load-more im lặng & thiếu in-flight guard — đề xuất skeleton/guard tại file:line.";;
    7) FOCUS="Trong metruyen_moi/lib/pages/detail_page.dart: BackdropFilter blur sigma, split component, D1 chặn reader khi chapter locked. Cho file:line + còn giật đâu.";;
    8) FOCUS="Trong metruyen_moi/lib/widgets/ (app_cover, skeleton) + image_cache.dart: decode-width, cache size RAM, skeleton. Cho file:line + P1/P2/P3.";;
    9) FOCUS="Accessibility: Semantics cho nút icon-only trong reader_page.dart (_TapZone, icon chương trước/sau, mục lục) + hero. Liệt kê file:line cần thêm Semantics.";;
  esac
  {
    echo ""
    echo "## 🔬 DEEP UI/UX — ngày $DAY · slot $SLOT ($TS)"
    echo "> Chủ đề: **$FOCUS**"
  } >> "$UIUX" 2>> "$UIUX"
  out="$("$CLAUDE" -p --permission-mode acceptEdits --allowedTools "Read,Grep,Bash" --dangerously-skip-permissions \
    "Bạn là reviewer senior Flutter. KHÔNG sửa file, KHÔNG ghi file. Chỉ trả về MARKDOWN ngắn gọn.\n$FOCUS\n\nĐọc code thật trong metruyen_moi/lib, trích file:line và đưa kết luận có tác động + P1/P2/P3. Nếu không có vấn đề thật thì nói rõ 'không có vấn đề mới' thay vì bịa." 2>&1)"
  { echo "$out"; echo ""; } >> "$UIUX" 2>> "$UIUX"
  log "DEEP UI/UX slot=$SLOT topic=$TOPIC — xem research-loop-uiux-$DAY.md"

else
  # ===== NGUỒN MỚI — fingerprint sâu 1 nguồn alive/chưa tích hợp =====
  # Chọn nguồn tiếp theo còn 'alive' hoặc 'trying' nhưng chưa nằm trong source_registry.
  REG="$APP/lib/services/source/source_registry.dart"
  CAND="$(grep -E $'\talive|\ttrying' "$STATE" 2>/dev/null | awk '{print $1}' | head -40)"
  UNREG=()
  for d in $CAND; do
    if ! grep -qi "$d" "$REG" 2>/dev/null; then UNREG+=("$d"); fi
  done
  if [ "${#UNREG[@]}" -lt 1 ]; then
    log "DEEP nguồn: không còn nguồn alive chưa tích hợp — dừng fingerprint đêm nay."
  else
    D="${UNREG[0]}"
    UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126 Safari/537.36"
    HOME_BODY="$(curl -s -m 15 -A "$UA" "https://$D/" 2>/dev/null | tr -d '\n' | head -c 2500)"
    ENGINE="$("$CLAUDE" -p --dangerously-skip-permissions \
      "Chỉ bóc từ HTML mẫu này của $D cổng chính: 1) engine/framework (WordPress/Madara/Laravel/Hako/HTML thuần/khác) 2) có script fingerprint/JS-challenge (FingerprintJS, /lander, Cloudflare, window.location) không? 3) 3 URL cấu trúc story/chapter bạn đoán. Trả về 4 dòng markdown, ngắn.\n\nHTML đầu:\n$HOME_BODY" 2>&1)"
    {
      echo ""
      echo "## 🔬 DEEP NGUỒN — $D · slot $SLOT ($TS)"
      echo "\`\`\`"
      printf '%s\n' "$ENGINE"
      echo "\`\`\`"
      echo "- Còn probe sâu selector/chương vào phiên sáng. Tình trạng: chưa tích hợp."
    } >> "$FPR" 2>> "$FPR"
    log "DEEP nguồn: fingerprint $D — xem research-loop-nguon-agent-$DAY.md"
  fi
fi

echo "- (deep research xong · chu kỳ kế ~90 phút · launchd com.metruyen.research)" >> "$ACTION"
