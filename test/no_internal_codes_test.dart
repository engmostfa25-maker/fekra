// أكواد داخلية زي BR-11 مكانها الكود مش شاشة المستخدم.
// الاختبار ده بيفشل لو أي كود بالشكل ده رجع في أي ملف في lib.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _code = RegExp(r'BR-\d\d');

String _stripComments(String src) {
  final withoutBlocks = src.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  return withoutBlocks
      .split('\n')
      .map((line) {
        final i = line.indexOf('//');
        return i == -1 ? line : line.substring(0, i);
      })
      .join('\n');
}

void main() {
  test('مفيش أكواد داخلية في أي نص بيوصل للمستخدم', () {
    final hits = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final f in files) {
      final code = _stripComments(f.readAsStringSync());
      final lines = code.split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (_code.hasMatch(lines[i])) {
          hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(hits, isEmpty, reason: 'أكواد داخلية ظاهرة في نص:\n${hits.join('\n')}');
  });
}
