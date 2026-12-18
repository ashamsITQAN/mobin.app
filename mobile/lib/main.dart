import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'data/awake.dart';
import 'data/ayat.dart';
import 'data/meta.dart';
import 'data/store.dart';
import 'mushaf/page_source.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final meta = Meta.parse(await rootBundle.loadString('assets/data/meta.json'));
  runApp(MobinApp(meta: meta, source: PageSource(), ayat: AyatSource(), store: await Store.open(), keepAwake: keepScreenAwake));
}
