
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:fekra/features/ai_companion/services/offline_layer0.dart';
import 'package:fekra/features/ai_router/widgets/voice_text_capture_sheet.dart';

/// كلام محمود الحقيقي (10 ديسمبر 6:50م) — كل تيرن بقى له اختبار.
void main() {
  late AppDatabase db;
  late CommandExecutionRouter router;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    router = CommandExecutionRouter(
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'),
        db: db);
  });
  tearDown(() async => db.close());

  OfflineReply l0(String text) =>
      offlineLayer0(text, <String, dynamic>{'first_name': 'Mahmoud'})!;

  test('A: «عندي حقنه ...» الرد له حاجة حقيقية وراه', () async {
    final hit = l0('عندي حقنه الساعه 12:00 النهارده فكرني بيهم');
    expect(hit.reply.contains('جهزته'), isTrue);
    final r = await router.parseInput(text: hit.actionText, localOnly: true);
    expect(r.events.length, 1);
    expect(r.events.single.title, 'حقنه');
    expect(r.transactions, isEmpty);
  });

  test('A: كلام من غير حاجة تتحفظ مايتوعدش بيه', () async {
    for (final t in ['فكرني بيهم بكرة الساعة 9', 'ذكرني بحاجة بكرة الساعة 7']) {
      final hit = l0(t);
      final r = await router.parseInput(text: hit.actionText, localOnly: true);
      expect(r.hasAnyItems, isFalse, reason: t);
      expect(missingPieceQuestion(hit.actionText).trim().isNotEmpty, isTrue);
    }
  });

  test('C: الساعة ما تتحولش لمصروف', () async {
    final hit = l0('سجل لي النهارده حقنه الساعه 12:00 في شربين');
    expect(hit.reply.contains('12 جنيه'), isFalse);
    final r = await router.parseInput(text: hit.actionText, localOnly: true);
    expect(r.transactions, isEmpty);
    expect(r.events.length, 1);
    expect(r.events.single.title, 'حقنه');

    final a = await router.parseInput(
        text: 'سجل مصروف الساعة 9:30 25 جنيه قهوة', localOnly: true);
    expect(a.transactions.single.amount, 25);
    final b = await router.parseInput(
        text: 'صرفت 30 جنيه الساعة 9', localOnly: true);
    expect(b.transactions.single.amount, 30);
  });

  test('D: وقت مش واضح بيتسأل عنه، والواضح مايتسألش', () async {
    final bare = await router.parseInput(
        text: 'عندي حقنه الساعه 12:00 النهارده', localOnly: true);
    expect(bare.events.single.timeNeedsConfirm, isTrue);
    final clear = await router.parseInput(
        text: 'عندي حقنه بكرة الساعة 5 العصر', localOnly: true);
    expect(clear.events.single.timeNeedsConfirm, isFalse);
    expect(clear.events.single.startTime.hour, 17);
  });

  test('B: «اه ثبته» في المحادثة تفتح نفس شاشة المراجعة', () {
    for (final yes in ['اه ثبته', 'تمام', 'ثبته', 'أيوه', 'ماشي', 'اه']) {
      expect(isConfirmYes(yes), isTrue, reason: yes);
      expect(isConfirmNo(yes), isFalse, reason: yes);
    }
    for (final no in ['لا', 'لأ', 'الغيه', 'سيبه', 'بلاش']) {
      expect(isConfirmNo(no), isTrue, reason: no);
      expect(isConfirmYes(no), isFalse, reason: no);
    }
    for (final other in ['عندي حقنه', 'فكرني بيهم', 'صرفت 40 جنيه', 'الساعة كام؟']) {
      expect(isConfirmYes(other), isFalse, reason: other);
      expect(isConfirmNo(other), isFalse, reason: other);
    }
  });

  test('المكان اللي قاله بيتكتب، والمخترع ممنوع', () async {
    final a = await router.parseInput(
        text: 'سجل لي النهارده حقنه الساعه 12:00 في شربين', localOnly: true);
    expect(a.events.single.instructorOrPlace, 'شربين');
    final b = await router.parseInput(
        text: 'حصة كيمياء في السنتر بكرة الساعة 5', localOnly: true);
    expect(b.events.single.instructorOrPlace, 'السنتر');
    final c = await router.parseInput(
        text: 'عندي موعد بكرة الساعة 5', localOnly: true);
    expect(c.events.single.instructorOrPlace, isNull);
    final d = await router.parseInput(
        text: 'عندي حقنه بكرة الساعة 5 العصر النهارده', localOnly: true);
    expect(d.events.single.instructorOrPlace, isNull);
  });

  test('شاشة المراجعة بتسأل عن الناقص بس', () {
    expect(missingPieceQuestion('عندي حقنه'), contains('الساعة كام'));
    expect(missingPieceQuestion('الساعة 9:00'), contains('لميعاد إيه'));
    expect(missingPieceQuestion('صرفت'), contains('المبلغ كام'));
    expect(missingPieceQuestion('عايز أظبط يومي'), contains('قولي الميعاد'));
  });
}
