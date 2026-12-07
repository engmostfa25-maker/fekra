import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';

/// خطأ في رفع صورة أو ملف البروفايل، برسالة عربية تتعرض للمستخدم.
class ProfileMediaException implements Exception {
  final String message;
  const ProfileMediaException(this.message);
  @override
  String toString() => message;
}

/// رفع صورة البروفايل والـ CV على حساب المستخدم، عشان يرجعوا على أي جهاز.
///
/// الصورة بتتقص مربع من نصها وبتتصغّر 512×512 قبل الرفع، فالملف اللي
/// بيتخزن صغير ومربع زي ما الشاشة بتعرضه.
class ProfileMediaService {
  static const String bucket = 'profile-media';

  final SupabaseClient supabase;
  const ProfileMediaService({required this.supabase});

  Uint8List squareCropJpeg(Uint8List input, {int size = 512, int quality = 88}) {
    final decoded = img.decodeImage(input);
    if (decoded == null) {
      throw const ProfileMediaException('الصورة مش مقروءة، جرّب صورة تانية.');
    }
    final side = decoded.width < decoded.height ? decoded.width : decoded.height;
    final x = (decoded.width - side) ~/ 2;
    final y = (decoded.height - side) ~/ 2;
    final cropped = img.copyCrop(decoded, x: x, y: y, width: side, height: side);
    final resized = img.copyResize(
      cropped,
      width: size,
      height: size,
      interpolation: img.Interpolation.average,
    );
    return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
  }

  /// بيرفع الصورة ويرجع رابط موقّع طويل (سنة). المساحة خاصة، فمسار
  /// /object/public بيرجع Bucket not found، والرابط الموقّع هو اللي بيفتح.
  Future<String> uploadAvatar(Uint8List squareJpeg, {required String userId}) async {
    final path = '$userId/avatar.jpg';
    await _put(path, squareJpeg, 'image/jpeg');
    return avatarUrlFor(userId);
  }

  /// رابط موقّع للصورة صالح سنة. بيتولّد من جديد عند تسجيل الدخول لو
  /// الرابط القديم انتهى أو ضاع.
  Future<String> avatarUrlFor(String userId, {int seconds = 31536000}) async {
    try {
      return await supabase.storage.from(bucket).createSignedUrl('$userId/avatar.jpg', seconds);
    } on StorageException catch (e) {
      throw ProfileMediaException(
        'مش قادر يجيب صورة البروفايل${e.statusCode == null ? '' : ' (${e.statusCode})'}.',
      );
    }
  }

  /// بيرجع مسار الملف في المساحة الخاصة، مش رابط. الـ CV شخصي، فالرابط
  /// بيتولد موقّت وقت الفتح بس ومبيتخزنش.
  Future<String> uploadCv(Uint8List pdfBytes, {required String userId}) async {
    final path = '$userId/cv.pdf';
    await _put(path, pdfBytes, 'application/pdf');
    return path;
  }

  /// رابط موقّت لفتح الـ CV. بيتولد كل مرة، ومبيتحفظش في البروفايل.
  Future<String> signedCvUrl(String path, {int seconds = 300}) async {
    try {
      return await supabase.storage.from(bucket).createSignedUrl(path, seconds);
    } on StorageException catch (e) {
      throw ProfileMediaException(
        'مش قادر يفتح الـ CV دلوقتي${e.statusCode == null ? '' : ' (${e.statusCode})'}.',
      );
    }
  }

  Future<void> _put(String path, Uint8List bytes, String contentType) async {
    try {
      await supabase.storage.from(bucket).uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(upsert: true, contentType: contentType),
          );
    } on StorageException catch (e) {
      throw ProfileMediaException(
        'مش قادر يرفع الملف دلوقتي${e.statusCode == null ? '' : ' (${e.statusCode})'}. '
        'لو المشكلة مستمرة، محتاجين نجهّز مساحة التخزين على السيرفر.',
      );
    }
  }
}
