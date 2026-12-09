/// مكان الخزنة على الجهاز: ملف واحد مشفّر جوه مجلد التطبيق.
/// الملف ده مش جزء من الحالة اللي بتتزامن مع السيرفر.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../vault_models.dart';
import 'vault_crypto.dart';

abstract class VaultStore {
  Future<List<VaultEntry>> load(Uint8List key);
  Future<void> save(List<VaultEntry> entries, Uint8List key);
  Future<void> wipe();
}

class FileVaultStore implements VaultStore {
  static const String fileName = 'vault.enc';

  final Future<Directory> Function() _directory;

  FileVaultStore({Future<Directory> Function()? directory})
      : _directory = directory ?? getApplicationSupportDirectory;

  Future<File> _file() async {
    final dir = await _directory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/$fileName');
  }

  @override
  Future<List<VaultEntry>> load(Uint8List key) async {
    final file = await _file();
    if (!await file.exists()) return const [];
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return const [];
    final plain = VaultCrypto.decrypt(key: key, blob: bytes);
    final decoded = jsonDecode(utf8.decode(plain));
    if (decoded is Map && decoded['entries'] is List) {
      return VaultEntry.listFromJson(decoded['entries']);
    }
    return VaultEntry.listFromJson(decoded);
  }

  @override
  Future<void> save(List<VaultEntry> entries, Uint8List key) async {
    final plain = Uint8List.fromList(utf8.encode(jsonEncode({
      'format': 'fekra-vault',
      'version': 1,
      'entries': entries.map((e) => e.toJson()).toList(),
    })));
    final blob = VaultCrypto.encrypt(key: key, plain: plain);
    final file = await _file();
    await file.writeAsBytes(blob, flush: true);
  }

  @override
  Future<void> wipe() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('VaultStore wipe failed: $e');
    }
  }
}
