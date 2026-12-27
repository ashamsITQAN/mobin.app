// A doc too long for one card: the picture's way is dimmed, and says why, before it is pressed (Ahmad, 19 Dec 2026).
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobin/share/share_card.dart';
import 'package:mobin/share/share_doc.dart';
import 'package:mobin/share/share_window.dart';
import 'package:mobin/ui/colors.dart';

void main() {
  testWidgets('a doc too long for one card dims «صورة PNG» as soon as the window opens', (tester) async {
    late ui.Image im;
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawColor(const Color(0xFFFFFFFF), BlendMode.src);
      im = await rec.endRecording().toImage(4, 4);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ShareWindow(
            colors: MobinColors.light,
            doc: const ShareDoc(name: 'long', title: 'طويل', body: 'نص'),
            text: (d) async => d.body,
            sender: NoSender(),
            paint: (d, pageH) async => CardPaint(pngMax + 5, [im]),
            onChoices: (a, b, c, d) {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final st = tester.state<ShareWindowState>(find.byType(ShareWindow));
    expect(st.pngOff, isTrue);
    expect(st.msg, 'المحتوى طويل (${'٦٥'} سطرًا) ولا يصلح بطاقة واحدة: تُشارَك PDF أو نصًّا.');
    expect(st.png, isNull);
  });
}
