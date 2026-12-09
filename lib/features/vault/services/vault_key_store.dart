/// مفتاح الخزنة: ٢٥٦ بيت بيتولد على الجهاز وبيفضل في Android Keystore أو iOS
/// Keychain. مفيش أي نسخة منه في الحالة اللي بتتزامن ولا على السيرفر.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'vault_crypto.dart';

abstract class VaultKeyStore {
  Future<Uint8List?> read();
  Future<void> write(Uint8List key);
  Future<void> delete();

  /// المفتاح الموجود، أو مفتاح جديد لو مفيش.
  Future<Uint8List> ensure();
}

class DeviceVaultKeyStore implements VaultKeyStore {
  static const String storageKey = 'fekra.vault.key.v1';

  final FlutterSecureStorage _storage;

  DeviceVaultKeyStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  @override
  Future<Uint8List?> read() async {
    final raw = await _storage.read(key: storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final bytes = base64Decode(raw);
      if (bytes.length != VaultCrypto.keyLength) return null;
      return bytes;
    } catch (e) {
      debugPrint('VaultKeyStore read failed: $e');
      return null;
    }
  }

  @override
  Future<void> write(Uint8List key) =>
      _storage.write(key: storageKey, value: base64Encode(key));

  @override
  Future<void> delete() => _storage.delete(key: storageKey);

  @override
  Future<Uint8List> ensure() async {
    final existing = await read();
    if (existing != null) return existing;
    final fresh = VaultCrypto.randomBytes(VaultCrypto.keyLength);
    await write(fresh);
    return fresh;
  }
}
