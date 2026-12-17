// The app's one screen: the slim bar, and the printed page filling the rest. Later pages lie to the left.
import 'package:material_ui/material_ui.dart';

import '../data/meta.dart';
import '../data/store.dart';
import '../ui/colors.dart';
import '../ui/icons.dart';
import '../ui/top_bar.dart';
import 'page_shell.dart';
import 'page_source.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.meta, required this.source, required this.store, required this.colors, required this.onTheme});
  final Meta meta;
  final PageSource source;
  final Store store;
  final MobinColors colors;
  final VoidCallback onTheme;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late int _page = (int.tryParse(widget.store.get('page', '1')) ?? 1).clamp(widget.meta.first, widget.meta.last);
  late final _pages = PageController(initialPage: _page - widget.meta.first);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors, meta = widget.meta;
    return Scaffold(
      backgroundColor: c.paper,
      body: SafeArea(
        child: Column(
          children: [
            TopBar(colors: c, onTheme: widget.onTheme),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                // the page reaches the edges of the screen: 4 points on each side, and 2 spare under its head and foot
                final width = box.maxWidth - 8, room = box.maxHeight - headHeight - footHeight - 2;
                return Stack(
                  children: [
                    PageView.builder(
                      controller: _pages,
                      itemCount: meta.last - meta.first + 1,
                      onPageChanged: (i) {
                        _page = meta.first + i;
                        widget.store.set('page', '$_page'); // the app opens next time where the reading was
                      },
                      itemBuilder: (context, i) => Center(
                        child: PageShell(number: meta.first + i, meta: meta, source: widget.source, colors: c, width: width, room: room),
                      ),
                    ),
                    // above the lower gold line and the page number
                    Positioned(right: 10, bottom: 46, child: _SearchButton(colors: c)),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.colors});
  final MobinColors colors;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'البحث والتنقل',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: colors.accent,
          border: Border.all(color: colors.accent),
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [BoxShadow(color: Color.fromRGBO(0, 0, 0, .18), offset: Offset(0, 3), blurRadius: 12)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MobinIcon.search.draw(21, colors.paper),
            const SizedBox(width: 7),
            Text('بحث وتنقّل', style: TextStyle(fontSize: 14, height: 1, color: colors.paper)),
          ],
        ),
      ),
    );
  }
}
