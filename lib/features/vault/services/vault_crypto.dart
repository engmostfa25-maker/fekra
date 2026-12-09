/// تشفير الخزنة: AES-GCM بمفتاح ٢٥٦ بيت، و PBKDF2 لملف التصدير.
/// المفتاح اللي على الجهاز مش بيتحط في أي حاجة بتتزامن.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

class VaultCryptoException implements Exception {
  final String message;
  const VaultCryptoException(this.message);
  @override
  String toString() => message;
}

class VaultCrypto {
  VaultCrypto._();

  /// ٢٥٦ بيت.
  static const int keyLength = 32;
  static const int nonceLength = 12;
  static const int tagLength = 16;

  /// عدد لفات PBKDF2 لملف التصدير.
  static const int kdfIterations = 210000;
  static const int saltLength = 16;

  static Uint8List randomBytes(int length) {
    final rnd = Random.secure();
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = rnd.nextInt(256);
    }
    return out;
  }

  /// بيرجّع nonce + ciphertext + tag في بايت واحد.
  static Uint8List encrypt({
    required Uint8List key,
    required Uint8List plain,
    Uint8List? nonce,
  }) {
    if (key.length != keyLength) {
      throw const VaultCryptoException('طول المفتاح غلط');
    }
    final n = nonce ?? randomBytes(nonceLength);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(true, AEADParameters(KeyParameter(key), tagLength * 8, n, Uint8List(0)));
    final body = cipher.process(plain);
    final out = Uint8List(nonceLength + body.length);
    out.setRange(0, nonceLength, n);
    out.setRange(nonceLength, out.length, body);
    return out;
  }

  static Uint8List decrypt({required Uint8List key, required Uint8List blob}) {
    if (key.length != keyLength) {
      throw const VaultCryptoException('طول المفتاح غلط');
    }
    if (blob.length <= nonceLength + tagLength) {
      throw const VaultCryptoException('البيانات مش كاملة');
    }
    final n = blob.sublist(0, nonceLength);
    final body = blob.sublist(nonceLength);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(false, AEADParameters(KeyParameter(key), tagLength * 8, n, Uint8List(0)));
    try {
      return cipher.process(body);
    } catch (_) {
      throw const VaultCryptoException('المفتاح غلط أو البيانات اتغيرت');
    }
  }

  /// مفتاح ملف التصدير من كلمة سر المستخدم. مش نفس مفتاح الجهاز.
  static Uint8List deriveKeyFromPassphrase(
    String passphrase,
    Uint8List salt, {
    int iterations = kdfIterations,
  }) {
    final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, iterations, keyLength));
    return derivator.process(Uint8List.fromList(utf8.encode(passphrase)));
  }
}
