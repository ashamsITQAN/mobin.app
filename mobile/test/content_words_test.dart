// Every word of the place window's writing stands where the web app's stands. test/fixtures/web-words holds, for a
// number of the window's states, each word of the web app's window with its left and right edges and the middle of its
// height, as Chrome set them at 390 x 844 (mobin.app, 18 Dec 2026, after the two tags over each service gave way to the source line: DOM ranges, word by word). The same is read here
// from what the app laid out, and the two are held together word for word.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/mushaf/reader_screen.dart';
import 'package:mobin/sheet/place_sheet.dart';

import 'support.dart';

typedef Word = ({String text, double left, double right, double middle, int boxes});

void main() {
  setUpAll(loadFonts);
  ReaderScreenState reader(WidgetTester tester) => tester.state<ReaderScreenState>(find.byType(ReaderScreen));
  final body = find.byKey(const ValueKey('sheet-body'));

  /// The words of the window's content as they stand on the screen (a word ends where its run of letters ends, as a
  /// browser's text node does: a quotation's bracket and the mark after it are two).
  List<Word> words(WidgetTester tester) {
    final out = <Word>[];
    for (final el in find.descendant(of: body, matching: find.byType(RichText)).evaluate()) {
      final p = el.renderObject! as RenderParagraph;
      var at = 0;
      p.text.visitChildren((span) {
        if (span is! TextSpan) {
          at++;
        } else if (span.text case final text?) {
          for (final m in RegExp('[^\\s\u00a0]+').allMatches(text)) {
            final boxes = p.getBoxesForSelection(TextSelection(baseOffset: at + m.start, extentOffset: at + m.end));
            if (boxes.isEmpty) continue;
            final r = MatrixUtils.transformRect(p.getTransformTo(null), boxes.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b)));
            out.add((text: m[0]!, left: r.left, right: r.right, middle: r.center.dy, boxes: boxes.length));
          }
          at += text.length;
        }
        return true;
      });
    }
    return out;
  }

  List<Word> web(String state) => [
    for (final w in (jsonDecode(File('test/fixtures/web-words/$state.json').readAsStringSync()) as List).cast<List<dynamic>>())
      (text: w[0] as String, left: (w[1] as num).toDouble(), right: (w[2] as num).toDouble(), middle: (w[3] as num).toDouble(), boxes: w[4] as int),
  ];

  /// The longest row of words the two lists share in order (the window's own labels are not in the web's list, and a
  /// word may be cut differently now and then: those are passed over).
  List<(Word, Word)> pairs(List<Word> a, List<Word> b) {
    final n = a.length, m = b.length, w = m + 1, len = Int32List((n + 1) * w);
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        len[i * w + j] = a[i].text == b[j].text ? len[(i + 1) * w + j + 1] + 1 : (len[(i + 1) * w + j] >= len[i * w + j + 1] ? len[(i + 1) * w + j] : len[i * w + j + 1]);
      }
    }
    final out = <(Word, Word)>[];
    for (var i = 0, j = 0; i < n && j < m;) {
      if (a[i].text == b[j].text) {
        out.add((a[i++], b[j++]));
      } else if (len[(i + 1) * w + j] >= len[i * w + j + 1]) {
        i++;
      } else {
        j++;
      }
    }
    return out;
  }

  // In the web app's lists of ayat a stop sign is not in the part of the face a browser is sent with the word's
  // letters, so the sign and the space before it are written apart from the word; where the word ends a line, the
  // sign goes to the next line by itself, the face throws it back to the head of the line above, and its space is
  // left at the head of the new line: every word of that line stands one space (4.97) further in than it should. The
  // app keeps a sign with its word; on these lines of the web's list (by their middles) its words are held to the
  // web's places without that space.
  const strayed = {
    'mut': [1120.82, 1220.41],
  };
  const space = 4.97;

  final number = RegExp(r'^\([٠-٩]+\)$');
  const ayah = Place(page: 3, surah: 2, ayah: '2:7');

  Future<void> check(WidgetTester tester, String state, Level level, List<String> keys, {String? word, double scrolled = 0}) async {
    final byWord = word != null;
    await pumpApp(tester, page: 3, more: byWord ? const {'iqra-touch': 'word'} : const {}, ayat: state == 'mut' ? wholeAyat() : null);
    if (byWord) {
      final g = await tester.startGesture(reader(tester).whereIs(word)!);
      await tester.pump(const Duration(milliseconds: 460));
      await g.up();
    } else {
      reader(tester).open(ayah, level);
    }
    await tester.pumpAndSettle();
    for (final k in keys) {
      await tester.ensureVisible(find.byKey(ValueKey(k)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(k)));
      await tester.pumpAndSettle();
    }
    final position = tester.state<ScrollableState>(find.descendant(of: body, matching: find.byType(Scrollable)).first).position;
    position.jumpTo(0);
    await tester.pumpAndSettle();

    final all = words(tester), there = web(state);
    for (final footnotes in [false, true]) {
      final mine = all.where((w) => number.hasMatch(w.text) == footnotes).toList(), theirs = there.where((w) => number.hasMatch(w.text) == footnotes).toList();
      final both = pairs(mine, theirs);
      expect(both.length, greaterThanOrEqualTo((theirs.length * .95).floor()), reason: '$state: words found in both');
      for (final (m, t) in both) {
        if (m.boxes != 1 || t.boxes != 1) continue; // (a word of mixed direction is boxed in pieces: its neighbours hold it)
        final aside = strayed[state]?.any((line) => (t.middle - line).abs() < .02) ?? false ? space : 0;
        expect(m.left, closeTo(t.left + aside, .3), reason: '$state: left edge of «${m.text}» at ${t.middle}');
        expect(m.right, closeTo(t.right + aside, .3), reason: '$state: right edge of «${m.text}» at ${t.middle}');
        // (a browser draws a line from the nearest whole point, and tells its place before that rounding: half a point
        // at most; and it tells a word's box by the face's own height, which in a line of 24.7 stands a third of a
        // point above the line's middle, where the box asked of the app is the line's)
        expect(m.middle, closeTo(t.middle, .85), reason: '$state: height of «${m.text}»');
      }
    }
    if (scrolled > 0) expect(position.maxScrollExtent, closeTo(scrolled, .01), reason: '$state: how far the content scrolls');
  }

  final states = <String, (Level, List<String>, double)>{
    'ayah': (Level.ayah, [], 0),
    'ibn': (Level.ayah, ['sub-tafsir-ibn-katheer'], 0),
    'saadi': (Level.ayah, ['sub-tafsir-alsaadi'], 0),
    'tabari': (Level.ayah, ['sub-tafsir-altabari'], 0),
    // (the whole text of al-Tabari on the ayah: 2168 words, 92 footnotes, page marks; the web app's content scrolls 8994)
    'tabari-more': (Level.ayah, ['sub-tafsir-altabari', 'more'], 8994),
    // (taken 28 Dec 2026: the two books of the ghareeb, one after the other)
    'gharib': (Level.ayah, ['tab-lugha'], 0),
    'nahj': (Level.ayah, ['tab-lugha', 'sub-irab-nahj'], 0),
    'mufassal': (Level.ayah, ['tab-tajweed', 'sub-mufassal-tajweed'], 0),
    'surah': (Level.surah, [], 0),
    'fadail': (Level.surah, ['sub-surah-intro-fadail'], 0),
    'makki': (Level.surah, ['sub-surah-intro-makki'], 0),
    'sciences': (Level.surah, ['tab-surah-sciences'], 0),
    'benefits': (Level.page, ['tab-page-benefits'], 0),
    'word': (Level.word, [], 0),
    // the words of the ayah row by row (taken 18 Dec 2026, later the same day): the word in the mushaf's face, its
    // text beside it on the same line of writing; and the readings, in rows and in a word's own window
    'rows-maani': (Level.ayah, ['tab-lugha', 'sub-word-meanings'], 699),
    'rows-irab': (Level.ayah, ['tab-lugha', 'sub-irab-word'], 1064),
    'rows-sarf': (Level.ayah, ['tab-lugha', 'sub-sarf-word'], 1136),
    'rows-qiraat': (Level.ayah, ['tab-qiraat-word'], 890),
    'word-qiraat': (Level.word, ['tab-qiraat-word'], 0),
    // the phrases of the ayah that recur elsewhere, with the ayat that hold them (33 of them: the content scrolls 3314)
    'mut': (Level.ayah, ['tab-mutashabihat'], 3314),
  };
  const touched = {'word': '2:8:3', 'word-qiraat': '2:7:4'};
  for (final e in states.entries) {
    testWidgets('every word stands where the web app\'s stands: ${e.key}', (tester) => check(tester, e.key, e.value.$1, e.value.$2, word: touched[e.key], scrolled: e.value.$3));
  }
}
