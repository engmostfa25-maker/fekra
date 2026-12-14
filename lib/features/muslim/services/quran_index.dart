import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../../core/arabic_text.dart';
import '../models/quran_wird_model.dart';

/// آية واحدة من نص المصحف المخزّن مع التطبيق.
class QuranAyah {
  final int surah;
  final int ayah;
  final int page;
  final int juz;
  final String text;

  const QuranAyah({
    required this.surah,
    required this.ayah,
    required this.page,
    required this.juz,
    required this.text,
  });
}

/// الجزء اللي المفروض يتقرا النهاردة: من صفحة لصفحة، مع الآيات بتاعتها.
class QuranPortion {
  final int from;
  final int to;
  final List<QuranAyah> ayahs;
  final String surahLabel;

  const QuranPortion({
    required this.from,
    required this.to,
    required this.ayahs,
    required this.surahLabel,
  });

  int get pageCount => to < from ? 0 : to - from + 1;
  bool get isEmpty => ayahs.isEmpty;
}

/// فهرس المصحف: ٦٢٣٦ آية بصفحاتها وأجزائها، محمّل من الأصل مرة واحدة.
class QuranIndex {
  static const String assetPath = 'assets/quran/quran_pages.json';

  static QuranIndex? _cached;

  final List<QuranAyah> ayahs;
  final List<String> surahNames;
  final Map<int, List<QuranAyah>> _byPage = {};
  final Map<int, int> _firstPageOfJuz = {};
  final Map<int, int> _lastPageOfJuz = {};

  QuranIndex._(this.ayahs, this.surahNames) {
    for (final a in ayahs) {
      (_byPage[a.page] ??= []).add(a);
      final first = _firstPageOfJuz[a.juz];
      if (first == null || a.page < first) _firstPageOfJuz[a.juz] = a.page;
      final last = _lastPageOfJuz[a.juz];
      if (last == null || a.page > last) _lastPageOfJuz[a.juz] = a.page;
    }
  }

  /// بيحمّل النص مرة واحدة ويرجّعه من الكاش بعد كده.
  static Future<QuranIndex> load() async {
    final cached = _cached;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(assetPath);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final surahs = (map['surahs'] as List)
        .map((s) => (s as Map)['name'].toString())
        .toList();
    final ayahs = (map['ayahs'] as List).map((e) {
      final row = e as List;
      return QuranAyah(
        surah: (row[0] as num).toInt(),
        ayah: (row[1] as num).toInt(),
        page: (row[2] as num).toInt(),
        juz: (row[3] as num).toInt(),
        text: cleanQuranText(row[4].toString()),
      );
    }).toList();
    final index = QuranIndex._(ayahs, surahs);
    _cached = index;
    return index;
  }

  /// نفس [load] لكن بيرجّع الكاش فورًا لو موجود، عشان الرسم في الاختبارات.
  static QuranIndex? get cached => _cached;

  String surahName(int number) {
    if (number < 1 || number > surahNames.length) return '';
    return surahNames[number - 1];
  }

  List<QuranAyah> ayahsOfPage(int page) => _byPage[page] ?? const [];

  int juzOfPage(int page) {
    final p = page.clamp(1, QuranWird.totalPages);
    final list = _byPage[p];
    if (list != null && list.isNotEmpty) return list.first.juz;
    return 30;
  }

  int firstPageOfJuz(int juz) => _firstPageOfJuz[juz.clamp(1, 30)] ?? 1;

  int lastPageOfJuz(int juz) => _lastPageOfJuz[juz.clamp(1, 30)] ?? QuranWird.totalPages;

  /// ورد النهاردة حسب الوحدة اللي اختارها.
  QuranPortion portionFor(QuranWird wird) {
    final cursor = wird.cursorPage.clamp(1, QuranWird.finishedCursor);
    if (cursor > QuranWird.totalPages) {
      return const QuranPortion(from: 0, to: 0, ayahs: [], surahLabel: '');
    }
    var from = cursor;
    var to = cursor + wird.dailyAmount - 1;
    if (wird.unit == QuranWird.unitJuz) {
      final juz = juzOfPage(cursor);
      final lastJuz = (juz + wird.dailyAmount - 1).clamp(1, 30);
      final start = firstPageOfJuz(juz);
      from = start > cursor ? start : cursor;
      to = lastPageOfJuz(lastJuz);
    }
    if (to > QuranWird.totalPages) to = QuranWird.totalPages;
    return _portion(from, to);
  }

  QuranPortion kidPortion(KidWird kid) {
    final cursor = kid.cursorPage.clamp(1, QuranWird.finishedCursor);
    if (cursor > QuranWird.totalPages) {
      return const QuranPortion(from: 0, to: 0, ayahs: [], surahLabel: '');
    }
    var to = cursor + kid.pagesPerDay - 1;
    if (to > QuranWird.totalPages) to = QuranWird.totalPages;
    return _portion(cursor, to);
  }

  QuranPortion _portion(int from, int to) {
    final list = <QuranAyah>[];
    for (var p = from; p <= to; p++) {
      list.addAll(ayahsOfPage(p));
    }
    final names = <String>[];
    for (final a in list) {
      final n = surahName(a.surah);
      if (n.isNotEmpty && !names.contains(n)) names.add(n);
    }
    return QuranPortion(
      from: from,
      to: to,
      ayahs: list,
      surahLabel: names.join(' • '),
    );
  }

  /// عدد الصفحات اللي لازم يقراها في اليوم عشان الختمة تخلص في المدة اللي حددها.
  int neededPagesPerDay(QuranWird wird, {DateTime? now}) {
    final left = wird.pagesLeft;
    if (left <= 0) return 0;
    final days = wird.khatmaDays <= 0 ? 1 : wird.khatmaDays;
    return (left / days).ceil();
  }

  /// الختمة هتخلص بعد كام يوم بالمقدار الحالي.
  int daysToFinish(QuranWird wird) {
    final perDay = portionFor(wird).pageCount;
    if (perDay <= 0) return 0;
    return (wird.pagesLeft / perDay).ceil();
  }
}
