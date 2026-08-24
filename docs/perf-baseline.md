# Perf Baseline — API round-trip

Nguồn: `dart run tool/bench_api.dart --repeats 5` (steady-state keep-alive, TTFB median qua 5 vòng, sau 1 warmup).

| endpoint | TTFB median ms | bytes |
|---|---|---|
| `book/latest` | 130 | 51772 |
| `category` | 114 | 1648 |
| `book/id/{id}` | 90 | 3019 |
| `chapter` | 115 | 6417 |
| `chapter/select-list` | 130 | 65963 |
