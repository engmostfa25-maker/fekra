// حمل على الطبقة المحلية بس: صفر نداءات للموديل. الرسائل 200–400 كلمة.
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';

// جُمل فيها نية واحدة واضحة، بنلزّق منها رسالة طويلة.
const _frags = <String>[
  'صرفت 50 جنيه على الفطار النهاردة',
  'وقبضت 2000 من الشغل',
  'وعندي ميعاد مع الدكتور بكرة الساعة 5',
  'وفكرني أدفع الكهربا بعد أسبوع',
  'وخدت من كريم 100 جنيه',
  'وعندي قسط العربية 1200 آخر الشهر',
  'وصرفت 80 مواصلات',
  'وعندي ميعاد يوم 15 الشهر الجاي الساعة 10 الصبح',
  'وفكرني أكلم السباك الأسبوع اللي جاي',
  'واشتريت هدية بـ120 جنيه',
  'وأديت لسارة 200 جنيه',
  'وعندي اجتماع الشهر الجاي الساعة 11',
  'وصرفت 35 على القهوة',
  'وعندي ميعاد مع المهندس بعد بكرة الساعة 3 العصر',
  'وفكرني أروح الجيم بكرة',
];

const _fillers = <String>[
  'يعني بص،',
  'آه صح،',
  'وبعدين،',
  'المهم،',
  'خلاص،',
  'مش عارف بس،',
  'زي ما قلتلك،',
  'على فكرة،',
];

String buildMessage(int targetWords, int seed) {
  final b = StringBuffer();
  var words = 0;
  var i = seed;
  while (words < targetWords) {
    // كل تكرار بمبلغ مختلف، عشان قاعدة «نفس اليوم ونفس المبلغ = عنصر واحد»
    // متخفيضش العدد ونقيس السقف الحقيقي.
    final base = _frags[i % _frags.length];
    final f = base.replaceAllMapped(RegExp(r'\d+'), (m) {
      final v = int.parse(m.group(0)!) + (i ~/ _frags.length) * 7;
      return '$v';
    });
    b.write(i % 3 == 0 ? '${_fillers[i % _fillers.length]} ' : '');
    b.write('$f ');
    words += f.split(' ').length + 1;
    i++;
  }
  return b.toString().trim();
}

void _pct(List<int> xs, String label, StringBuffer out) {
  final s = [...xs]..sort();
  int at(double p) => s[((s.length - 1) * p).round()];
  out.writeln('$label: n=${s.length} p50=${at(0.50)}ms p95=${at(0.95)}ms '
      'p99=${at(0.99)}ms max=${s.last}ms');
}

void main() {
  test('حمل الرسائل الطويلة', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final client = SupabaseClient('https://example.supabase.co', 'anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    final router = CommandExecutionRouter(supabase: client, db: db);
    final now = DateTime.now();
    final out = StringBuffer()
      ..writeln('# حمل الطبقة المحلية — صفر نداءات موديل')
      ..writeln()
      ..writeln('النهارده: ${now.year}-${now.month}-${now.day}')
      ..writeln();

    // 1) الزمن: 400 كلمة × 120 رسالة
    final times400 = <int>[];
    final times200 = <int>[];
    for (var i = 0; i < 120; i++) {
      final m200 = buildMessage(200, i);
      final m400 = buildMessage(400, i + 7);
      var sw = Stopwatch()..start();
      await router.parseInput(
          text: m200, knownPeople: const ['كريم', 'سارة'], localOnly: true);
      times200.add(sw.elapsedMilliseconds);
      sw = Stopwatch()..start();
      await router.parseInput(
          text: m400, knownPeople: const ['كريم', 'سارة'], localOnly: true);
      times400.add(sw.elapsedMilliseconds);
    }
    _pct(times200, '200 كلمة', out);
    _pct(times400, '400 كلمة', out);

    // 2) الجودة مع الطول: عدد العناصر اللي بتطلع لكل طول
    out.writeln();
    out.writeln('## العناصر اللي طلعت مع الطول');
    for (final w in [100, 200, 300, 400, 600, 800]) {
      var ev = 0, tx = 0, debt = 0, replies = 0;
      final diverted = <String>{};
      for (var i = 0; i < 20; i++) {
        final msg = buildMessage(w, i);
        final hit = offlineLayer0(msg, const <String, dynamic>{});
        if (hit != null && hit.actionText.isNotEmpty) replies++;
        if (hit != null && hit.actionText.isEmpty) {
          diverted.add(hit.reply.length > 40 ? hit.reply.substring(0, 40) : hit.reply);
        }
        final r = await router.parseInput(
            text: msg, knownPeople: const ['كريم', 'سارة'], localOnly: true);
        ev += r.events.length;
        tx += r.transactions.length;
        debt += r.debts.length;
      }
      final words = buildMessage(w, 0).split(' ').length;
      out.writeln('$w كلمة (فعلي $words): مواعيد ${ev / 20}/رسالة، '
          'حركات ${tx / 20}/رسالة، ديون ${debt / 20}/رسالة، '
          'تسليم محلي $replies/20'
          '${diverted.isEmpty ? '' : ' — اتحول للموديل: ${diverted.take(2).join(' / ')}'}');
    }

    // 3) أسوأ رسالة واحدة
    var worst = 0;
    var worstWords = 0;
    for (var i = 0; i < 30; i++) {
      final msg = buildMessage(400, i + 100);
      final sw = Stopwatch()..start();
      await router.parseInput(
          text: msg, knownPeople: const ['كريم', 'سارة'], localOnly: true);
      final ms = sw.elapsedMilliseconds;
      if (ms > worst) {
        worst = ms;
        worstWords = msg.split(' ').length;
      }
    }
    out.writeln();
    out.writeln('أسوأ رسالة: ${worst}ms لرسالة $worstWords كلمة');
    File('/tmp/load.md').writeAsStringSync(out.toString());
    // ignore: avoid_print
    print(out.toString());
    await db.close();
  }, timeout: const Timeout(Duration(minutes: 5)));
}
