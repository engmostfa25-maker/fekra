import 'package:flutter/cupertino.dart';

/// One tool reachable from the companion (one tap in the tools sheet, or one
/// spoken sentence such as "افتح المحفظة").
class CompanionTool {
  final String route;
  final String label;
  final IconData icon;
  final List<String> keywords; // normalized, see [normalizeArabic]
  const CompanionTool(this.route, this.label, this.icon, this.keywords);
}

const List<CompanionTool> kCompanionTools = [
  CompanionTool('/dashboard', 'الرئيسية', CupertinoIcons.square_grid_2x2,
      ['الرئيسيه', 'لوحه التحكم', 'الداشبورد', 'الصفحه الرئيسيه']),
  CompanionTool('/wallet', 'المحفظة والمصروفات', CupertinoIcons.creditcard,
      ['المحفظه', 'المصروفات', 'مصروفاتي', 'الميزانيه', 'الفلوس']),
  CompanionTool('/calendar', 'المواعيد', CupertinoIcons.calendar,
      ['التقويم', 'المواعيد', 'مواعيدي', 'الجدول']),
  CompanionTool('/people', 'الناس والديون', CupertinoIcons.person_2,
      ['الناس', 'الديون', 'الدفتر', 'ديوني']),
  CompanionTool('/goals', 'الأهداف', CupertinoIcons.flag,
      ['الاهداف', 'اهدافي', 'الادخار']),
  CompanionTool('/student-hub', 'المذاكرة', CupertinoIcons.book,
      ['المذاكره', 'الدراسه', 'مركز الطالب', 'الامتحانات']),
  CompanionTool('/skills', 'المهارات', CupertinoIcons.sparkles,
      ['المهارات', 'مهاراتي', 'خطط المهارات']),
  CompanionTool('/settings', 'الإعدادات', CupertinoIcons.settings,
      ['الاعدادات', 'اعداداتي']),
  CompanionTool('/profile', 'حسابي', CupertinoIcons.person_crop_circle,
      ['حسابي', 'البروفايل', 'ملفي', 'الحساب']),
];

const List<String> _openVerbs = [
  'افتح', 'افتحلي', 'وديني', 'روح', 'خدني', 'وريني', 'اعرض', 'اعرضلي',
  'عايز اشوف', 'عاوز اشوف', 'عايزه اشوف', 'اشوف', 'فتح',
];

/// Lowercase, strip diacritics and unify common Arabic letter variants.
String normalizeArabic(String s) {
  var t = s.trim().toLowerCase();
  t = t.replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '');
  t = t
      .replaceAll(RegExp('[\u0623\u0625\u0622]'), '\u0627')
      .replaceAll('\u0629', '\u0647')
      .replaceAll('\u0649', '\u064A');
  t = t.replaceAll(RegExp(r'[^\u0600-\u06FFa-z0-9 ]'), ' ');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Returns the tool the user asked to open ("افتح المحفظة"), or null when the
/// sentence is not a navigation request. A verb is required so that
/// "ضيف ميعاد" or "صرفت 50 على الغدا" are never treated as navigation.
CompanionTool? matchCompanionNav(String text) {
  final t = normalizeArabic(text);
  if (t.isEmpty || t.length > 60) return null;
  final padded = ' $t ';
  final hasVerb = _openVerbs.any((v) => padded.contains(' ${normalizeArabic(v)} ') || t.startsWith('${normalizeArabic(v)} '));
  if (!hasVerb) return null;
  CompanionTool? best;
  var bestLen = 0;
  for (final tool in kCompanionTools) {
    for (final k in tool.keywords) {
      final nk = normalizeArabic(k);
      // allow the Arabic definite/prepositional prefixes ل، ب، و، ف
      final bare = nk.startsWith('ال') ? nk.substring(2) : nk;
      final hit = padded.contains(' $nk ') ||
          padded.contains(' ل$nk ') ||
          padded.contains(' ب$nk ') ||
          padded.contains(' لل$bare ');
      if (hit && nk.length > bestLen) {
        best = tool;
        bestLen = nk.length;
      }
    }
  }
  return best;
}

/// The screen the app opens into after sign-in: the voice companion.
const String kHomeRoute = '/companion';
