#!/usr/bin/env python3
"""
Trộn kho "Đang đọc" từ desktop + iPhone thành một kho chung.

Đầu vào (argv):
  1. desktop_prefs  : đường dẫn plist SharedPreferences của app trên desktop
                      (chứa `flutter.local_readings` — kho chung mọi nguồn).
  2. phone_prefs    : đường dẫn plist trên iPhone; chuỗi rỗng nếu app chưa
                      từng mở (không có file).
  3. mode           : "readings" chỉ sync mục "Đang đọc"; "full" còn đẩy toàn
                      bộ key `flutter.*` còn lại từ desktop sang iPhone.
  4. out_path       : nơi ghi plist đã trộn (binary).

Luật trộn khớp với `LocalReadingsStore.merge` trong app: với mỗi cặp
`(source, bookId)` giữ bản có `updatedAt` MỚI NHẤT. Ngoài kho chung, còn gấp
được các kho cũ tách theo nguồn (`flutter.local_readings_<src>`, thiếu field
`source`) — nguồn được suy từ tên key, khớp đúng phần migrate của app.
"""
import json
import os
import plistlib
import re
import sys


def _parse(raw):
    """Giải chuỗi JSON kho thành list, rỗng nếu hỏng."""
    if not raw:
        return []
    try:
        value = json.loads(raw)
        return value if isinstance(value, list) else []
    except Exception:
        return []


def _keyts(t):
    """Đổi `updatedAt` thành tuple số cố định độ rộng để so sánh đúng thứ tự."""
    s = str(t).strip()
    s = re.sub(r"Z$", "", s)
    s = re.sub(r"[+-]\d{2}:?\d{2}$", "", s)
    m = re.match(
        r"^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,9}))?$",
        s,
    )
    if not m:
        return (0, 0, 0, 0, 0, 0, 0)
    g = m.groups()
    frac = (g[6] or "0").ljust(6, "0")[:6]
    return (int(g[0]), int(g[1]), int(g[2]), int(g[3]), int(g[4]), int(g[5]), int(frac))


def _fold(store, source_hint, item):
    """Bỏ vào map best; nếu item có source rỗng thì gán theo source_hint."""
    item = dict(item)
    if not item.get("source"):
        item["source"] = source_hint
    source = str(item.get("source") or "")
    book_id = str(item.get("bookId") or "")
    if not book_id:
        return
    key = (source, book_id)
    cur = store.get(key)
    if cur is None or _keyts(item.get("updatedAt")) >= _keyts(cur.get("updatedAt")):
        store[key] = item


def _load_prefs(path):
    if not path or not os.path.exists(path):
        return {}
    try:
        with open(path, "rb") as fh:
            return plistlib.load(fh)
    except Exception:
        return {}


def main():
    desktop_path, phone_path, mode, out_path = sys.argv[1:5]
    phone = _load_prefs(phone_path)
    desktop = _load_prefs(desktop_path)

    best = {}
    for it in _parse(phone.get("flutter.local_readings")):
        _fold(best, "", it)
    for it in _parse(desktop.get("flutter.local_readings")):
        _fold(best, "", it)
    for key, raw in list(phone.items()) + list(desktop.items()):
        if key.startswith("flutter.local_readings_"):
            source = key[len("flutter.local_readings_"):]
            for it in _parse(raw):
                _fold(best, source, it)

    merged = sorted(best.values(), key=lambda it: _keyts(it.get("updatedAt")), reverse=True)
    merged_json = json.dumps(merged, ensure_ascii=False, separators=(",", ":"))

    data = dict(phone)
    data["flutter.local_readings"] = merged_json
    if mode == "full":
        for key, value in desktop.items():
            if key.startswith("flutter.") and key != "flutter.local_readings":
                data[key] = value

    with open(out_path, "wb") as fh:
        plistlib.dump(data, fh, fmt=plistlib.FMT_BINARY)
    print(f"merged {len(merged)} readings")


if __name__ == "__main__":
    main()
