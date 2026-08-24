#!/bin/bash
# Probe health + framework cho danh sách "label<TAB>url". Giới hạn 6 luồng.
UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36"

probe() {
  local label="$1" url="$2"
  local out code final size t host title fw body
  out=$(curl -sS -m 25 -A "$UA" -L --max-redirs 5 -o "/tmp/pb_${label}_$$.html" \
    -w "%{http_code}\t%{url_effective}\t%{size_download}\t%{time_total}" "$url" 2>/dev/null)
  code=$(echo "$out" | cut -f1); final=$(echo "$out" | cut -f2)
  size=$(echo "$out" | cut -f3); t=$(echo "$out" | cut -f4)
  host=$(echo "$final" | sed -E 's#https?://##; s#/.*##')
  body=$(head -c 250000 "/tmp/pb_${label}_$$.html" 2>/dev/null)
  title=$(echo "$body" | grep -oiE "<title[^>]*>[^<]*</title>" | head -1 | sed -E 's/<[^>]+>//g' | tr -d '\n ' | cut -c1-50)
  fw=""
  echo "$body" | grep -q "wp-content\|wp-includes\|wp-json" && fw="$fw WP"
  echo "$body" | grep -qi "madara" && fw="$fw Madara"
  echo "$body" | grep -qi "vdtnovel" && fw="$fw vdtnovel"
  echo "$body" | grep -q 'name="csrf-token"\|laravel' && fw="$fw Laravel"
  echo "$body" | grep -q "__NEXT_DATA__" && fw="$fw NextJS"
  echo "$body" | grep -q "__NUXT__" && fw="$fw Nuxt"
  echo "$body" | grep -qi "truyen-full\|row-list-truyen\|list-chapter" && fw="$fw TFClone"
  echo "$body" | grep -qi "sottheme" && fw="$fw Sottheme"
  [ -z "$fw" ] && fw="(none)"
  local lp=""
  local p c
  for p in /tat-ca /tat-ca-truyen /truyen /truyen-nang-dang /the-loai/ngon-tinh /moinhat /list /books; do
    c=$(curl -s -m 8 -A "$UA" -o /dev/null -w "%{http_code}" "$url$p" 2>/dev/null)
    [ "$c" = "200" ] && lp="$lp $p"
  done
  printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
    "$label" "$url" "$code" "$host" "$size" "$t" "$title" "$fw" "$lp"
  rm -f "/tmp/pb_${label}_$$.html"
}

main() {
  local file="$1"
  local pids=()
  local label url
  while IFS=$'\t' read -r label url; do
    [ -z "$label" ] && continue
    probe "$label" "$url" &
    pids+=($!)
    if [ ${#pids[@]} -ge 6 ]; then
      wait "${pids[0]}"
      pids=("${pids[@]:1}")
    fi
  done < "$file"
  wait
}

main "$1"
