// محور التواريخ: كل ميعاد وكل حركة لازم يطلعوا في اليوم الصح، والملخص
// بيتكتب في /tmp/dates.md عشان أقرأ اليوم اللي طلع لكل عنصر.
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/core/utils/app_clock.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';

/// وقت ثابت للاختبار: 11 ديسمبر 2026، 3 العصر — نفس توقيت كتابة التوقعات.
final _fixedNow = DateTime(2026, 12, 11, 15, 0);

class _M {
  final String id, text;
  final List<String> expect;
  const _M(this.id, this.text, this.expect);
}

// توكنات: ev:<يوم>:<ساعة>  |  tx:<نوع>:<مبلغ>:<يوم>
// الأيام: today, +1, +2, +3, +7, +14, +1m, eom, eom+1, fom, n5, n15, n25,
//         sat (السبت الجاي), thu (الخميس الجاي)
DateTime _day(String d, DateTime now) {
  final t = DateTime(now.year, now.month, now.day);
  int lastOf(int m) => DateTime(now.year, m + 1, 0).day;
  switch (d) {
    case 'today':
      return t;
    case '+1':
      return t.add(const Duration(days: 1));
    case '+2':
      return t.add(const Duration(days: 2));
    case '+3':
      return t.add(const Duration(days: 3));
    case '+7':
      return t.add(const Duration(days: 7));
    case '+14':
      return t.add(const Duration(days: 14));
    case '+1m':
      return DateTime(now.year, now.month + 1, now.day);
    case 'eom':
      return DateTime(now.year, now.month, lastOf(now.month));
    case 'eom+1':
      return DateTime(now.year, now.month + 1, lastOf(now.month + 1));
    case 'fom':
      return DateTime(now.year, now.month + 1, 1);
    case 'n5':
      return DateTime(now.year, now.month + 1, 5);
    case 'n15':
      return DateTime(now.year, now.month + 1, 15);
    case 'n25':
      return DateTime(now.year, now.month + 1, 25);
    case 'd25':
      return DateTime(now.year, now.month, 25);
    case 'd18':
      return DateTime(now.year, now.month, 18);
    case 'sat':
      var diff = (DateTime.saturday - now.weekday) % 7;
      if (diff <= 0) diff += 7;
      return t.add(Duration(days: diff));
    case 'thu':
      var diff = (DateTime.thursday - now.weekday) % 7;
      if (diff <= 0) diff += 7;
      return t.add(Duration(days: diff));
  }
  throw 'unknown day $d';
}

String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

const _monos = <_M>[
  _M('d01',
      'بص يا سيدي، عندي ميعاد مع الدكتور بكرة الساعة 5، وصرفت 200 على الدوا النهاردة، وفكرني أدفع الكهربا بعد أسبوع، وفي آخر الشهر عندي قسط العربية 1200، وأول الشهر الجاي لازم أسدد التأمين 300',
      ['ev:+1:17', 'tx:expense:200:today', 'ev:+7:0', 'cm:1200:31', 'cm:300:1']),
  _M('d02',
      'عندي ميعاد يوم 15 الشهر الجاي الساعة 10 الصبح، وميعاد تاني يوم 5 الشهر الجاي الساعة 3 العصر',
      ['ev:n15:10', 'ev:n5:15']),
  _M('d03',
      'فكرني أروح الجيم بعد أسبوع، وفكرني أكلم السباك الأسبوع اللي جاي',
      ['ev:+7:0', 'ev:+7:0']),
  _M('d04',
      'عندي اجتماع الشهر الجاي الساعة 11، وميعاد مع المهندس بعد شهر الساعة 4 العصر',
      ['ev:+1m:23', 'ev:+1m:16']),
  _M('d05',
      'عندي ميعاد الخميس اللي جاي الساعة 6 بالليل، وصرفت 80 مواصلات النهاردة',
      ['ev:thu:18', 'tx:expense:80:today']),
  _M('d06',
      'ميعاد مع الدكتور بعد بكرة الساعة 9 الصبح، وميعاد تاني بكرة الساعة 9 الصبح',
      ['ev:+2:9', 'ev:+1:9']),
  _M('d07',
      'احجزلي قاعة يوم 18/12 الساعة 7 بالليل، والعربون 500 جنيه دفعته النهاردة',
      ['ev:d18:19', 'tx:expense:500:today']),
  _M('d08',
      'صرفت 300 النهاردة على الأكل، وصرفت 300 بكرة على العزومة',
      ['tx:expense:300:today', 'tx:expense:300:+1']),
  _M('d09',
      'دفعت النهاردة 300، ودفعت النهاردة 300',
      ['tx:expense:300:today']),
  _M('d10',
      'عندي ميعاد يوم 15 الشهر الجاي، وميعاد يوم 15 الشهر الجاي الساعة 5',
      ['ev:n15:0', 'ev:n15:17']),
  _M('d11',
      'فكرني أدفع الكهربا النهاردة، وفكرني أدفع التأمين الشهر الجاي',
      ['ev:today:0', 'ev:+1m:0']),
  _M('d12',
      'عندي ميعاد آخر الشهر الجاي الساعة 12 الضهر',
      ['ev:eom+1:12']),
  _M('d13',
      'ميعاد أول الشهر الجاي الساعة 9 الصبح، وميعاد آخر الشهر الساعة 8 بالليل',
      ['ev:fom:9', 'ev:eom:20']),
  _M('d14',
      'عندي ميعاد يوم 25 الشهر ده الساعة 2 العصر، وعندي ميعاد يوم 1 الساعة 10 الصبح',
      ['ev:d25:14', 'ev:fom:10']),
  _M('d15',
      'فكرني أكلم المدير بعد أسبوعين، وفكرني أروح البنك بعد 3 أيام',
      ['ev:+14:0', 'ev:+3:0']),
  _M('d16',
      'عندي ميعاد السبت اللي جاي الساعة 11 الصبح، وصرفت 150 على البنزين النهاردة',
      ['ev:sat:11', 'tx:expense:150:today']),
  _M('d17',
      'عندي ميعاد بكرة الساعة 5، وقسط الشهر الجاي 800، وفكرني أدفعه قبلها بأسبوع',
      ['ev:+1:17', 'cm:800:11']),
  _M('d18',
      'خدت من كريم 500 النهاردة، وخدت من كريم 500 الشهر الجاي مش النهاردة',
      ['debt:borrowed_from_them:500', 'debt:borrowed_from_them:500']),
  _M('d19',
      'صرفت 100 النهاردة، وصرفت 100 النهاردة، وصرفت 100 بكرة',
      ['tx:expense:100:today', 'tx:expense:100:+1']),
  _M('d20',
      'عندي ميعاد الشهر الجاي الساعة 5، وميعاد الشهر الجاي الساعة 5',
      ['ev:+1m:17']),
  _M('d21',
      'فكرني أدفع الإيجار آخر الشهر، وفكرني أدفع النت أول الشهر الجاي',
      ['ev:eom:0', 'ev:fom:0']),
  _M('d22',
      'عندي ميعاد يوم 15 الشهر الجاي الساعة 10، وصرفت 400 على السفر النهاردة، وقبضت 2000 النهاردة',
      ['ev:n15:22', 'tx:expense:400:today', 'tx:income:2000:today']),
  _M('d23',
      'ميعاد مع الدكتور بكرة الساعة 8 بالليل، وفكرني أدفع الكهربا بكرة الصبح',
      ['ev:+1:20', 'ev:+1:0']),
  _M('d24',
      'آخر الشهر الجاي عندي تجديد الرخصة، وفكرني قبلها بأسبوع',
      ['ev:eom+1:0', 'rem:10080']),
  _M('d25',
      'عندي ميعاد يوم 5 الشهر الجاي، وصرفت 250 النهاردة على الهدوم',
      ['ev:n5:0', 'tx:expense:250:today']),
  _M('d26',
      'بكرة عندي ميعاد الساعة 4، وبعد أسبوع عندي ميعاد الساعة 4، والشهر الجاي عندي ميعاد الساعة 4',
      ['ev:+1:16', 'ev:+7:16', 'ev:+1m:16']),
];

void main() {
  setUp(() => AppClock.freezeAt(_fixedNow));
  tearDown(AppClock.reset);
  test('تواريخ', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final client = SupabaseClient('https://example.supabase.co', 'anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    final router = CommandExecutionRouter(supabase: client, db: db);
    final now = _fixedNow;
    final out = StringBuffer()
      ..writeln('# تواريخ')
      ..writeln()
      ..writeln('النهارده: ${_key(now)}')
      ..writeln();
    var passed = 0;
    for (final m in _monos) {
      final r = await router.parseInput(
        text: m.text,
        knownPeople: const ['كريم'],
        categories: const ['مصروف', 'دخل', 'فطار', 'مواصلات', 'بنزين'],
        localOnly: true,
      );
      final evUsed = <String>[];
      var remUsed = 0;
      final txUsed = <String>[];
      final misses = <String>[];
      for (final e in m.expect) {
        if (e.startsWith('ev:')) {
          final p = e.split(':');
          final want = _day(p[1], now);
          final hour = int.parse(p[2]);
          final hit = r.events.any((x) =>
              _key(x.startTime) == _key(want) && x.startTime.hour == hour);
          if (hit) {
            evUsed.add(e);
          } else {
            misses.add(e);
          }
        } else if (e.startsWith('cm:')) {
          final p = e.split(':');
          final hit = r.commitments.any((x) =>
              x.monthlyAmount == double.parse(p[1]) &&
              x.dueDay == int.parse(p[2]));
          if (hit) {
            txUsed.add(e);
          } else {
            misses.add(e);
          }
        } else if (e.startsWith('rem:')) {
          // rem:<دقايق قبل الميعاد>
          final mins = int.parse(e.split(':')[1]);
          final hit =
              r.events.any((x) => x.reminderOffsetsMinutes.contains(mins));
          if (hit) {
            remUsed++;
          } else {
            misses.add(e);
          }
        } else if (e.startsWith('debt:')) {
          final p = e.split(':');
          final hit = r.debts.any((x) =>
              x.direction == p[1] && x.amount == double.parse(p[2]));
          if (hit) {
            txUsed.add(e);
          } else {
            misses.add(e);
          }
        } else if (e.startsWith('tx:')) {
          final p = e.split(':');
          final want = _day(p[3], now);
          final hit = r.transactions.any((x) =>
              x.type == p[1] &&
              x.amount == double.parse(p[2]) &&
              _key(x.transactionDate) == _key(want));
          if (hit) {
            txUsed.add(e);
          } else {
            misses.add(e);
          }
        }
      }
      final ok = misses.isEmpty &&
          r.events.length == evUsed.length &&
          r.transactions.length + r.debts.length + r.commitments.length ==
              txUsed.length &&
          remUsed == (m.expect.where((e) => e.startsWith('rem:')).length);
      if (ok) passed++;
      out.writeln('### ${m.id} ${ok ? 'PASS' : 'FAIL'}');
      out.writeln('«${m.text}»');
      out.writeln('المتوقع: ${m.expect.join(' | ')}');
      final got = <String>[
        for (final x in r.events)
          'ev:${_key(x.startTime)} ${x.startTime.hour}:${x.startTime.minute} «${x.title}»',
        for (final x in r.transactions)
          'tx:${x.type} ${x.amount} ${_key(x.transactionDate)}',
        for (final x in r.debts)
          'debt:${x.direction} ${x.amount} ${x.personName}',
        for (final x in r.commitments)
          'cm:${x.monthlyAmount} due=${x.dueDay} «${x.title}»',
      ];
      out.writeln('اللي طلع: ${got.join(' | ')}');
      if (misses.isNotEmpty) out.writeln('ناقص: ${misses.join('، ')}');
      if (r.events.length != evUsed.length) {
        out.writeln('زيادة مواعيد: ${r.events.length - evUsed.length}');
      }
      if (r.transactions.length != txUsed.length) {
        out.writeln('زيادة فلوس: ${r.transactions.length - txUsed.length}');
      }
      out.writeln();
    }
    File('/tmp/dates.md').writeAsStringSync(out.toString());
    // ignore: avoid_print
    print('dates: ${_monos.length}, passed: $passed');
    await db.close();
  });
}
