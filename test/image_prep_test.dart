import 'dart:convert';
import 'dart:typed_data';

import 'package:fekra/features/ai_companion/services/image_prep.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('بيصغّر الضلع الأطول لـ١٠٢٤ ويحافظ على النسبة', () {
    final t = ImagePrep.downscaleTarget(3000, 2000);
    expect(t.width, 1024);
    expect(t.height, 683);
  });

  test('الصورة الصغيرة بتفضل زي ما هي', () {
    final t = ImagePrep.downscaleTarget(800, 600);
    expect(t.width, 800);
    expect(t.height, 600);
  });

  test('الطولي كمان بيتصغّر على الضلع الأطول', () {
    final t = ImagePrep.downscaleTarget(1000, 4000);
    expect(t.height, 1024);
    expect(t.width, 256);
  });

  test('صورة كبيرة بتطلع JPEG بحجم تحت الحد', () {
    final raw = img.encodePng(img.Image(width: 2400, height: 1600));
    final p = ImagePrep.prepare(Uint8List.fromList(raw));
    expect(p, isNotNull);
    expect(p!.mime, 'image/jpeg');
    expect(p.width, 1024);
    expect(p.height, 683);
    expect(p.bytes, lessThanOrEqualTo(ImagePrep.maxBase64Chars));
    // الـbase64 فعلاً بيتفك لبايتات JPEG.
    final bytes = base64Decode(p.dataBase64);
    expect(bytes.sublist(0, 2), [0xFF, 0xD8]);
    expect(p.toPayload().keys.toSet(), {'mime', 'data_base64'});
  });

  test('ملف مش صورة بيرجع null بدل ما يرمي', () {
    expect(ImagePrep.prepare(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });
}
