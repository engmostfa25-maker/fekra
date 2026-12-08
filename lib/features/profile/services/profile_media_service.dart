import 'dart:convert';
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

  /// مسار صورة المستخدم في المساحة الخاصة.
  static String avatarPathFor(String userId) => '$userId/avatar.jpg';

  /// روابط الصورة المولّدة في الجلسة الحالية، عشان الشاشة ما توقّعش
  /// الرابط كل ما تتبني من جديد.
  static final Map<String, String> _avatarCache = {};

  /// بيرفع الصورة وبيرجع **مسارها** مش رابط: الرابط الموقّع بينتهي بعد سنة،
  /// والمسار بيفضل صح على أي جهاز وفي أي وقت.
  Future<String> uploadAvatar(Uint8List squareJpeg, {required String userId}) async {
    final path = avatarPathFor(userId);
    await _put(path, squareJpeg, 'image/jpeg');
    _avatarCache.remove(path);
    return path;
  }

  /// بيحوّل اللي متخزن في البروفايل لحاجة تتعرض: مسار (الطريقة الجديدة)
  /// أو رابط موقّع قديم. الرابط القديم بيتساب زي ما هو طول ما هو صالح،
  /// ولو انتهى بنوقّع مسار الصورة من جديد من غير ما نكتب في صف المستخدم.
  static Future<String?> resolveAvatarUrl(String? stored, {required String userId}) async {
    final v = (stored ?? '').trim();
    if (v.isEmpty) return null;
    final isUrl = v.startsWith('http');
    if (isUrl && !_linkExpired(v)) return v;
    final cached = _avatarCache[v];
    if (cached != null) return cached;
    final path = isUrl ? avatarPathFor(userId) : v;
    try {
      final client = Supabase.instance.client;
      final url = await client.storage.from(bucket).createSignedUrl(path, 31536000);
      _avatarCache[v] = url;
      return url;
    } on StorageException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// بعد قراءة حساب المستخدم عند تسجيل الدخول: نجهّز رابط الصورة بدري،
  /// فأول جهاز جديد بيفتح مايشوفش صورة مكسورة.
  static Future<void> prefetchAvatar(String? stored, {required String userId}) async {
    if ((stored ?? '').trim().isEmpty) return;
    await resolveAvatarUrl(stored, userId: userId);
  }

  /// هل الرابط الموقّع ده انتهى؟ بنقرا exp من غير ما نفكّه بمكتبة.
  static bool _linkExpired(String url) {
    try {
      final token = Uri.parse(url).queryParameters['token'];
      if (token == null) return false;
      final parts = token.split('.');
      if (parts.length < 2) return false;
      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final map = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (map is! Map) return false;
      final exp = map['exp'];
      if (exp is! num) return false;
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000, isUtc: true);
      // هامش يوم: لو قرّب ينتهي بنجدده بدل ما يبان مكسور.
      return DateTime.now().toUtc().isAfter(expiresAt.subtract(const Duration(days: 1)));
    } catch (_) {
      return false;
    }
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
