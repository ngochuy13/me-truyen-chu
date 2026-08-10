# Danh bạ nguồn từ vBook — khảo sát `2026-08-10`

Kho extension của app đọc truyện **vBook**
([Darkrai9x/vbook-extensions](https://github.com/Darkrai9x/vbook-extensions)) là
danh sách nguồn truyện tiếng Việt lớn nhất còn được cập nhật. File này rút
**metadata** của toàn bộ 74 plugin trong đó, kèm kết quả **tự đo tình trạng tên
miền** — dùng làm danh sách ứng viên khi cần thêm nguồn cho app.

> Đây là **khảo sát**, không phải phụ thuộc. App không dùng code của vBook; chỉ
> mượn danh sách tên miền và cách họ gom nhiều tên miền cho một nguồn.

## Cách lấy số liệu

- Metadata: đọc `plugin.json` của cả 74 thư mục plugin (nhánh `master`).
- Tình trạng: mỗi tên miền chạy `dig A` rồi `GET /` (theo redirect, user-agent
  trình duyệt, timeout 10s), `2026-08-10`.

**Đọc kết quả cho đúng** — đây là phép đo thô, không phải kết luận cuối:

| Ký hiệu | Nghĩa | Cảnh báo |
|---|---|---|
| ✅ sống | `HTTP 200` | Chỉ nói trang chủ trả lời. **Không** chứng minh còn truyện, còn API, hay khuôn HTML chưa đổi. |
| ⚠️ 403 | Bị chặn bot | Site nhiều khả năng vẫn sống — Cloudflare chặn `curl`. Phải thử lại bằng trình duyệt thật. |
| ⚠️ 404 / 301 | Trang chủ không có nội dung / chuyển hướng lạ | Site có thể vẫn chạy ở đường dẫn con. Cần kiểm tay. |
| ❌ không nối được | TCP/TLS hỏng (`000`) | DNS còn phân giải nhưng máy chủ không trả lời. |
| ❌ NXDOMAIN | Tên miền không phân giải | Chết hẳn. |

## Cách vBook mô tả một nguồn

Mỗi plugin là một thư mục `{plugin.json, plugin.zip, icon.png}`. Phần `metadata`
khai `name`, `version`, `source` (tên miền chính), `regexp` (**gom mọi tên miền
của cùng site vào một biểu thức**), `locale`, `type`, còn `script` trỏ tới 7 file
JS cố định: `home`, `genre`, `detail`, `search`, `page`, `toc`, `chap`.

Đối chiếu với app:

| vBook | App này |
|---|---|
| 7 script JS cố định | `NovelBackend` — hợp đồng có kiểu, xem [them-nguon-truyen.md](them-nguon-truyen.md) |
| `metadata.regexp` gom nhiều tên miền | `baseUrls` — danh sách host + tự nhảy khi host chết |
| `metadata.type` (`novel`/`comic`/…) | App chỉ làm truyện chữ |
| Không kiểm thử | `test/api_smoke_test.dart` chạy cho mọi nguồn trong danh bạ |

Điểm đáng học duy nhất là `regexp`: họ coi **một nguồn = nhiều tên miền** ngay
từ đầu. App đã theo hướng này bằng `baseUrls`.

---

## Truyện chữ tiếng Việt — 28 nguồn

**11 sống**, 17 hỏng.

| Tên miền | Nhãn | Tình trạng | Tên miền phụ khai trong `regexp` |
|---|---|---|---|
| `bachngocsach.cc` | Bạch Ngọc Sách | ✅ | `bachngoc.net` ✅ · `bachngocsach.com` ✅ · `bnsach.com` ✅ · `truyenbns.com` ✅ |
| `blhvip.vn` | Bàn Long | ✅ | — |
| `docln.sbs` | Hako Novel | ✅ | `docln.net` ❌ · `hako.vn` ❌ |
| `isach.info` | iSach | ✅ | — |
| `www.medoctruyenchu.net` | Mê Đọc Truyện Chữ | ✅ | — |
| `metruyencv.com` | MTC | ✅ | — |
| `thichdoctruyen.xyz` | Thích Đọc Truyện | ✅ | — |
| `truyenfull.live` | Truyện Full | ✅ | — |
| `truyennet.org` | TruyenNet | ✅ | — |
| `truyenyy.xyz` | Truyện YY | ✅ | — |
| `wikicv.org` | Wiki Dịch | ✅ | — |
| `santruyen.com` | Sàn Truyện | ⚠️ 301 | — |
| `gacsach.org` | Gác Sách | ⚠️ 404 | — |
| `nuhiep.com` | Nữ Hiệp | ⚠️ 404 | — |
| `api.truyenreview.com` | [APP] Wikidich | ⚠️ 404 | `truyenreview.com` ❌ |
| `wattpad.com` | Wattpad | ⚠️ 301 | — |
| `truyenhdc.com` | TruyệnHD | ❌ | `truyenhd.com` ✅ · `truyenvkl.com` ✅ · 5 tên miền khác ❌ |
| `chivi.app` | Chivi | ❌ | — |
| `luvevaland.co` | Luvevaland | ❌ | `lustaveland.com` ❌ |
| `sangtacviet.vip` | Sáng Tác Việt | ❌ | — |
| `sstruyen.vn` | SS Truyện | ❌ | — |
| `tangthuvien.net` | Tàng Thư Viện | ❌ | — |
| `truyenhay.com` | TruyenHayVN | ❌ | — |
| `truyenazz.vn` | TruyệnTR | ❌ | — |
| `truyencom.com` | D Truyện | ❌ | — |
| `metruyenchu.vn` | Truyện Chữ | ❌ NXDOMAIN | — |
| `vtruyen.com` | vTruyện | ❌ NXDOMAIN | — |
| `readlightnovel.app` | LightNovel Reader | ❌ NXDOMAIN | — |

Hai plugin không khai `type` nhưng là truyện chữ: `truyencv` → `metruyencv.com`
✅, `koanchay` → `koanchay.net` ❌ NXDOMAIN.

> `metruyenchu.vn` chết khớp với đo độc lập của app — xem ghi chú trong
> [`metruyenchu_backend.dart`](../metruyen_moi/lib/services/sources/metruyenchu/metruyenchu_backend.dart).
> Lưu ý plugin tên `metruyenchu` của vBook lại trỏ `metruyencv.com`: **tên plugin
> không suy ra được backend**, phải mở ra xem.

## Truyện chữ tiếng Trung (nguồn thô) — 13 nguồn

**7 sống.** Dùng khi cần bản gốc để tự dịch/convert.

| Tên miền | Tình trạng |
|---|---|
| `www.gongzicp.com` · `ixunshu.net` · `www.mibiquge.com` · `www.qiushubang.me` · `shubl.com` · `www.zhaoshuyuan.com` | ✅ |
| `m.shubao45.com` (phụ `shubao45.com` ✅) | ✅ |
| `www.biqubu.com` · `www.dizishu.com` | ⚠️ 403 (chặn bot) |
| `www.bqxs520.com` | ❌ |
| `www.chuandaipc.com` · `m.fansg.com` · `www.keepshu.com` | ❌ NXDOMAIN |

## Ngoài phạm vi app

Giữ lại cho đủ bức tranh — app chỉ làm truyện chữ.

- **Truyện tranh** (21): sống `beeng.org`, `mangadex.org`, `readmanga.org`,
  `truyenqqko.com`, `mato.suicaodex.com`, `e-hentai.org`, `hentai2read.com`.
  Chết cả loạt tên tuổi lớn: `blogtruyen.vn`, `nettruyenvv.com`, `nettrom.com`
  (Cứu Truyện), `hentaihvn.tv`, `qmanga8.com`, `truyentranhaudio.org`.
- **TTS** (4): `bing.com`, `gemini.google.com`, `translate.google.com`,
  `tiktok.com` — đều ✅.
- **Dịch máy** (2): `fanyi.baidu.com` ✅, `edge.microsoft.com` ⚠️ 400.
- **Video** (4): `hhkungfu.ee` ✅, `hhtq.hair` ✅, `yanhh3d.ee` ✅,
  `motchille.tv` ❌.

---

## Cụm nhiều tên miền — dữ liệu cho `baseUrls`

Hai cụm đáng chú ý, đúng ca mà [`SourceHttp`](../metruyen_moi/lib/services/source/source_http.dart)
sinh ra để xử lý:

**Bạch Ngọc Sách — 5 tên miền, cùng một IP `210.86.239.17`:**
`bachngocsach.cc`, `bachngoc.net`, `bachngocsach.com`, `bnsach.com`,
`truyenbns.com`. Cùng IP là bằng chứng mạnh (chưa đủ để kết luận) rằng chúng
cùng máy chủ → xếp thẳng vào `baseUrls` được.

**TruyệnHD — tên miền chính chết, hai tên miền phụ còn sống:**
`truyenhdc.com` ❌ nhưng `truyenhd.com` ✅ (`13.248.169.48`) và `truyenvkl.com` ✅
(`104.21.89.44`). Khác IP nên **phải đối chiếu nội dung trước** khi coi là dự
phòng của nhau.

> ⚠️ Cùng IP / cùng thương hiệu **không** đủ để xếp chung `baseUrls`. Quy tắc và
> lý do (id chương lệch → hỏng tiến độ đọc và EPUB đã tải) ở
> [them-nguon-truyen.md § Tên miền dự phòng](them-nguon-truyen.md#tên-miền-dự-phòng).

## Ứng viên — kết quả khảo sát `2026-08-10`

Đã mở từng cái ra xem, không chỉ ping trang chủ:

| Nguồn | Kết quả | Chi tiết |
|---|---|---|
| `truyenfull.live` | ✅ **đã thêm vào app** | Cùng mã nguồn với `truyenhoan.com` → dùng chung engine, chỉ khai thêm bảng đường dẫn. Xem [nguon-truyenfull.md](nguon-truyenfull.md). |
| `bachngocsach.cc` | ❌ **đóng cửa** | Trang chủ 301 sang `/reader/`, nội dung là thông báo: *"BNS Reader ngừng hoạt động… sẽ đóng cửa trang READER"*. 4 tên miền dự phòng thành vô nghĩa. |
| `truyenyy.xyz` | ❌ **không phải site truyện** | Trang 1KB chỉ có FingerprintJS rồi `window.location.replace` — cổng quảng cáo/đỗ tên miền. |
| `docln.sbs` (Hako) | ⏳ **cần engine riêng** | Trang truyện chạy được (`/truyen/{id}-{slug}`, 119KB) nhưng **không có microdata**, và `/danh-sach/truyen-moi` chỉ trả 1 link truyện → danh sách dựng bằng JS. Phải dò lại toàn bộ selector. |
| `wikicv.org` | ⏳ **cần engine riêng** | Trang chủ sống, nhưng `/tim-kiem` trả 0 link truyện — cũng dựng bằng JS, và URL lọc là `?status={ObjectId}`. |

> Bài học: `✅` ở bảng tình trạng phía trên **chỉ nói trang chủ trả `200`**. Hai
> trong năm ứng viên "sống" hoá ra là trang thông báo đóng cửa và một cổng
> quảng cáo — phải mở nội dung ra xem mới biết.

App hiện có **5 nguồn**: `metruyenchu`, `metruyencv`, `truyendichfull`,
`truyenhoan`, `truyenfull`.

## Hạn chế

1. **`✅` chỉ nói trang chủ trả lời `200`.** Chưa nguồn nào được kiểm là còn
   truyện, có API, hay khuôn HTML khớp parser.
2. **`⚠️ 403` gần như chắc chắn là dương tính giả** — Cloudflare chặn `curl`,
   site vẫn chạy trên trình duyệt.
3. **Số liệu hỏng nhanh.** Tỷ lệ chết đo được là 23/41 nguồn truyện chữ; đo lại
   trước khi dựa vào file này.
4. Chỉ đọc `plugin.json`, **không** đọc `plugin.zip`. Muốn biết endpoint/selector
   thật của một nguồn thì phải giải nén `toc.js` / `chap.js` của plugin đó.
