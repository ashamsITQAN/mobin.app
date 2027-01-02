// «PDF نصي عالي الجودة» (the web app's printDoc): the doc as a page of real text in Amiri, the ayah as vector drawing
// (the outlines of the mushaf's page), footnote numbers that jump to their notes and back. The phone's print window
// makes the PDF of it, as the browser's does on the web.
part of 'share_card.dart';

/// The fonts the document is set in, each as the bytes of its file (embedded in the document, so the page is the same
/// on every phone).
class PrintFonts {
  const PrintFonts(this.files);

  /// family, weight, bytes
  final List<(String, int, Uint8List)> files;

  static const none = PrintFonts([]);

  /// The app's own fonts; the Quran's font only when the Quran's words are set apart in the text.
  static Future<PrintFonts> load(AssetBundle bundle, {bool quran = true}) async {
    Future<Uint8List> f(String n) async => (await bundle.load('assets/fonts/$n.ttf')).buffer.asUint8List();
    return PrintFonts([
      ('Amiri', 400, await f('Amiri-Regular')),
      if (quran) ('Amiri Quran', 400, await f('AmiriQuran-Regular')),
      ('IBM Plex Sans Arabic', 400, await f('IBMPlexSansArabic-Regular')),
      ('IBM Plex Sans Arabic', 500, await f('IBMPlexSansArabic-Medium')),
      ('IBM Plex Sans Arabic', 600, await f('IBMPlexSansArabic-SemiBold')),
    ]);
  }
}

// the web app's #printdoc rules, as they are
const _printCss = '''
@page{size:A4;margin:0}
html,body{margin:0;padding:0;background:#fff}
#printdoc{direction:rtl;color:#1b2421;background:#fff;font-family:"Amiri","Traditional Arabic",serif;font-size:13.5pt;line-height:1.95;-webkit-print-color-adjust:exact;print-color-adjust:exact}
#printdoc table{width:100%;border-collapse:collapse}#printdoc td{padding:0 16mm}
#printdoc .gap td{height:15mm}
#printdoc h1{font:600 17pt "IBM Plex Sans Arabic","Amiri",sans-serif;margin:0 0 2pt}
#printdoc .src{font:500 11.5pt "IBM Plex Sans Arabic","Amiri",sans-serif;color:#0f6e56;margin:0 0 10pt}
#printdoc .q{break-inside:avoid;border:1pt solid #d9ddd6;border-inline-start:3pt solid #a67c2e;border-radius:8pt;background:#faf9f3;padding:9pt 12pt 3pt;margin:0 0 9pt;text-align:center}
#printdoc .q svg{display:block;margin:0 auto 6pt;height:auto}
#printdoc .mushaf{text-align:center}#printdoc .mushaf svg{display:block;margin:0 auto 1.5pt;height:auto}#printdoc .mushaf .hdr{margin:0 0 8pt}#printdoc .mushaf .hdr svg{margin:0 auto}#printdoc .mushaf .cap{color:#6b7773;font-size:10pt;margin:0 0 8pt}
#printdoc .q.oneline{display:flex;flex-direction:row;justify-content:center;gap:1.6%}#printdoc .q.oneline svg{margin:0 0 6pt}
#printdoc p{margin:0 0 4pt;text-align:justify;orphans:2;widows:2}
#printdoc p.ltr{direction:ltr;text-align:left}
#printdoc .body{border-inline-start:1.5pt solid #a67c2e;padding-inline-start:10pt;margin:0 0 10pt}
#printdoc .aq{color:#0f6e56;font-family:"Amiri Quran","Amiri",serif}
#printdoc a{color:#0f6e56;text-decoration:none}
#printdoc sup{font:600 .58em "IBM Plex Sans Arabic","Amiri",sans-serif;line-height:0;vertical-align:super;padding-inline-start:1pt}
#printdoc .pm{color:#6b7773;font:.6em "IBM Plex Sans Arabic","Amiri",sans-serif;border:.75pt solid #c9cfc8;border-radius:3pt;padding:0 3pt;white-space:nowrap}
#printdoc p.fn{font-size:.82em;line-height:1.8;color:#4b5653}
#printdoc p.fn a{font:600 .85em "IBM Plex Sans Arabic","Amiri",sans-serif}
#printdoc .rabt{break-inside:avoid;background:#f5eeda;border-inline-start:3pt solid #a67c2e;border-radius:4pt;color:#4a3a12;padding:4pt 10pt;margin:0 0 12pt}
#printdoc .end{font:9.5pt "IBM Plex Sans Arabic","Amiri",sans-serif;color:#6b7773;border-top:.75pt solid #d9ddd6;margin-top:12pt;padding-top:6pt}
#printdoc .end.app{border-top:0;margin-top:2pt;padding-top:0;text-align:center;color:#0f6b55;font-weight:600}
''';

const _text = HtmlEscape(HtmlEscapeMode.element);

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// A printed piece as an SVG drawing: its outlines in their colours, [pct] per cent of the width it stands in.
String _svgOf(_Piece x, double pct, Paint Function(MNode word) wordInk, Paint? Function(MNode word, MNode path, int? letter) letterInk) {
  final v = x.view,
      out = StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" viewBox="${_n(v.left)} ${_n(v.top)} ${_n(v.width)} ${_n(v.height)}" width="${math.min(100, pct).toStringAsFixed(2)}%">');
  x.each(wordInk, letterInk, (n, p) {
    final d = n.svgPath;
    if (d == null || d.isEmpty) return;
    final a = p.color.a;
    out.write('<path fill="${_hex(p.color)}"');
    if (a < 1) out.write(' fill-opacity="${a.toStringAsFixed(3)}"');
    if (n['fill-rule'] != 'nonzero') out.write(' fill-rule="evenodd"');
    if (wearing?.numberFit(n) case (final s, final c)) {
      out.write(' transform="translate(${c.dx.toStringAsFixed(3)} ${c.dy.toStringAsFixed(3)}) scale(${s.toStringAsFixed(4)}) translate(${(-c.dx).toStringAsFixed(3)} ${(-c.dy).toStringAsFixed(3)})"');
    }
    out.write(' d="$d"/>');
  }, (art, m) {
    if (art.place(m) case (final k, final at)) out.write('<g transform="translate(${at.dx.toStringAsFixed(3)} ${at.dy.toStringAsFixed(3)}) scale(${k.toStringAsFixed(5)})">${art.markSvg}</g>');
  });
  out.write('</svg>');
  return out.toString();
}

String _n(double v) => v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

/// The document to print (printDoc), as one page of HTML: the table's repeating head and foot give each A4 page its
/// margins, so the page itself has none and no address or date line is added.
Future<String> printHtml(ShareDoc d, CardArt art, {required int Function(String key) pageOfAyah, PrintFonts fonts = PrintFonts.none}) async {
  final cell = StringBuffer();
  var seq = 0;
  final waiting = <String, List<String>>{};
  String ayat(String s) {
    if (!art.ayat) return _text.convert(s);
    final b = StringBuffer();
    for (final (i, x) in _splitKeep(s, _ayat).indexed) {
      if (x.isEmpty) continue;
      // (the pieces alternate: text, then a quotation of the Quran)
      b.write(i.isOdd ? '<span class="aq">${_text.convert(x)}</span>' : _text.convert(x));
    }
    return b.toString();
  }

  String inline(String text) {
    final b = StringBuffer();
    for (final piece in _splitKeep(text, RegExp('(\u0001[^\u0002]*\u0002|\u0003[^\u0004]*\u0004)'))) {
      if (piece.isEmpty) continue;
      if (piece.startsWith('\u0001')) {
        b.write(' <span class="pm">${_text.convert(piece.substring(1, piece.length - 1))}</span> ');
      } else if (piece.startsWith('\u0003')) {
        // a footnote number: small, raised, and a link to its note
        final n = piece.substring(1, piece.length - 1).replaceAll(RegExp(r'[()]'), ''), id = 'pr${seq += 1}';
        (waiting[n] ??= []).add(id);
        b.write('<sup><a id="$id" href="#${id}n">(${_text.convert(n)})</a></sup>');
      } else {
        b.write(ayat(piece));
      }
    }
    return b.toString();
  }

  void para(StringBuffer box, String line) {
    if (line.trim().isEmpty) return;
    final m = RegExp('^\u0003\\(?([^\u0004)]*)\\)?\u0004\\s*').firstMatch(line), ltr = !RegExp('[\u0600-\u06FF]').hasMatch(line);
    if (m != null) {
      // a note: its number leads back to the place in the text
      final w = waiting[m[1]!], id = w == null || w.isEmpty ? null : w.removeAt(0);
      box.write('<p class="fn${ltr ? ' ltr' : ''}"${id != null ? ' id="${id}n"' : ''}>');
      box.write('<a${id != null ? ' href="#$id"' : ''}>(${_text.convert(m[1]!)})</a> ${inline(line.substring(m[0]!.length))}</p>');
    } else {
      box.write('<p${ltr ? ' class="ltr"' : ''}>${inline(line)}</p>');
    }
  }

  if (d.range == null) {
    cell.write('<h1>${_text.convert(d.title)}</h1>');
    if (d.source.isNotEmpty) cell.write('<p class="src">${_text.convert(d.source)}</p>');
  }
  Paint plain(MNode w) => Paint()..color = _ink;
  if (d.range case final r?) {
    // the surah's header, the range, then the printed lines, each centred
    final got = await _rangeStrips(r, art.page, pageOfAyah);
    cell.write('<div class="mushaf">');
    for (final (kind, x) in got.strips) {
      final svg = _svgOf(x, x.w / (_inner - 80) * 100, plain, _tjInk(art));
      if (kind == 'hdr') {
        // the name inside the ornament's frame, or the theme's own header, one drawing 1000 wide
        final w0 = x.w / (_inner - 80) * 1000, h0 = w0 * x.h / x.w, theme = wearing;
        final all = Rect.fromLTWH(0, 0, 1000, theme == null ? h0 + 44 : 100000 / theme.headWide), z = theme == null ? 1.0 : math.min(1.0, all.height / 1.5 / h0), w = w0 * z, h = h0 * z;
        final name = svg.replaceFirst(RegExp(r' width="[^"]*"'), ' x="${_n((1000 - w) / 2)}" y="${_n((all.height - h) / 2)}" width="${_n(w)}" height="${_n(h)}"');
        cell.write('<div class="hdr"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 ${_n(all.height)}" width="100%">');
        if (theme != null) {
          cell.write('<g transform="scale(${(1000 / theme.headWide).toStringAsFixed(5)})">${theme.headSvg}</g>$name</svg></div>');
          continue;
        }
        cell.write('<path fill="#f7f1e1" d="${ornamentSvg(all, silhouette: true)}"/><path fill="#a67c2e" d="${ornamentSvg(all)}"/>$name</svg></div>');
      } else {
        cell.write(svg);
      }
    }
    cell.write('</div>');
  }
  final (:wordInk, :letterInk) = _inksOf(d, art);
  final sections = d.range != null ? const <ShareSection>[] : (d.sections ?? [ShareSection(key: d.ayah, page: d.page ?? 0, body: d.body)]);
  for (final sec in sections) {
    final page = sec.key.isEmpty || sec.page == 0 ? null : await art.page(sec.page), ink = page == null ? null : AyahInk.of(page, sec.key);
    if (ink != null) {
      cell.write('<div class="${ink.oneLine ? 'q oneline' : 'q'}">');
      for (final s in ink.strips) {
        cell.write(_svgOf(_Piece(s.view, [...s.fragments, if (s.mark != null) s.mark!], 1), s.share * 100, wordInk, letterInk));
      }
      cell.write('</div>');
    }
    final body = StringBuffer();
    for (final line in sec.body.split('\n')) {
      para(body, line);
    }
    cell.write('<div class="body">$body</div>');
    if (sec.rabt.isNotEmpty) {
      final rb = StringBuffer();
      for (final line in sec.rabt.split('\n')) {
        para(rb, line);
      }
      cell.write('<div class="rabt">$rb</div>');
    }
  }
  if (d.foot.isNotEmpty) cell.write('<p class="end">${_text.convert(d.foot)}</p>');
  cell.write('<p class="end app">تطبيق مبين · mobin.app</p>');

  final faces = StringBuffer();
  for (final (family, weight, bytes) in fonts.files) {
    faces.write('@font-face{font-family:"$family";font-weight:$weight;src:url(data:font/ttf;base64,${base64Encode(bytes)}) format("truetype")}\n');
  }
  const gap = '<tr class="gap"><td></td></tr>';
  return '<!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>${_text.convert(d.name)}</title>'
      '<style>\n$faces$_printCss</style></head><body><div id="printdoc"><table><thead>$gap</thead><tfoot>$gap</tfoot>'
      '<tbody><tr><td>$cell</td></tr></tbody></table></div></body></html>';
}

/// The colours the ayah is printed in (the web app's inkAyah with shareMark): what a single ayah marks (none for
/// several ayat), the word or the recurring phrases, and the tajweed colours.
({Paint Function(MNode w) wordInk, Paint? Function(MNode w, MNode path, int? at) letterInk}) _inksOf(ShareDoc d, CardArt art) {
  final mark = d.sections == null ? d.mark : '', marks = d.sections == null ? art.marks : PageMarks.none;
  Paint wordInk(MNode w) {
    final k = w['data-word-key'];
    final kind = marks.words.contains(k) ? _kindInk[marks.kind] : null;
    if (mark == 'sel' && k != null && k == d.word) return Paint()..color = kind ?? _selInk;
    if (mark == 'mt' && marks.kind == 'mut' && kind != null) return Paint()..color = kind;
    return Paint()..color = _ink;
  }

  Paint? letterInk(MNode w, MNode path, int? at) {
    final k = w['data-word-key'];
    if (mark == 'sel' && k != null && k == d.word) return null;
    final cat = at == null ? null : (marks.letters[k] ?? art.tj[k])?[at];
    final c = cat == null ? null : tjColor(cat, dark: false);
    return c == null ? null : (Paint()..color = c);
  }

  return (wordInk: wordInk, letterInk: letterInk);
}
