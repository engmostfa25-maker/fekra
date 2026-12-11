// صور الشاشات الحقيقية للخزنة، مقاس موبايل 390×844.
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/features/vault/services/vault_crypto.dart';
import 'package:fekra/features/vault/services/vault_key_store.dart';
import 'package:fekra/features/vault/services/vault_service.dart';
import 'package:fekra/features/vault/services/vault_store.dart';
import 'package:fekra/features/vault/vault_entry_screen.dart';
import 'package:fekra/features/vault/vault_models.dart';
import 'package:fekra/features/vault/vault_provider.dart';
import 'package:fekra/features/vault/vault_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> _loadFont(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

class _MemoryKeyStore implements VaultKeyStore {
  Uint8List? key;
  @override
  Future<Uint8List?> read() async => key;
  @override
  Future<void> write(Uint8List value) async => key = value;
  @override
  Future<void> delete() async => key = null;
  @override
  Future<Uint8List> ensure() async => key ??= VaultCrypto.randomBytes(32);
}

class _MemoryStore implements VaultStore {
  List<VaultEntry> entries = const [];
  @override
  Future<List<VaultEntry>> load(Uint8List key) async => entries;
  @override
  Future<void> save(List<VaultEntry> list, Uint8List key) async => entries = list;
  @override
  Future<void> wipe() async => entries = const [];
}

final _now = DateTime(2026, 12, 9, 14, 20);

final _sample = <VaultEntry>[
  VaultEntry(
      id: 'e1',
      name: 'فيسبوك',
      username: 'mostafa@example.com',
      password: 'Fb!2026x',
      note: 'الحساب الأساسي',
      createdAt: _now,
      updatedAt: _now),
  VaultEntry(
      id: 'e2',
      name: 'جيميل',
      username: 'mostafa@example.com',
      password: 'Gm!2026x',
      createdAt: _now,
      updatedAt: _now),
  VaultEntry(
      id: 'e3',
      name: 'انستجرام',
      username: 'mostafa_dev',
      password: 'Ig!2026x',
      createdAt: _now,
      updatedAt: _now),
  VaultEntry(
      id: 'e4',
      name: 'راوتر البيت',
      username: 'admin',
      password: 'Rtr!2026x',
      createdAt: _now,
      updatedAt: _now),
];

Future<VaultService> _service({required bool unlocked}) async {
  final store = _MemoryStore()..entries = _sample;
  final service = VaultService(
    keys: _MemoryKeyStore(),
    store: store,
    authenticate: () async => true,
    now: () => _now,
    kdfIterations: 1200,
  );
  if (unlocked) await service.unlock();
  return service;
}

Widget _app(VaultService service, Widget screen) => ProviderScope(
      overrides: [vaultServiceProvider.overrideWithValue(service)],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        locale: const Locale('ar'),
        home: screen,
      ),
    );

Future<void> _shoot(WidgetTester t, VaultService service, Widget screen, String name) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(service, screen));
  await t.pump(const Duration(milliseconds: 400));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('Cairo', '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    await _loadFont('Roboto', '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf');
    await _loadFont('MaterialIcons',
        '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('gate', (t) async {
    final service = await _service(unlocked: false);
    await _shoot(t, service, const VaultScreen(), 'vault_real_1_gate');
  });

  testWidgets('list', (t) async {
    final service = await _service(unlocked: true);
    await _shoot(t, service, const VaultScreen(), 'vault_real_2_list');
  });

  testWidgets('entry', (t) async {
    final service = await _service(unlocked: true);
    await _shoot(t, service, const VaultEntryScreen(entryId: 'e1'), 'vault_real_3_entry');
  });

  testWidgets('add sheet', (t) async {
    final service = await _service(unlocked: true);
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(service, const VaultScreen()));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('+ جديد'));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/vault_real_4_add.png'));
  });
}
