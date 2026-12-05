import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/sync/chat_merge.dart';

Map<String, dynamic> m(String role, String text, int min) => {
      'role': role,
      'text': text,
      'created_at': DateTime.utc(2026, 12, 3, 10, min).toIso8601String(),
    };

void main() {
  test('union, de-duplicated and time ordered', () {
    final a = [m('user', 'hi', 1), m('assistant', 'hello', 2)];
    final b = [m('assistant', 'hello', 2), m('user', 'more', 3)];
    final r = mergeChatMessages(a, b);
    expect(r.map((e) => e['text']).toList(), ['hi', 'hello', 'more']);
  });
  test('keeps newest 80', () {
    final a = [for (var i = 0; i < 100; i++) m('user', 'm$i', i % 60)];
    expect(mergeChatMessages(a, const [], limit: 80).length, 80);
  });
  test('empty remote never wipes local', () {
    final a = [m('user', 'hi', 1)];
    expect(mergeChatMessages(a, const []).length, 1);
    expect(mergeChatMemory(local: 'x', remote: '', localAt: DateTime(2026), remoteAt: DateTime(2027)), 'x');
  });
  test('memory newer side wins', () {
    expect(mergeChatMemory(local: 'old', remote: 'new', localAt: DateTime(2026), remoteAt: DateTime(2027)), 'new');
    expect(mergeChatMemory(local: 'mine', remote: 'theirs', localAt: DateTime(2027), remoteAt: DateTime(2026)), 'mine');
  });
}
