// اختبارات الخزنة: التشفير، التصدير والاستيراد، والقفل.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fekra/features/sync/state_merge.dart';
import 'package:fekra/features/vault/services/vault_crypto.dart';
import 'package:fekra/features/vault/services/vault_key_store.dart';
import 'package:fekra/features/vault/services/vault_service.dart';
import 'package:fekra/features/vault/services/vault_store.dart';
import 'package:fekra/features/vault/vault_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مفتاح في الذاكرة بدل Keystore.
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

const _passphrase = 'كلمة-سر-قوية-123';

VaultService _service({
  VaultKeyStore? keys,
  VaultStore? store,
  bool authenticate = true,
}) =>
    VaultService(
      keys: keys ?? _MemoryKeyStore(),
      store: store ?? _MemoryStore(),
      authenticate: () async => authenticate,
      kdfIterations: 1200,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('المدخل بيلف ويرجع زي ما هو، ومش بيتخزن مقروء', () async {
    final dir = Directory.systemTemp.createTempSync('vault-test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = FileVaultStore(directory: () async => dir);
    final keys = _MemoryKeyStore();
    final service = _service(keys: keys, store: store);

    expect(await service.unlock(), isTrue);
    await service.addEntry(
      name: 'جيميل',
      username: 'mostafa@example.com',
      password: 'S3cret-Pass!',
      note: 'الحساب الأساسي',
    );

    // الملف على القرص مشفّر: الباسورد مش موجود في البايتات.
    final raw = File('${dir.path}/${FileVaultStore.fileName}').readAsBytesSync();
    expect(raw.isNotEmpty, isTrue);
    expect(utf8.decode(raw, allowMalformed: true).contains('S3cret-Pass!'), isFalse);

    // خزنة تانية بنفس المفتاح بتقرا نفس المدخل.
    final again = _service(keys: keys, store: store);
    expect(await again.unlock(), isTrue);
    expect(again.entries.length, 1);
    expect(again.entries.first.name, 'جيميل');
    expect(again.entries.first.username, 'mostafa@example.com');
    expect(again.entries.first.password, 'S3cret-Pass!');
    expect(again.entries.first.note, 'الحساب الأساسي');
  });

  test('مفتاح غلط مش بيفتح الملف', () {
    final key = VaultCrypto.randomBytes(32);
    final other = VaultCrypto.randomBytes(32);
    final blob = VaultCrypto.encrypt(
      key: key,
      plain: Uint8List.fromList(utf8.encode('باسورد سري')),
    );
    expect(VaultCrypto.decrypt(key: key, blob: blob), isNotEmpty);
    expect(
      () => VaultCrypto.decrypt(key: other, blob: blob),
      throwsA(isA<VaultCryptoException>()),
    );
  });

  test('ملف التصدير مش بيتقرا من غير كلمة السر', () async {
    final service = _service();
    await service.unlock();
    await service.addEntry(name: 'فيسبوك', username: 'mostafa@example.com', password: 'Fb!2026x');

    final bytes = await service.exportBytes(_passphrase);
    final text = utf8.decode(bytes);
    expect(text.contains('Fb!2026x'), isFalse);
    expect(text.contains('mostafa@example.com'), isFalse);

    final envelope = jsonDecode(text) as Map<String, dynamic>;
    expect(envelope['kind'], 'vault-export');
    expect(envelope['kdf'], 'pbkdf2-hmac-sha256');

    // حتى لو شيلنا التشفير وفكينا الـbase64، محتاج كلمة السر.
    final salt = base64Decode(envelope['salt'] as String);
    final blob = base64Decode(envelope['blob'] as String);
    final wrongKey = VaultCrypto.deriveKeyFromPassphrase('كلمة-غلط-999', salt, iterations: 1200);
    expect(
      () => VaultCrypto.decrypt(key: wrongKey, blob: blob),
      throwsA(isA<VaultCryptoException>()),
    );
  });

  test('استيراد بكلمة سر غلط بيفشل ومش بيغيّر حاجة', () async {
    final source = _service();
    await source.unlock();
    await source.addEntry(name: 'انستجرام', password: 'ig-pass-1');
    final bytes = await source.exportBytes(_passphrase);

    final target = _service();
    await target.unlock();
    await target.addEntry(name: 'جيميل', password: 'gm-pass-1');

    await expectLater(
      target.importBytes(bytes, 'كلمة-غلط-999'),
      throwsA(isA<VaultImportException>()),
    );
    expect(target.entries.length, 1);
    expect(target.entries.first.name, 'جيميل');
  });

  test('استيراد بكلمة السر الصح بيرجّع المدخلات', () async {
    final source = _service();
    await source.unlock();
    await source.addEntry(name: 'انستجرام', username: 'mostafa_dev', password: 'ig-pass-1');
    await source.addEntry(name: 'راوتر البيت', username: 'admin', password: 'router-pass');
    final bytes = await source.exportBytes(_passphrase);

    final target = _service();
    await target.unlock();
    final count = await target.importBytes(bytes, _passphrase);

    expect(count, 2);
    expect(target.entries.map((e) => e.name), containsAll(['انستجرام', 'راوتر البيت']));
    expect(target.entries.firstWhere((e) => e.name == 'راوتر البيت').password, 'router-pass');
  });

  test('القفل بيمسح المدخلات من الذاكرة', () async {
    final service = _service();
    await service.unlock();
    await service.addEntry(name: 'جيميل', password: 'gm-pass-1');
    expect(service.entries, isNotEmpty);

    service.lock();
    expect(service.unlocked, isFalse);
    expect(service.entries, isEmpty);
    expect(
      () => service.addEntry(name: 'تاني', password: 'x'),
      throwsA(isA<StateError>()),
    );
  });

  test('بصمة فاشلة = الخزنة تفضل مقفولة', () async {
    final service = _service(authenticate: false);
    expect(await service.unlock(), isFalse);
    expect(service.unlocked, isFalse);
    expect(service.entries, isEmpty);
  });

  test('مفيش أي حاجة من الخزنة في الحالة اللي بتتزامن', () async {
    expect(kSyncedLists.contains('vault'), isFalse);
    expect(kSyncedLists.contains('vaultEntries'), isFalse);

    final service = _service();
    await service.unlock();
    await service.addEntry(name: 'جيميل', username: 'vault@example.com', password: 'NeverSynced!42');

    // حالة التطبيق بتتحفظ عادةً بعد أي تعديل، فبنسجل ولد عشان نحفظ.
    final notifier = FekraNotifier();
    notifier.addKid(name: 'يوسف');

    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      final value = prefs.get(key);
      if (value is! String) continue;
      expect(value.contains('NeverSynced!42'), isFalse, reason: 'المفتاح $key فيه باسورد الخزنة');
      expect(value.contains('vault@example.com'), isFalse, reason: 'المفتاح $key فيه يوزر الخزنة');
    }
  });

  test('مسح الخزنة بيشيل الملف والمفتاح', () async {
    final keys = _MemoryKeyStore();
    final store = _MemoryStore();
    final service = _service(keys: keys, store: store);
    await service.unlock();
    await service.addEntry(name: 'جيميل', password: 'gm-pass-1');

    await service.wipeAll();
    expect(store.entries, isEmpty);
    expect(keys.key, isNull);
    expect(service.unlocked, isFalse);
  });
}
