import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'epub_manifest.dart';

/// Dựng bytes của một file EPUB 3 (thực chất là zip) từ sổ theo dõi + nội dung
/// các chương đã tải. Thuần hàm, không đụng đĩa hay mạng.
class EpubBuilder {
  const EpubBuilder._();

  static const _mimetype = 'application/epub+zip';
  static const manifestPath = 'OEBPS/metruyen.json';
  static const _textDir = 'OEBPS/text';

  /// Tên file (trong zip) của một chương, đệm 0 để sắp đúng thứ tự.
  static String zipPathForChapter(int index) =>
      '$_textDir/chap-${index.toString().padLeft(6, '0')}.xhtml';

  static String _opfHref(int index) =>
      'text/chap-${index.toString().padLeft(6, '0')}.xhtml';

  /// XHTML hoàn chỉnh cho một chương.
  static String chapterXhtml({
    required String title,
    required List<String> paragraphs,
  }) {
    final body = StringBuffer('<h1 class="ct">${_esc(title)}</h1>\n');
    for (final p in paragraphs) {
      final t = p.trim();
      if (t.isNotEmpty) body.writeln('<p>${_esc(t)}</p>');
    }
    return '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!DOCTYPE html>\n'
        '<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="vi" lang="vi">\n'
        '<head><meta charset="utf-8"/><title>${_esc(title)}</title>'
        '<link rel="stylesheet" type="text/css" href="../style.css"/></head>\n'
        '<body>$body</body>\n</html>';
  }

  /// Tách lại các đoạn văn từ xhtml chương (dùng khi đọc offline từ epub).
  /// Là phép nghịch của [chapterXhtml] nên định dạng nằm gọn một chỗ.
  static List<String> parseParagraphs(String xhtml) => [
    for (final m in RegExp(r'<p>(.*?)</p>', dotAll: true).allMatches(xhtml))
      _unesc(m.group(1)!),
  ];

  /// Gói toàn bộ thành bytes epub. [chapterXhtml] khoá theo `index`, chỉ chứa
  /// chương đã tải; thứ tự lấy theo `manifest.chapters`.
  static List<int> build({
    required EpubManifest manifest,
    required Map<int, String> chapters,
    Uint8List? coverBytes,
    String coverMime = 'image/jpeg',
    required DateTime modified,
  }) {
    final done = manifest.chapters
        .where((c) => c.downloaded && chapters.containsKey(c.index))
        .toList();
    final hasCover = coverBytes != null && coverBytes.isNotEmpty;
    final coverExt = coverMime.endsWith('png') ? 'png' : 'jpg';

    final archive = Archive()
      // `mimetype` phải là mục đầu tiên và KHÔNG nén.
      ..addFile(
        ArchiveFile.noCompress(
          'mimetype',
          _mimetype.length,
          ascii.encode(_mimetype),
        ),
      )
      ..addFile(ArchiveFile.string('META-INF/container.xml', _containerXml))
      ..addFile(ArchiveFile.string('OEBPS/style.css', _css))
      ..addFile(ArchiveFile.string(manifestPath, jsonEncode(manifest.toJson())))
      ..addFile(
        ArchiveFile.string(
          'OEBPS/content.opf',
          _opf(
            manifest,
            done,
            modified,
            hasCover: hasCover,
            coverExt: coverExt,
            coverMime: coverMime,
          ),
        ),
      )
      ..addFile(ArchiveFile.string('OEBPS/nav.xhtml', _nav(manifest, done)))
      ..addFile(ArchiveFile.string('OEBPS/toc.ncx', _ncx(manifest, done)));

    if (hasCover) {
      archive
        ..addFile(ArchiveFile.bytes('OEBPS/images/cover.$coverExt', coverBytes))
        ..addFile(
          ArchiveFile.string('OEBPS/cover.xhtml', _coverXhtml(coverExt)),
        );
    }
    for (final c in done) {
      archive.addFile(
        ArchiveFile.string(zipPathForChapter(c.index), chapters[c.index]!),
      );
    }
    return ZipEncoder().encode(archive);
  }

  // --------------------------------------------------------------- templates

  static String _opf(
    EpubManifest m,
    List<EpubChapterEntry> done,
    DateTime modified, {
    required bool hasCover,
    required String coverExt,
    required String coverMime,
  }) {
    final items = StringBuffer()
      ..writeln(
        '<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>',
      )
      ..writeln(
        '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>',
      )
      ..writeln('<item id="css" href="style.css" media-type="text/css"/>')
      ..writeln(
        '<item id="meta-json" href="metruyen.json" media-type="application/json"/>',
      );
    final spine = StringBuffer();
    if (hasCover) {
      items
        ..writeln(
          '<item id="cover-img" href="images/cover.$coverExt" media-type="$coverMime" properties="cover-image"/>',
        )
        ..writeln(
          '<item id="cover" href="cover.xhtml" media-type="application/xhtml+xml"/>',
        );
      spine.writeln('<itemref idref="cover"/>');
    }
    for (final c in done) {
      items.writeln(
        '<item id="c${c.index}" href="${_opfHref(c.index)}" media-type="application/xhtml+xml"/>',
      );
      spine.writeln('<itemref idref="c${c.index}"/>');
    }
    final coverMeta = hasCover
        ? '<meta name="cover" content="cover-img"/>'
        : '';
    return '<?xml version="1.0" encoding="utf-8"?>\n'
        '<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="bookid">\n'
        '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">\n'
        '<dc:identifier id="bookid">urn:metruyenchu:${_esc(m.source)}:${_esc(m.bookId)}</dc:identifier>\n'
        '<dc:title>${_esc(m.title)}</dc:title>\n'
        '<dc:creator>${_esc(m.author)}</dc:creator>\n'
        '<dc:language>vi</dc:language>\n'
        '<meta property="dcterms:modified">${_iso(modified)}</meta>\n$coverMeta\n'
        '</metadata>\n<manifest>\n$items</manifest>\n'
        '<spine toc="ncx">\n$spine</spine>\n</package>';
  }

  static String _nav(EpubManifest m, List<EpubChapterEntry> done) {
    final li = StringBuffer();
    for (final c in done) {
      li.writeln(
        '<li><a href="${_opfHref(c.index)}">${_esc(_label(c))}</a></li>',
      );
    }
    return '<?xml version="1.0" encoding="utf-8"?>\n'
        '<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="vi" lang="vi">\n'
        '<head><meta charset="utf-8"/><title>${_esc(m.title)}</title></head>\n'
        '<body><nav epub:type="toc" id="toc"><h1>Mục lục</h1>\n<ol>\n$li</ol></nav></body>\n</html>';
  }

  static String _ncx(EpubManifest m, List<EpubChapterEntry> done) {
    final points = StringBuffer();
    var order = 1;
    for (final c in done) {
      points.writeln(
        '<navPoint id="c${c.index}" playOrder="${order++}"><navLabel><text>${_esc(_label(c))}</text></navLabel>'
        '<content src="${_opfHref(c.index)}"/></navPoint>',
      );
    }
    return '<?xml version="1.0" encoding="utf-8"?>\n'
        '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">\n'
        '<head><meta name="dtb:uid" content="urn:metruyenchu:${_esc(m.source)}:${_esc(m.bookId)}"/></head>\n'
        '<docTitle><text>${_esc(m.title)}</text></docTitle>\n'
        '<navMap>\n$points</navMap>\n</ncx>';
  }

  static String _coverXhtml(String ext) =>
      '<?xml version="1.0" encoding="utf-8"?>\n<!DOCTYPE html>\n'
      '<html xmlns="http://www.w3.org/1999/xhtml"><head><meta charset="utf-8"/><title>Bìa</title></head>\n'
      '<body style="margin:0"><img src="images/cover.$ext" alt="cover" style="max-width:100%"/></body></html>';

  static String _label(EpubChapterEntry c) =>
      c.name.isEmpty ? 'Chương ${c.index}' : c.name;

  static const _containerXml =
      '<?xml version="1.0" encoding="utf-8"?>\n'
      '<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">\n'
      '<rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>\n'
      '</container>';

  static const _css =
      'body{font-family:serif;line-height:1.6;margin:1em;}'
      'h1.ct{font-size:1.3em;margin:0 0 1em;}p{margin:0 0 1em;text-indent:1.5em;}';

  static String _iso(DateTime d) {
    final u = d.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year}-${two(u.month)}-${two(u.day)}T${two(u.hour)}:${two(u.minute)}:${two(u.second)}Z';
  }

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _unesc(String s) => s
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&'); // giải mã `&amp;` cuối cùng để khỏi lặp
}
