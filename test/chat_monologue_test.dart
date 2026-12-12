// مسح المونولوج: واحد بيحكي يومه كله في نفس واحد.
//
// كل مونولوج ليه توقعات مكتوبة (مواعيد، فلوس، ديون، أو «يسأل»). النجاح:
// كل اللي قاله اتسجل، ومفيش حاجة اتخترعت، والتصحيح بيغلب اللي قبله.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/core/utils/app_clock.dart';
import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _people = ['أحمد', 'محمود', 'سارة', 'كريم', 'محمد'];

class Mono {
  final String id;
  final String text;

  /// tx:expense:300 | tx:income:2000 | ev:20:0 | ev:17:30:-1 | debt | ask
  final List<String> expect;
  const Mono(this.id, this.text, this.expect);
}

const List<Mono> _monos = [
  Mono('m01', 'يعني بص، النهاردة الصبح صرفت خمسين جنيه على الفطار، وبعدها روحت الشغل، وآه صح فكرني أدفع الكهربا بكرة، وقبضت ألفين من الشغل، وخدت من كريم مية جنيه، وميعاد الدكتور يوم 15 الساعة 6، خلاص كده',
      ['tx:expense:50', 'tx:income:2000', 'debt', 'ev:18:0', 'ev:0:0']),
  Mono('m02', 'بقولك إيه، عندي ميعاد مع الدكتور أحمد بكرة الساعة 8، لأ خلّيها 9، وصرفت 200 على الدوا، ولسه فاضل إيجار الشهر ده ألفين ومية',
      ['ev:21:0', 'tx:expense:200']),
  Mono('m03', 'النهاردة لأ بكرة، ميعاد الحجز بتاع القاعة، الساعة 5 العصر، وبعدها بـ200 لأ خلّيها 300 جنيه عربون، ومش عارف لسه هروح ولا لأ',
      ['ev:17:0', 'tx:expense:300']),
  Mono('m04', 'فكرني... آه فكرني أدفع الكهربا، ويوم الجمعة اللي جاية عندي فرح بنت خالتي الساعة 8 بالليل، وصرفت مية وعشرين جنيه على هدية',
      // تذكير الكهربا (من غير وقت) + الفرح 8 بالليل + الهدية.
      ['ev:0:0', 'ev:20:0', 'tx:expense:120']),
  Mono('m05', 'صرفت تلات تلاف جنيه على الصيانة، وبعدين قلت لنفسي لازم أحوش، وقبضت من الشغل الحر ألفين ومية، وآه عندي اجتماع يوم 20 الصبح بدري الساعة 9، وخدت من محمود خمس مية',
      ['tx:expense:3000', 'tx:income:2100', 'ev:9:0', 'debt']),
  Mono('m06', 'يعني إيه، عندي حقنة كل يوم الساعة 5 العصر، وبدأت من النهاردة، ودفعت للصيدلية 250، وبعد بكرة عندي تحليل الساعة 7 الصبح',
      ['ev:17:0', 'tx:expense:250', 'ev:7:0']),
  Mono('m07', 'بقولك، خدت من كريم 200، لأ مش 200 خلّيها 250، وأديت منه 100 يعني رجعت له جزء، وباقي عليه 150',
      ['debt']),
  Mono('m08', 'صرفت 50 على الغدا، وبعدها صرفت 50 على الغدا، وقولي صرفت كام النهاردة',
      ['tx:expense:50']),
  Mono('m09', 'عندي ميعاد مع الدكتور أحمد قصدي محمد بكرة الساعة 10، وصرفت 30 جنيه مواصلات، وميعاد تاني يوم 25 الساعة 4 العصر',
      ['ev:22:0', 'tx:expense:30', 'ev:16:0']),
  Mono('m10', 'حاجة كده على الساعة كذا، ومش فاكر، خليها بعد الضهر، وممكن أدفع أي حاجة من 100 لـ200',
      ['ask']),
  Mono('m11', 'أنا النهاردة صرفت كتير، ألفين جنيه على الأجهزة، وألف على الأكل، وقبضت 5000 من الشغل، وفاضل معايا كام؟',
      ['tx:expense:2000', 'tx:expense:1000', 'tx:income:5000']),
  Mono('m12', 'عندي مواعيد كتير بكرة، حجز دكتور أسنان الساعة 12 الضهر، وميعاد مع المهندس الساعة 3 العصر، وحصة الإنجليزي الساعة 6 بالليل، وصرفت 80 على البنزين',
      ['ev:12:0', 'ev:15:0', 'ev:18:0', 'tx:expense:80']),
  Mono('m13', 'الغيه، مش هروح للدكتور بكرة، بس لسه عندي الميعاد مع سارة يوم 18 الساعة 5، وخدت منها 300',
      // الدكتور بيتلغي (مش بيتسجل)، وموعد سارة لوحده، و«خدت منها 300» دين.
      ['debt', 'ev:17:0']),
  Mono('m14', 'صرفت خمسة وتلاتين جنيه على القهوة، وتلاتين على الساندوتش، وعشرين على التاكسي، وخمسة عشر على المية، يعني المجموع مية جنيه',
      ['tx:expense:35', 'tx:expense:30', 'tx:expense:20', 'tx:expense:15']),
  Mono('m15', 'فكرني أدفع الكهربا بكرة الصبح بدري، وفكرني أكلم السباك بعد العصر، وفكرني أروح الجيم بالليل متأخر',
      ['ev:0:0', 'ev:15:0', 'ev:0:0']),
  Mono('m16', 'بقولك إيه يا سيدي، أنا من امبارح وأنا بصرف، خمس مية على الحاجة دي، وميتين على الحاجة دي، ومش فاكر الباقي، المهم إن عندي ميعاد يوم 30 الساعة 11 الصبح',
      ['tx:expense:500', 'tx:expense:200', 'ev:11:0']),
  Mono('m17', 'قبضت المرتب 12000، ودفعت الإيجار 3000، والكهربا 250، والمية 80، والغاز 60، وفاضل معايا كام في الشهر؟',
      ['tx:income:12000', 'tx:expense:3000', 'tx:expense:250', 'tx:expense:80', 'tx:expense:60']),
  Mono('m18', 'عندي ميعاد بكرة الساعة 8:00 مع الدكتور، وآه صح خدت من أحمد 200 جنيه، وصرفت 150 على الأدوية، والجمعة الجاية فرح الساعة 9 بالليل',
      ['ev:20:0', 'debt', 'tx:expense:150', 'ev:21:0']),
  Mono('m19', 'يعني أنا مش عارف أقول إيه، كل حاجة بتحصل معايا في نفس الوقت، صرفت 400 على تصليح العربية، وعندي ميعاد يوم 12 الساعة 2 الضهر، وقبضت 700',
      ['tx:expense:400', 'ev:14:0', 'tx:income:700']),
  Mono('m20', 'خلصنا، آخر الشهر عندي إيجار ألفين، وقسط العربية 1200، والتأمين 300، وفكرني بيهم قبل ما ينزلوا بأسبوع',
      // «آخر الشهر» قاله مرة واحدة في أول الكلام، وبيع سري على التلاتة.
      ['cm:2000', 'cm:1200', 'cm:300']),
  Mono('m21', 'آه صح، أنا قلت لك بكرة، لأ بعد بكرة، ميعاد المستشفى الساعة 7 الصبح، وصرفت 60 جنيه مواصلات',
      ['ev:7:0', 'tx:expense:60']),
  Mono('m22', 'عندي ميعاد مع الدكتور محمود بكرة، وميعاد تاني مع الدكتور محمود بكرة كمان، وصرفت 90 على الفطار',
      ['ev:0:0', 'tx:expense:90']),
  Mono('m23', 'بقولك، أنا عايز أحجز قاعة لفرح، مش عارف بكام، وممكن يوم 20 أو 21، المهم قبل آخر الشهر',
      ['ask']),
  Mono('m24', 'صرفت ألفين ومية على السفر، وقبضت 300 دولار من الشغل، وخدت من سارة 500 جنيه، وعندي ميعاد يوم 15 الساعة 10 الصبح',
      ['tx:expense:2100', 'tx:income:300', 'debt', 'ev:10:0']),
  Mono('m25', 'يا سيدي، أنا عندي ميعاد بكرة الساعة 5، وصرفت 200، وبعدين افتكرت إن عندي ميعاد تاني بكرة الساعة 5، وأنا مش عارف أنهي فيهم',
      ['ev:17:0', 'tx:expense:200']),
  Mono('m26', 'أهلاً، أنا عايز أقولك إن النهاردة كان يوم طويل، صرفت على الفطار 25، وعلى الغدا 45، وعلى العشا 60، وقبضت 1000، وفاضل معايا كام النهاردة؟',
      ['tx:expense:25', 'tx:expense:45', 'tx:expense:60', 'tx:income:1000']),
];

FekraState _state() {
  final base = FekraNotifier().state;
  return base.copyWith(
    profile: const UserProfile(
      fullName: 'مصطفى', profession: 'مبرمج', currency: 'ج.م',
      monthlySalary: 12000, salaryDay: 1, isFreelance: false,
      workDays: ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء'],
      workStartHour: 12, workEndHour: 22, targetSkill: 'Flutter',
      vacationStudyMinutes: 90,
    ),
  );
}

/// وقت ثابت للاختبار: 11 ديسمبر 2026، 3 العصر. الاختبار ده بيسأل عن ساعات
/// بتتعلّم من الوقت الحالي («الساعة 8» بقت 8 بالليل)، فلو سيبناها على ساعة
/// الجهاز النتيجة بتتغيّر بعد نص الليل. تثبيتها هنا بيخلّي النتيجة واحدة في
/// أي ساعة يتشغّل فيها الاختبار.
final _fixedNow = DateTime(2026, 12, 11, 15, 0);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => AppClock.freezeAt(_fixedNow));
  tearDown(AppClock.reset);

  test('مونولوجات', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final client = SupabaseClient('https://example.supabase.co', 'anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    final router = CommandExecutionRouter(supabase: client, db: db);
    final state = _state();
    final ctx = buildCompanionContext(state, _fixedNow);
    final out = StringBuffer();
    var passed = 0;

    for (final m in _monos) {
      final hit = offlineLayer0(m.text, ctx);
      final actionText = hit?.actionText ?? '';
      ParsedCommandResponse? r;
      if (actionText.isNotEmpty) {
        r = await router.parseInput(
          text: actionText,
          knownPeople: _people,
          categories: state.settings.categories,
          appState: state,
          localOnly: true,
        );
      }
      final events = r?.events ?? const <ParsedEventItem>[];
      final txs = r?.transactions ?? const <ParsedTransactionItem>[];
      final debts = r?.debts ?? const [];
      // سؤال محتاج إجابة: إما رد استفهامي، أو الكلام راح للسؤال أصلاً.
      final isAsk = (r?.isQuerySummary ?? false) ||
          (r?.replyMessage?.contains('؟') ?? false) ||
          (hit != null && actionText.isEmpty);

      final misses = <String>[];
      final usedEv = <int>{}, usedTx = <int>{};
      var usedDebt = false;
      for (final e in m.expect) {
        if (e == 'ask') {
          if (!isAsk) misses.add('مطلوب سؤال، مفيش');
          continue;
        }
        if (e == 'debt') {
          if (debts.isEmpty || usedDebt) {
            misses.add('دين');
          } else {
            usedDebt = true;
          }
          continue;
        }
        if (e.startsWith('tx:')) {
          final parts = e.split(':');
          final type = parts[1] == 'income' ? 'income' : 'expense';
          final amt = double.parse(parts[2]);
          var ok = false;
          for (var i = 0; i < txs.length; i++) {
            if (usedTx.contains(i)) continue;
            if (txs[i].type == type && (txs[i].amount - amt).abs() < 0.01) {
              usedTx.add(i);
              ok = true;
              break;
            }
          }
          if (!ok) misses.add('فلوس $type $amt');
          continue;
        }
        if (e.startsWith('ev:')) {
          final parts = e.split(':');
          final h = int.parse(parts[1]);
          final mm = int.parse(parts[2]);
          var ok = false;
          for (var i = 0; i < events.length; i++) {
            if (usedEv.contains(i)) continue;
            if (events[i].startTime.hour == h &&
                events[i].startTime.minute == mm) {
              usedEv.add(i);
              ok = true;
              break;
            }
          }
          if (!ok) misses.add('ميعاد $h:$mm');
        }
      }
      final extraTx = txs.length - usedTx.length;
      final extraEv = events.length - usedEv.length;
      final extraDebt = debts.isEmpty ? 0 : (usedDebt ? 0 : 1);
      final ok = misses.isEmpty && extraTx == 0 && extraEv == 0 && extraDebt == 0;
      if (ok) passed++;

      out.writeln('### ${m.id} ${ok ? 'PASS' : 'FAIL'}');
      out.writeln('«${m.text}»');
      out.writeln('actionText: «$actionText»${hit == null ? ' (layer0: مفيش)' : ''}');
      out.writeln('مواعيد: ${events.map((e) => '${e.startTime.day}/${e.startTime.month} ${e.startTime.hour}:${e.startTime.minute.toString().padLeft(2, '0')} «${e.title}»${e.timeNeedsConfirm ? '[؟]' : ''}').join(' | ')}');
      out.writeln('فلوس: ${txs.map((t) => '${t.type} ${t.amount} ${t.currency}').join(' | ')}');
      out.writeln('ديون: ${debts.length}');
      if (misses.isNotEmpty) out.writeln('ناقص: ${misses.join('، ')}');
      if (extraEv > 0) out.writeln('زيادة مواعيد: $extraEv');
      if (extraTx > 0) out.writeln('زيادة فلوس: $extraTx');
      out.writeln('');
    }

    final head = '# مونولوجات\n\nمونولوجات: ${_monos.length} | نجح: $passed | فشل: ${_monos.length - passed}\n\n';
    File('/tmp/mono.md').writeAsStringSync(head + out.toString());
    // ignore: avoid_print
    print('monologues: ${_monos.length}, passed: $passed');
  });
}
