#!/bin/bash
# Night research loop — worker 1 CHU KỲ, chạy bởi macOS launchd (StartInterval ~45 phút).
# Định hướng đêm: (1) UI/UX/performance regression (flutter analyze), (2) probe nguồn
# truyện & GHI NGUỒN "blocked" thay vì cày lặp nguồn chết. KHÔNG sửa code — chỉ research + log.
set -u

export PATH="/Users/macbook/WorkPlace/Flutter/flutter/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
export LANG=en_US.UTF-8

ROOT="/Users/macbook/WorkPlace/Hackathon/me-truyen-chu"
APP="$ROOT/metruyen_moi"
DOCS="$ROOT/docs"
FLUTTER="/Users/macbook/WorkPlace/Flutter/flutter/bin/flutter"

DAY="$(date '+%Y-%m-%d')"
TS="$(date '+%Y-%m-%d %H:%M %Z')"
LOG="$DOCS/research-loop-log-$DAY.md"
NGUON_LOG="$DOCS/research-loop-nguon-$DAY.md"
STATE="$DOCS/nightloop-state-$DAY.txt"

sources=(
  truyennet.org medoctruyenchu.net truyensach.com docln.sbs wikicv.org
  saytruyen.vn metruyenhot.me truyentv.online truyenfull.today truyencom.com
  truyendichmienphi.com truyenhay.co kiemhiep.net tienhieptruyen.com
  truyenwikidich.net royalroad.com sangtacviet.com truyenaz.net novgo.net
)
UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126 Safari/537.36"

mkdir -p "$DOCS"
touch "$STATE" 2>/dev/null || true
echo "" >> "$LOG"
echo "## 🕐 Chu kỳ — $TS (PID $$)" >> "$LOG"

# ---------- (1) UI/UX / performance regression ----------
(
  echo "## 🖥️ UI/UX · flutter analyze — $TS"
  cd "$APP" || { echo "- LỖI: không vào được $APP" >> "$LOG"; exit 0; }
  out="$("$FLUTTER" analyze 2>&1)"; code=$?
  errs="$(printf '%s\n' "$out" | grep -c ' • error • ')";
  warns="$(printf '%s\n' "$out" | grep -c ' • warning • ')";
  echo "- flutter analyze → exit=$code · issues errors=$errs · warnings=$warns"
  printf '%s\n' "$out" | grep -Ei 'issues found|No issues' | head -1 | sed 's/^/- /'
  echo "- Review hạng mục chi tiết: docs/research-loop-uiux-$DAY.md"
) >> "$LOG" 2>> "$LOG"

# ---------- (2) Probe nguồn + ghi nguồn blocked ----------
probe() {
  local d="$1" line st f=0 code
  line="$(grep "^${d}[[:space:]]" "$STATE" | head -1)"
  if [ -n "$line" ]; then
    st="$(printf '%s' "$line" | cut -f3)"
    f="$(printf '%s' "$line" | cut -f2)"
  else
    st="new"; f=0
  fi
  [ "$st" = "blocked" ] && return 0
  code="$(curl -s -o /dev/null -m 12 -w '%{http_code}' -A "$UA" "https://$d/" 2>/dev/null)"
  if [ "$code" = "200" ]; then
    printf -- "- ✅ \`%s\` → HTTP 200\n" "$d" >> "$LOG"
    f=0; st="alive"
  else
    f=$((f+1))
    if [ "$f" -ge 2 ]; then
      printf -- "- ⛔ \`%s\` → HTTP %s (2 lần liên tiếp) → **blocked**\n" "$d" "$code" >> "$LOG"
      printf -- "- ⛔ \`%s\` → **blocked** (HTTP %s) — dừng probe đêm nay\n" "$d" "$code" >> "$NGUON_LOG"
      st="blocked"
    else
      printf -- "- ⚠️ \`%s\` → HTTP %s (thử %s/2)\n" "$d" "$code" "$f" >> "$LOG"
      st="trying"
    fi
  fi
  local tmp="$STATE.tmp"
  grep -v "^${d}[[:space:]]" "$STATE" > "$tmp" 2>/dev/null || true
  printf '%s\t%s\t%s\n' "$d" "${f:-0}" "$st" >> "$tmp"
  mv "$tmp" "$STATE"
}
for d in "${sources[@]}"; do probe "$d"; done

# ---------- (3) Probe nguồn MỚI chưa khảo sát (backup khi session đóng) ----------
# Ứng viên chưa fingerprint trong danh bạ app hiện tại (docs/nguon-truyenfull.md,
# nguon-vbook.md, research-loop-nguon-*). CHỈ probe HTTP 200, không cào sâu.
# Chặn nhanh cổng ad/park: JS-challenge dò '/lander' hoặc redirect khác host.
new_sources=(
  doctruyenfree.com khotruyenchu.com webnovelonline.com lightnovelheaven.com
  novelsparadise.net truyenchuan.vn truyenchuhay.net doctruyenchunam.vn
  truyenmoi.live truyensieuhay2.net ngontinh.vn docviettruyen.com
  truyenchuonline.vn viettruyen.me truyendich.vn novelbin.net bestlightnovel.com
  webnovel.live lightnovelworld.cc novelhall.cc
)
for d in "${new_sources[@]}"; do
  [ "$(grep "^${d}[[:space:]]" "$STATE" | head -1 | cut -f3)" = "blocked" ] && continue
  code="$(curl -s -o /dev/null -m 12 -w '%{http_code}' -L -A "$UA" "https://$d/" 2>/dev/null)"
  lander="$(curl -s -m 10 -A "$UA" -L "https://$d/" 2>/dev/null | grep -o '/lander' | head -1)"
  if [ "$code" = "200" ] && [ -z "$lander" ]; then
    printf -- "- 🆕 \`%s\` → HTTP 200 (%s) — nguồn MỚI khả thi, cần fingerprint sâu\n" "$d" "${code:-?}" >> "$NGUON_LOG"
  elif [ "$code" = "200" ] && [ -n "$lander" ]; then
    printf -- "- 🚫 \`%s\` → HTTP 200 nhưng JS-challenge /lander — cổng ad, LOẠI\n" "$d" >> "$NGUON_LOG"
  else
    printf -- "- ⚠️ \`%s\` → HTTP %s — chưa ra/CF-challenge, giữ probe tick sau\n" "$d" "${code:-?}" >> "$NGUON_LOG"
  fi
  grep -v "^${d}[[:space:]]" "$STATE" > "$STATE.tmp" 2>/dev/null || true
  if [ "$code" = "200" ] && [ -z "$lander" ]; then st="alive"; else st="trying"; fi
  printf '%s\t0\t%s\n' "$d" "$st" >> "$STATE.tmp"
  mv "$STATE.tmp" "$STATE"
done

# ---------- (4) Scan UI/UX — xoay topic theo vòng, offer P1/P2/P3 ----------
# Liệt kê các vùng code chưa đào sâu; mỗi vòng chọn 1 topic theo (cycle #) để tránh lặp.
# Dùng grep tĩnh cho các pattern nghi ngờ, KHÔNG cần chạy app.
CYCLE="$(date +%s)"
CYCLE=$(( (CYCLE / 2700) % 8 ))   # 8 topic, mỗi topic ~1 vòng
UIUX="$DOCS/research-loop-uiux-$DAY.md"
[ -f "$UIUX" ] || { printf '# Research Loop — UI/UX & Performance\n' > "$UIUX"; printf '**Ngày:** %s · **Chế độ:** backup launchd (session đóng)\n\n' "$TS" >> "$UIUX"; }
{
  echo "## Vòng $CYCLE — UI/UX scan (${TS})"
  case "$CYCLE" in
    0) need="BackdropFilter blur";   grep -rln "BackdropFilter" "$APP/lib" 2>/dev/null | head -5;;
    1) need="setState liên tục / rebuild"; grep -rn "setState" "$APP/lib" 2>/dev/null | wc -l;;
    2) need="Image decode / cache size"; grep -rln "decodeWidth\|memCacheWidth\|cacheWidth" "$APP/lib" 2>/dev/null | head -5;;
    3) need="compute/Isolate CPU nặng"; grep -rln "Isolate.run\|compute(" "$APP/lib" 2>/dev/null | head -5;;
    4) need="TextStyle/layout reader"; grep -rln "paragraphStyle\|TextStyle" "$APP/lib/reader" 2>/dev/null | head -5;;
    5) need="FutureBuilder/builder rebuild"; grep -rln "FutureBuilder\|AnimatedBuilder\|ValueListenableBuilder" "$APP/lib" 2>/dev/null | head -5;;
    6) need="Cache LRU/TTL"; grep -rln "LruCache\|_ttl\|Duration(seconds\|expiry" "$APP/lib" 2>/dev/null | head -5;;
    7) need="slider/interaction state"; grep -rln "Slider\|onChanged" "$APP/lib/reader" 2>/dev/null | head -5;;
  esac
  echo "- Topic vòng này: **$need**"
  echo "- Đọc + đề xuất cụ thể (file:line, tác động, P1/P2/P3) trong phiên Claude sáng — đây là pointer scan."
} >> "$UIUX" 2>> "$UIUX"

echo "- (chu kỳ kế tiếp sau ~45 phút · launchd com.metruyen.nightloop)" >> "$LOG"
