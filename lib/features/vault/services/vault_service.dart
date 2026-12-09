/// الخزنة: فتح بالبصمة، مدخلات مشفرة على الجهاز، وتصدير/استيراد بكلمة سر.
/// المفتاح اللي على الجهاز (Keystore/Keychain) مش بيتحط في أي حالة بتتزامن.
import 'dart:convert';
import 'dart:typed_data';

import '../../auth/services/app_lock_service.dart';
import '../vault_models.dart';
import 'vault_crypto.dart';
import 'vault_key_store.dart';
import 'vault_store.dart';

class VaultImportException implements Exception {
  final String message;
  const VaultImportException(this.message);
  @override
  String toString() => message;
}

class VaultService {
  VaultService({
    VaultKeyStore? keys,
    VaultStore? store,
    Future<bool> Function()? authenticate,
    DateTime Function()? now,
    int kdfIterations = VaultCrypto.kdfIterations,
  })  : _keys = keys ?? DeviceVaultKeyStore(),
        _store = store ?? FileVaultStore(),
        _authenticate = authenticate ?? AppLockService.unlock,
        _now = now ?? DateTime.now,
        _kdfIterations = kdfIterations;

  final VaultKeyStore _keys;
  final VaultStore _store;
  final Future<bool> Function() _authenticate;
  final DateTime Function() _now;
  final int _kdfIterations;

  bool _unlocked = false;
  List<VaultEntry> _entries = const [];
  Uint8List? _key;

  bool get unlocked => _unlocked;
  List<VaultEntry> get entries => List.unmodifiable(_entries);

  /// بيطلب بصمة أو وش، وبعدها بيفك الملف بمفتاح الجهاز.
  /// البصمة لو فشلت أو المستخدم لغى، الخزنة بتفضل مقفولة.
  Future<bool> unlock() async {
    if (_unlocked) return true;
    final ok = await _authenticate();
    if (!ok) return false;
    final key = await _keys.ensure();
    _entries = await _store.load(key);
    _key = key;
    _unlocked = true;
    return true;
  }

  /// بيتنادى لما التطبيق يخرج من المقدمة، أو لما المستخدم يقفلها بنفسه.
  void lock() {
    _unlocked = false;
    _entries = const [];
    _key = null;
  }

  Future<VaultEntry> addEntry({
    required String name,
    String username = '',
    String password = '',
    String note = '',
  }) async {
    final now = _now();
    final entry = VaultEntry(
      id: 'v${now.microsecondsSinceEpoch}',
      name: name.trim(),
      username: username.trim(),
      password: password,
      note: note.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await _persist([..._entries, entry]);
    return entry;
  }

  Future<void> updateEntry(VaultEntry entry) async {
    final next = [
      for (final e in _entries)
        if (e.id == entry.id) entry.copyWith(updatedAt: _now()) else e,
    ];
    await _persist(next);
  }

  Future<void> deleteEntry(String id) async {
    await _persist([
      for (final e in _entries)
        if (e.id != id) e,
    ]);
  }

  Future<void> _persist(List<VaultEntry> next) async {
    final key = _key;
    if (!_unlocked || key == null) {
      throw StateError('الخزنة مقفولة');
    }
    await _store.save(next, key);
    _entries = next;
  }

  /// ملف تصدير مشفّر بكلمة سر المستخدم، عن طريق PBKDF2 (مش مفتاح الجهاز).
  Future<Uint8List> exportBytes(String passphrase) async {
    if (!_unlocked) throw StateError('الخزنة مقفولة');
    final salt = VaultCrypto.randomBytes(VaultCrypto.saltLength);
    final fileKey = VaultCrypto.deriveKeyFromPassphrase(
      passphrase,
      salt,
      iterations: _kdfIterations,
    );
    final payload = utf8.encode(jsonEncode({
      'format': 'fekra-vault',
      'version': 1,
      'entries': _entries.map((e) => e.toJson()).toList(),
    }));
    final blob = VaultCrypto.encrypt(key: fileKey, plain: Uint8List.fromList(payload));
    final envelope = {
      'app': 'fekra',
      'kind': 'vault-export',
      'version': 1,
      'kdf': 'pbkdf2-hmac-sha256',
      'iterations': _kdfIterations,
      'salt': base64Encode(salt),
      'blob': base64Encode(blob),
      'createdAt': _now().toUtc().toIso8601String(),
    };
    return Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(envelope)),
    );
  }

  /// بيرجّع عدد المدخلات اللي اتضافت أو اتحدثت. كلمة سر غلط = استثناء،
  /// والمدخلات القديمة بتفضل زي ما هي.
  Future<int> importBytes(Uint8List bytes, String passphrase) async {
    if (!_unlocked) throw StateError('الخزنة مقفولة');
    Map<String, dynamic> envelope;
    Uint8List salt;
    Uint8List blob;
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) throw const FormatException();
      envelope = Map<String, dynamic>.from(decoded);
      if (envelope['kind'] != 'vault-export') throw const FormatException();
      salt = base64Decode(envelope['salt']?.toString() ?? '');
      blob = base64Decode(envelope['blob']?.toString() ?? '');
    } catch (_) {
      throw const VaultImportException('الملف مش ملف خزنة من فكرة.');
    }
    final iterations =
        envelope['iterations'] is num ? (envelope['iterations'] as num).toInt() : _kdfIterations;
    final fileKey = VaultCrypto.deriveKeyFromPassphrase(
      passphrase,
      salt,
      iterations: iterations,
    );
    Uint8List plain;
    try {
      plain = VaultCrypto.decrypt(key: fileKey, blob: blob);
    } catch (_) {
      throw const VaultImportException('كلمة السر غلط، أو الملف اتغيّر.');
    }
    final decoded = jsonDecode(utf8.decode(plain));
    final incoming = VaultEntry.listFromJson(decoded is Map ? decoded['entries'] : decoded);
    if (incoming.isEmpty) return 0;
    final byId = {for (final e in _entries) e.id: e};
    var changed = 0;
    for (final e in incoming) {
      final existing = byId[e.id];
      if (existing == null) {
        byId[e.id] = e;
        changed++;
      } else if (e.updatedAt.isAfter(existing.updatedAt)) {
        byId[e.id] = e;
        changed++;
      }
    }
    if (changed == 0) return 0;
    await _persist(byId.values.toList());
    return changed;
  }

  /// مسح كامل: الملف والمفتاح. مفيش رجوع بعدها.
  Future<void> wipeAll() async {
    await _store.wipe();
    await _keys.delete();
    lock();
  }
}
