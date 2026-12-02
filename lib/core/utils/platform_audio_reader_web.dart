import 'dart:typed_data';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

Future<Uint8List?> readAudioBytesFromPath(String path) async {
  if (path.isEmpty) return null;
  try {
    final response = await web.window.fetch(path.toJS).toDart;
    final arrayBuffer = await (response as web.Response).arrayBuffer().toDart;
    return (arrayBuffer as JSArrayBuffer).toDart.asUint8List();
  } catch (e) {
    return null;
  }
}
