import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// رقم خدمة العملاء. مكان واحد بس في التطبيق: غيّر الرقم من هنا.
/// مكتوب من غير علامة + لأن رابط wa.me بياخد الأرقام لوحدها.
const String kSupportWhatsAppNumber = '201025490330';

/// نص الرسالة اللي بتتفتح جاهزة، عشان اللي بيرد يعرف مين بيكلمه ومن أي
/// إصدار وعلى أي نظام، بدل ما يسأل تاني.
Future<String> supportPrefilledMessage() async {
  var version = '0.1.1';
  try {
    final info = await PackageInfo.fromPlatform();
    version = info.version;
  } catch (_) {
    // في الاختبارات أو على بيئة مش متظبطة، بنكمل بالإصدار المكتوب فوق.
  }
  final platform = switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'iOS',
    TargetPlatform.android => 'Android',
    TargetPlatform.macOS => 'macOS',
    TargetPlatform.windows => 'Windows',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.fuchsia => 'Fuchsia',
  };
  return 'أهلاً، محتاج مساعدة في تطبيق فكرة.\n'
      'الإصدار: $version\n'
      'النظام: $platform';
}

/// بيفتح واتساب على محادثة خدمة العملاء بالرسالة الجاهزة.
Future<bool> openSupportWhatsApp() async {
  final text = Uri.encodeComponent(await supportPrefilledMessage());
  final uri = Uri.parse('https://wa.me/$kSupportWhatsAppNumber?text=$text');
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
