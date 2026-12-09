/// حالة الخزنة في الواجهة: مقفولة/مفتوحة، المدخلات، ورسالة الخطأ.
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services/vault_service.dart';
import 'vault_models.dart';

final vaultServiceProvider = Provider<VaultService>((ref) => VaultService());

class VaultState {
  final bool unlocked;
  final bool busy;
  final List<VaultEntry> entries;
  final String? error;

  const VaultState({
    this.unlocked = false,
    this.busy = false,
    this.entries = const [],
    this.error,
  });
}

class VaultController extends StateNotifier<VaultState> {
  VaultController(this._service)
      : super(VaultState(unlocked: _service.unlocked, entries: _service.entries));

  final VaultService _service;

  Future<bool> unlock() async {
    if (state.busy) return state.unlocked;
    state = VaultState(unlocked: state.unlocked, busy: true, entries: state.entries);
    try {
      final ok = await _service.unlock();
      state = VaultState(
        unlocked: _service.unlocked,
        entries: _service.entries,
        error: ok ? null : 'مقدرناش نتأكد من البصمة. جرّب تاني.',
      );
      return ok;
    } catch (e) {
      state = VaultState(
        unlocked: false,
        entries: const [],
        error: 'الخزنة مش بتفتح: $e',
      );
      return false;
    }
  }

  void lock() {
    _service.lock();
    state = const VaultState();
  }

  Future<VaultEntry?> addEntry({
    required String name,
    String username = '',
    String password = '',
    String note = '',
  }) async {
    try {
      final entry = await _service.addEntry(
        name: name,
        username: username,
        password: password,
        note: note,
      );
      state = VaultState(unlocked: true, entries: _service.entries);
      return entry;
    } catch (e) {
      state = VaultState(unlocked: state.unlocked, entries: state.entries, error: '$e');
      return null;
    }
  }

  Future<bool> updateEntry(VaultEntry entry) async {
    try {
      await _service.updateEntry(entry);
      state = VaultState(unlocked: true, entries: _service.entries);
      return true;
    } catch (e) {
      state = VaultState(unlocked: state.unlocked, entries: state.entries, error: '$e');
      return false;
    }
  }

  Future<bool> deleteEntry(String id) async {
    try {
      await _service.deleteEntry(id);
      state = VaultState(unlocked: true, entries: _service.entries);
      return true;
    } catch (e) {
      state = VaultState(unlocked: state.unlocked, entries: state.entries, error: '$e');
      return false;
    }
  }

  Future<Uint8List?> exportBytes(String passphrase) async {
    try {
      return await _service.exportBytes(passphrase);
    } catch (e) {
      state = VaultState(unlocked: state.unlocked, entries: state.entries, error: '$e');
      return null;
    }
  }

  /// عدد المدخلات اللي اتضافت، أو null لو حصل خطأ (والخطأ في state.error).
  Future<int?> importBytes(Uint8List bytes, String passphrase) async {
    try {
      final count = await _service.importBytes(bytes, passphrase);
      state = VaultState(unlocked: true, entries: _service.entries);
      return count;
    } on VaultImportException catch (e) {
      state = VaultState(unlocked: state.unlocked, entries: state.entries, error: e.message);
      return null;
    } catch (e) {
      state = VaultState(unlocked: state.unlocked, entries: state.entries, error: '$e');
      return null;
    }
  }

  Future<void> wipeAll() async {
    await _service.wipeAll();
    state = const VaultState();
  }

  void clearError() {
    if (state.error == null) return;
    state = VaultState(unlocked: state.unlocked, entries: state.entries);
  }
}

final vaultControllerProvider =
    StateNotifierProvider<VaultController, VaultState>((ref) {
  return VaultController(ref.watch(vaultServiceProvider));
});
