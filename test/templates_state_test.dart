import 'package:fekra/features/sync/state_merge.dart';
import 'package:fekra/features/templates/template_models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row(String id, String name, String kind) => {
      'id': id,
      'kind': kind,
      'name': name,
      'values': <String, dynamic>{},
      'createdAt': '2026-12-01T00:00:00.000',
    };

void main() {
  test('القالب بيرجع زي ما اتخزن', () {
    final t = ItemTemplate(
      id: 't1',
      kind: TemplateKind.transaction,
      name: 'قهوة الصبح',
      values: {
        TxTemplateValues.type: 'expense',
        TxTemplateValues.amount: 35.0,
        TxTemplateValues.description: 'قهوة',
        TxTemplateValues.category: 'طعام',
      },
      createdAt: DateTime(2026, 12, 1),
    );

    final back = ItemTemplate.fromJson(t.toJson())!;

    expect(back.id, 't1');
    expect(back.name, 'قهوة الصبح');
    expect(back.kind, TemplateKind.transaction);
    expect(back.values[TxTemplateValues.amount], 35.0);
    expect(back.values[TxTemplateValues.category], 'طعام');
  });

  test('السطر البايظ بيتشال والباقي بيفضل', () {
    final list = ItemTemplate.listFromJson([
      _row('a', 'جيم', 'event'),
      {'name': 'من غير id'},
      'مش map',
      _row('c', 'مواصلات', 'transaction'),
    ]);

    expect(list.map((t) => t.id), ['a', 'c']);
    expect(list.first.kind, TemplateKind.event);
    expect(list.last.kind, TemplateKind.transaction);
  });

  test('قوالب الجهازين بتتجمع بالـ id', () {
    final local = <String, dynamic>{
      'profile': {'fullName': 'مصطفى'},
      'templates': [_row('a', 'قهوة', 'transaction')],
    };
    final remote = <String, dynamic>{
      'profile': {'fullName': 'مصطفى'},
      'templates': [_row('b', 'جيم', 'event')],
    };

    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: null,
      localAt: DateTime(2026, 12, 2),
      remoteAt: DateTime(2026, 12, 1),
    );

    final ids = (merged['templates'] as List).map((e) => e['id']).toSet();
    expect(ids, {'a', 'b'});
  });

  test('القالب المتمسوح مش بيرجع من الجهاز التاني', () {
    final local = <String, dynamic>{
      'profile': {'fullName': 'مصطفى'},
      'templates': [_row('a', 'قهوة', 'transaction')],
    };
    final remote = <String, dynamic>{
      'profile': {'fullName': 'مصطفى'},
      'templates': <dynamic>[],
    };
    final base = <String, dynamic>{
      'profile': {'fullName': 'مصطفى'},
      'templates': [
        _row('a', 'قهوة', 'transaction'),
        _row('b', 'جيم', 'event'),
      ],
    };

    final merged = mergeSnapshots(
      local: local,
      remote: remote,
      base: base,
      localAt: DateTime(2026, 12, 2),
      remoteAt: DateTime(2026, 12, 1),
    );

    final ids = (merged['templates'] as List).map((e) => e['id']).toSet();
    expect(ids, {'a'});
  });
}
