// صورة شاشة القايمة المشتركة + سلوك الإضافة والتأشير.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/shared_list/shared_list_api.dart';
import 'package:fekra/features/shared_list/shared_list_models.dart';
import 'package:fekra/features/shared_list/shared_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

class _FakeApi implements SharedListApi {
  _FakeApi();

  final List<SharedList> lists = [
    const SharedList(id: 'l1', name: 'قايمة البيت', joinCode: '49YZTL', isOwner: true),
  ];
  final Map<String, List<SharedListItem>> byList = {
    'l1': [
      const SharedListItem(id: 'i1', title: 'لبن'),
      const SharedListItem(id: 'i2', title: 'عيش'),
      const SharedListItem(id: 'i3', title: 'جبنة', done: true),
    ],
  };
  int seq = 0;
  final List<String> calls = [];

  @override
  Future<List<SharedList>> myLists() async => List.of(lists);

  @override
  Future<SharedList> createList(String name) async {
    seq++;
    final list = SharedList(id: 'n$seq', name: name, joinCode: 'NEW123', isOwner: true);
    lists.add(list);
    byList[list.id] = [];
    return list;
  }

  @override
  Future<SharedList> joinList(String code) async {
    if (code.toUpperCase() != '49YZTL') {
      throw const SharedListException('الكود مش موجود، راجع الحروف');
    }
    return lists.first;
  }

  @override
  Future<List<SharedListItem>> items(String listId) async =>
      List.of(byList[listId] ?? const []);

  @override
  Future<void> addItem(String listId, String title) async {
    seq++;
    (byList[listId] ??= []).add(SharedListItem(id: 'i$seq', title: title));
    calls.add('add:$title');
  }

  @override
  Future<void> setDone(String itemId, bool done) async {
    calls.add('done:$itemId:$done');
    for (final entry in byList.entries) {
      final idx = entry.value.indexWhere((i) => i.id == itemId);
      if (idx >= 0) {
        final item = entry.value[idx];
        entry.value[idx] = SharedListItem(id: item.id, title: item.title, done: done);
      }
    }
  }

  @override
  Stream<void> itemChanges(String listId) => const Stream<void>.empty();

  @override
  Future<void> deleteItem(String itemId) async {
    calls.add('delete:$itemId');
    for (final entry in byList.entries) {
      entry.value.removeWhere((i) => i.id == itemId);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    // Roboto هنا بيقوم مقام خط النظام اللاتيني (زي الموبايل) عشان حروف الكود.
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> pump(WidgetTester tester, SharedListApi api) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('ar'),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: SharedListScreen(api: api),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('بيعرض الكود والعناصر', (tester) async {
    final api = _FakeApi();
    await pump(tester, api);
    expect(find.text('قايمة المشتريات'), findsWidgets);
    expect(find.text('كود المشاركة: 49YZTL'), findsOneWidget);
    expect(find.text('1 من 3'), findsOneWidget);
    expect(find.text('لبن'), findsOneWidget);
  });

  testWidgets('التأشير على عنصر بيتحفظ', (tester) async {
    final api = _FakeApi();
    await pump(tester, api);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(api.calls.any((c) => c.startsWith('done:i1:true')), isTrue);
  });

  testWidgets('إضافة عنصر جديد', (tester) async {
    final api = _FakeApi();
    await pump(tester, api);
    await tester.enterText(find.byType(TextField), 'زيت');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(api.calls.contains('add:زيت'), isTrue);
    expect(find.text('زيت'), findsOneWidget);
  });

  testWidgets('صورة شاشة القايمة المشتركة', (tester) async {
    await pump(tester, _FakeApi());
    await expectLater(
        find.byType(SharedListScreen), matchesGoldenFile('goldens/shared_list.png'));
  });
}
