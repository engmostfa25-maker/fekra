// مسح شامل لمحادثة ميرا: جمل حقيقية زي ما الناس بتكتب وبتتكلم.
//
// مش اختبار بيفشل: بيطبع تقرير. الهدف إنه يقول بالظبط المحلل طلّع إيه
// والمحادثة هترد بإيه، عشان الأخطاء تتجمع بالسبب مش بالجملة.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_companion/services/companion_context.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:fekra/features/ai_router/widgets/voice_text_capture_sheet.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _people = ['أحمد', 'محمود', 'سارة', 'كريم'];

FekraState _state() {
  final base = FekraNotifier().state;
  return base.copyWith(
    profile: const UserProfile(
      fullName: 'مصطفى',
      profession: 'مبرمج',
      currency: 'ج.م',
      monthlySalary: 12000,
      salaryDay: 1,
      isFreelance: false,
      workDays: ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء'],
      workStartHour: 12,
      workEndHour: 22,
      targetSkill: 'Flutter',
      vacationStudyMinutes: 90,
    ),
  );
}

String _dayName(DateTime d) {
  const names = ['اثنين', 'ثلاثاء', 'أربع', 'خميس', 'جمعة', 'سبت', 'أحد'];
  return names[d.weekday - 1];
}

String _eventLine(ParsedEventItem e) {
  final b = StringBuffer();
  b.write('«${e.title}» ');
  b.write('${_dayName(e.startTime)} ${e.startTime.day}/${e.startTime.month} '
      '${e.startTime.hour}:${e.startTime.minute.toString().padLeft(2, '0')}');
  if (e.timeNeedsConfirm) b.write(' [الوقت مش محدد]');
  if (e.durationNeedsConfirm) b.write(' [المدة مش محددة]');
  final rule = e.recurrenceRule;
  if (rule != null && rule.isNotEmpty) b.write(' [يتكرر: $rule]');
  if (e.instructorOrPlace != null && e.instructorOrPlace!.isNotEmpty) {
    b.write(' [مكان: ${e.instructorOrPlace}]');
  }
  return b.toString();
}

String _txnLine(ParsedTransactionItem t) {
  final b = StringBuffer();
  b.write('${t.type} ${t.amount} ${t.currency} «${t.category}»');
  if (t.note.isNotEmpty) b.write(' (${t.note})');
  b.write(' ${t.transactionDate.day}/${t.transactionDate.month}');
  if (t.amountNeedsConfirm) b.write(' [المبلغ مش محدد]');
  if (t.dateNeedsConfirm) b.write(' [اليوم مش محدد]');
  return b.toString();
}

// كل جملة: العائلة، النص، وإيه اللي المفروض يحصل (للقراءة بس).
const List<List<String>> _cases = [
  // ---------- 1) مواعيد: وقت ويوم ----------
  ['موعد', 'عندي ميعاد بكرة الساعة 8', 'ميعاد بكرة 8'],
  ['موعد', 'عندي ميعاد بكره الساعه ٨', 'نفس الحاجة بأرقام عربية'],
  ['موعد', 'ميعاد النهاردة 5 العصر', 'النهاردة 17:00'],
  ['موعد', 'عندي موعد يوم 15', 'يوم 15 من الشهر'],
  ['موعد', 'ميعاد الجمعة الجاية', 'الجمعة الجاية'],
  ['موعد', 'فكرني بعد ساعتين', 'بعد ساعتين من دلوقتي'],
  ['موعد', 'عندي ميعاد الساعة 12 بالليل', 'منتصف الليل'],
  ['موعد', 'ميعاد نص الليل', 'منتصف الليل'],
  ['موعد', 'ميعاد 7 ونص', '7:30'],
  ['موعد', 'ميعاد 17:30', '17:30'],
  ['موعد', 'ميعاد العصر', 'بعد الضهر، الوقت مش محدد'],
  ['موعد', 'ميعاد الفجر', 'الفجر'],
  ['موعد', 'ميعاد بعد الضهر', 'بعد الضهر'],
  ['موعد', 'عندي دكتور بكرة', 'يوم من غير وقت'],
  ['موعد', 'عندي دكتور', 'لا يوم ولا وقت'],
  ['موعد', 'ميعاد بكرة', 'يوم من غير وقت'],
  ['موعد', 'ميعاد الساعة 5', 'وقت من غير يوم'],
  ['موعد', 'حجز دكتور أسنان بكرة الساعة 6', 'حجز'],
  ['موعد', 'فكرني أدفع الكهربا بكرة', 'تذكير'],
  ['موعد', 'عندي حقنة كل يوم الساعة 5 العصر', 'تكرار يومي'],
  ['موعد', 'ميعاد يوم 15 كل شهر الساعة 10', 'تكرار شهري'],
  ['موعد', 'اجتماع الشغل السبت الجاي 10 الصبح', 'اجتماع'],
  ['موعد', 'امتحان يوم 20 الساعة 9 الصبح', 'امتحان'],
  ['موعد', 'عندي مشوار بكرة الصبح', 'الصبح'],
  ['موعد', 'ميعاد مع الدكتور الساعة 8:00 بكره', 'نفس الأول بترتيب مختلف'],

  // ---------- 2) فلوس: دخل ومصروف ----------
  ['فلوس', 'صرفت 50 جنيه على الغدا', 'مصروف 50'],
  ['فلوس', 'صرفت ٥٠ جنيه على الغدا', 'نفس الحاجة بأرقام عربية'],
  ['فلوس', 'قبضت 3000', 'دخل 3000'],
  ['فلوس', 'دخل 200 دولار', 'دخل 200 دولار'],
  ['فلوس', 'دفعت ألف ومية', 'مصروف 1100'],
  ['فلوس', '50', 'رقم لوحده: مصروف 50'],
  ['فلوس', 'خدت من أحمد 200', 'دين'],
  ['فلوس', 'رجعت 75 ريال', 'دخل 75 ريال'],
  ['فلوس', 'صرفت 12.5 جنيه على المية', 'عشري'],
  ['فلوس', 'دفعت ٥٠٠ جنيه إيجار', 'إيجار'],
  ['فلوس', 'اشتريت أكل بـ 120 جنيه', 'مصروف'],
  ['فلوس', 'قبضت المرتب 12000', 'دخل'],
  ['فلوس', 'صرفت 2000 على هدوم', 'مصروف'],
  ['فلوس', 'خدت 500 من كريم', 'دين'],
  ['فلوس', 'أديت أحمد 300', 'دين'],
  ['فلوس', 'دفعت الكهربا 250', 'مصروف'],
  ['فلوس', 'دخل 1500 من الشغل الحر', 'دخل'],
  ['فلوس', 'صرفت 30 جنيه مواصلات', 'مصروف'],

  // ---------- 3) التعارض بين الوقت والفلوس ----------
  ['تعارض', 'الساعة 5', 'وقت مش فلوس'],
  ['تعارض', '5 جنيه', 'فلوس مش وقت'],
  ['تعارض', 'ميعاد الساعة 5 بـ 200 جنيه', 'ميعاد + مصروف'],
  ['تعارض', 'صرفت 200 الساعة 5', 'مصروف + وقت'],
  ['تعارض', 'دفعت 15 يوم 15', 'مبلغ ويوم'],
  ['تعارض', 'ميعاد 12 بـ 12 جنيه', 'رقم في الاتنين'],
  ['تعارض', 'صرفت 1200', 'مبلغ كبير'],
  ['تعارض', 'حجزت بـ 300 بكرة', 'حجز + مبلغ'],
  ['تعارض', 'دخل 2000 يوم 1', 'دخل + يوم'],
  ['تعارض', 'ميعاد 8 ونص بـ 80', 'وقت + مبلغ'],

  // ---------- 4) أسئلة وخلط وتصحيح وكلام عادي ----------
  ['سؤال', 'صرفت كام النهاردة؟', 'سؤال عن الداتا'],
  ['سؤال', 'عندي إيه بكرة؟', 'سؤال عن المواعيد'],
  ['سؤال', 'فاضل كام في الشهر؟', 'سؤال ميزانية'],
  ['سؤال', 'مين مديونلي؟', 'سؤال ديون'],
  ['سؤال', 'مصاريفي الشهر ده كام؟', 'سؤال'],
  ['خلط', 'فكرني أدفع الكهربا بكرة واصرف 200 النهاردة', 'أمرين'],
  ['خلط', 'عندي ميعاد بكرة 8 وصرفت 100 على البنزين', 'موعد + مصروف'],
  ['خلط', 'قبضت 3000 وحجزت دكتور بكرة', 'دخل + موعد'],
  ['تصحيح', 'لأ مش بكرة، الجمعة', 'تصحيح يوم'],
  ['تصحيح', 'لأ 200 مش 300', 'تصحيح مبلغ'],
  ['تصحيح', 'خليها الساعة 6', 'تصحيح وقت'],
  ['كلام', 'إزيك', 'كلام عادي'],
  ['كلام', 'صباح الخير', 'كلام عادي'],
  ['كلام', 'تعبان شوية النهاردة', 'كلام عادي'],
  ['كلام', 'شكرا', 'كلام عادي'],
  ['كلام', 'مش عارف أعمل إيه', 'كلام عادي'],
  ['كلام', 'الجو حر النهاردة', 'كلام عادي'],
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('مسح المحادثة', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final client = SupabaseClient('https://example.supabase.co', 'anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    final router = CommandExecutionRouter(supabase: client, db: db);
    final state = _state();
    final ctx = buildCompanionContext(state, DateTime.now());
    final out = StringBuffer();
    var hits = 0, misses = 0, items = 0;

    for (var i = 0; i < _cases.length; i++) {
      final family = _cases[i][0];
      final said = _cases[i][1];
      final expect = _cases[i][2];
      final hit = offlineLayer0(said, ctx);
      out.writeln('### ${i + 1}. [$family] «$said»');
      out.writeln('المتوقع: $expect');
      if (hit == null) {
        misses++;
        out.writeln('layer0: مفيش — بتروح للموديل');
        out.writeln('');
        continue;
      }
      hits++;
      var reply = hit.reply;
      var actionText = hit.actionText;
      ParsedCommandResponse? r;
      if (actionText.isNotEmpty) {
        r = await router.parseInput(
          text: actionText,
          knownPeople: _people,
          categories: state.settings.categories,
          appState: state,
          localOnly: true,
        );
        final hasItems = r.hasAnyItems ||
            r.skillPlanRequest != null ||
            r.isQuerySummary ||
            r.hasReply;
        if (!hasItems) {
          reply = missingPieceQuestion(actionText);
          actionText = '';
        }
      }
      out.writeln('layer0 رد: «$reply»');
      if (actionText.isNotEmpty) {
        out.writeln('actionText: «$actionText»');
      }
      if (r != null) {
        if (r.events.isNotEmpty) {
          items += r.events.length;
          out.writeln('مواعيد: ${r.events.map(_eventLine).join(' | ')}');
        }
        if (r.transactions.isNotEmpty) {
          items += r.transactions.length;
          out.writeln('فلوس: ${r.transactions.map(_txnLine).join(' | ')}');
        }
        if (r.debts.isNotEmpty) {
          items += r.debts.length;
          out.writeln('ديون: ${r.debts.length}');
        }
        if (r.commitments.isNotEmpty) out.writeln('التزامات: ${r.commitments.length}');
        if (r.projects.isNotEmpty) out.writeln('مشاريع: ${r.projects.length}');
        if (r.skillPlanRequest != null) out.writeln('خطة مهارة');
        if (r.isQuerySummary) out.writeln('سؤال داتا: ${r.queryScope}');
        if (r.replyMessage != null && r.replyMessage!.trim().isNotEmpty) {
          out.writeln('رد داخلي: «${r.replyMessage}»');
        }
        if (!r.hasAnyItems && r.skillPlanRequest == null && !r.isQuerySummary && !r.hasReply) {
          out.writeln('**مفيش أي حاجة اتطلعت**');
        }
      }
      out.writeln('');
    }

    final head = StringBuffer()
      ..writeln('# مسح محادثة ميرا')
      ..writeln()
      ..writeln('جمل: ${_cases.length} | layer0 رد على: $hits | راح للموديل: $misses | عناصر اتطلعت: $items')
      ..writeln();
    File('/tmp/sweep.md').writeAsStringSync(head.toString() + out.toString());
    // ignore: avoid_print
    print('sweep written: ${_cases.length} sentences, $hits handled, $misses to model');
  });
}
