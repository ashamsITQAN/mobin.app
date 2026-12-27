// A file the reader saves where they choose (the web app's download), or picks to read (its file input).
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

abstract class Files {
  /// Saves [bytes] under [name] where the reader chooses; false when they did not.
  Future<bool> save(String name, Uint8List bytes, String mime);

  /// The bytes of a file the reader picks; null when they did not.
  Future<Uint8List?> pick();
}

class PhoneFiles implements Files {
  @override
  Future<bool> save(String name, Uint8List bytes, String mime) async => await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mime) != null;

  @override
  Future<Uint8List?> pick() async {
    // (any file: on Android a backup is often listed as of no known type, and the reading says when it is not one)
    final f = await FilePicker.pickFile();
    return f?.readAsBytes();
  }
}
