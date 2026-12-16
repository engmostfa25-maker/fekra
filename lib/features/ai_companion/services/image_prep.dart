import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// صورة جاهزة للرفع: نفس الشكل اللي السيرفر بيستقبله ({mime, data_base64}).
@immutable
class PreparedImage {
  const PreparedImage({
    required this.mime,
    required this.dataBase64,
    required this.width,
    required this.height,
    required this.bytes,
  });

  final String mime;
  final String dataBase64;
  final int width;
  final int height;

  /// حجم الـbase64 نفسه، للعرض والحد الأقصى.
  final int bytes;

  Map<String, String> toPayload() => {'mime': mime, 'data_base64': dataBase64};
}

/// تصغير صورة قبل الرفع.
///
/// الصورة الكبيرة بتتقرأ وتتصغّر وتتحول JPEG بجودة معقولة، عشان الرفع
/// مايبقاش بطيء والتكلفة تفضل زي ما اتقاست على السيرفر.
class ImagePrep {
  ImagePrep._();

  /// أقصى ضلع بعد التصغير، وأقصى حجم للـbase64 بعد التحويل.
  static const int maxSide = 1024;
  static const int maxBase64Chars = 1500000;

  /// مقاس الهدف مع الحفاظ على النسبة. لو الصورة أصغر، بتفضل زي ما هي.
  static ({int width, int height}) downscaleTarget(int w, int h,
      {int limit = maxSide}) {
    if (w <= 0 || h <= 0) return (width: 0, height: 0);
    final longest = math.max(w, h);
    if (longest <= limit) return (width: w, height: h);
    final scale = limit / longest;
    return (
      width: math.max(1, (w * scale).round()),
      height: math.max(1, (h * scale).round()),
    );
  }

  /// بيفتح المعرض، بيصغّر، وبيرجّع الصورة جاهزة. null لو المستخدم قفل.
  static Future<PreparedImage?> pickFromGallery() async {
    try {
      final picked = await ImagePicker()
          .pickImage(source: ImageSource.gallery, imageQuality: 100);
      if (picked == null) return null;
      final raw = await picked.readAsBytes();
      return prepare(raw);
    } catch (e) {
      debugPrint('ImagePrep.pickFromGallery failed: $e');
      return null;
    }
  }

  /// التحويل نفسه منفصل عن الالتقاط عشان يتختبر من غير معرض.
  static PreparedImage? prepare(Uint8List raw) {
    try {
      final decoded = img.decodeImage(raw);
      if (decoded == null) return null;
      final target = downscaleTarget(decoded.width, decoded.height);
      final resized = (target.width == decoded.width && target.height == decoded.height)
          ? decoded
          : img.copyResize(decoded,
              width: target.width, height: target.height, interpolation: img.Interpolation.average);
      var quality = 82;
      var bytes = img.encodeJpg(resized, quality: quality);
      // لو لسه كبير، بننزل الجودة لحد ما يدخل تحت الحد.
      while (bytes.length > maxBase64Chars * 3 ~/ 4 && quality > 40) {
        quality -= 12;
        bytes = img.encodeJpg(resized, quality: quality);
      }
      final b64 = base64Encode(bytes);
      return PreparedImage(
        mime: 'image/jpeg',
        dataBase64: b64,
        width: resized.width,
        height: resized.height,
        bytes: b64.length,
      );
    } catch (e) {
      debugPrint('ImagePrep.prepare failed: $e');
      return null;
    }
  }

  /// للاختبار من ملف على الجهاز.
  static Future<PreparedImage?> fromFile(File f) async =>
      prepare(await f.readAsBytes());
}
