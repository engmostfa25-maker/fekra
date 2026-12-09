import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/services/command_execution_router.dart';
import 'package:fekra/features/ai_router/services/local_context_builder.dart';
import 'package:fekra/features/ai_router/widgets/voice_text_capture_sheet.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:fekra/screens/settings.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('ar', null);

    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channelName in [
      'com.llfbandit.record/messages',
      'flutter_tts',
      'plugin.csdcorp.com/speech_to_text',
      'com.fekra.app/mic_permission',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(channelName), (call) async {
        if (call.method == 'hasPermission') return false;
        if (call.method == 'isRecording') return false;
        return null;
      });
    }

    try {
      await Supabase.initialize(
        url: 'https://sewwvdpvpmhigswidyla.supabase.co',
        anonKey: 'sb_publishable_-vu2I635fIfrGSPzQqzsxw_kJ4EDXDv',
      );
    } catch (_) {}
  });

  group('Conversational Wake & Query Responses ("هي فكرة...")', () {
    late AppDatabase db;
    late CommandExecutionRouter router;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      router = CommandExecutionRouter(
        supabase: Supabase.instance.client,
        db: db,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('Wake phrase before action command still routes to Action Intent', () async {
      final res = await router.parseOfflineWithDb(
        'هي فكرة عندي درس فيزياء بكرة الساعة 5',
      );

      expect(res.intentType, equals('general_command'));
      expect(res.isQuerySummary, isFalse);
      expect(res.events, hasLength(1));
      expect(res.events.first.title, contains('فيزياء'));
    });

    test('Empty DB query_summary never hallucinates events or amounts', () async {
      final scheduleRes = await router.parseOfflineWithDb('هي فكرة هو أنا النهاردة عندي إيه؟');
      expect(scheduleRes.isQuerySummary, isTrue);
      expect(scheduleRes.queryScope, equals('today'));
      expect(scheduleRes.events, isEmpty);
      expect(scheduleRes.transactions, isEmpty);
      expect(scheduleRes.debts, isEmpty);
      expect(scheduleRes.replyMessage, contains('معندكش مواعيد'));

      final debtRes = await router.parseOfflineWithDb('مين ليه فلوس عندي؟');
      expect(debtRes.isQuerySummary, isTrue);
      expect(debtRes.queryScope, equals('debts'));
      expect(debtRes.replyMessage, contains('مفيش'));
    });

    test('Injects real Drift events, transactions, debts, and skills accurately', () async {
      final now = DateTime.now();
      final todayAt5 = DateTime(now.year, now.month, now.day, 17, 0);

      await db.into(db.eventsTable).insert(
            EventsTableCompanion.insert(
              id: 'ev_1',
              title: 'محاضرة ذكاء اصطناعي',
              category: 'class_lesson',
              startTime: todayAt5,
              endTime: todayAt5.add(const Duration(hours: 1)),
            ),
          );

      await db.into(db.transactionsTable).insert(
            TransactionsTableCompanion.insert(
              id: 'tx_1',
              type: 'expense',
              amount: 175.0,
              category: 'مواصلات',
              note: const Value('أوبر'),
              transactionDate: Value(now),
            ),
          );

      await db.into(db.peopleTable).insert(
            PeopleTableCompanion.insert(
              id: 'p_1',
              fullName: 'كريم',
              phone: const Value('01099999999'),
              netBalance: const Value(-350.0), // user owes Karim 350
            ),
          );

      await db.into(db.debtRecordsTable).insert(
            DebtRecordsTableCompanion.insert(
              id: 'd_1',
              personId: 'p_1',
              direction: 'borrowed_from_them',
              amount: 350.0,
              note: const Value('عشاء'),
            ),
          );

      await db.into(db.skillRoadmapsTable).insert(
            SkillRoadmapsTableCompanion.insert(
              id: 'rm_1',
              skillTitle: 'تطوير تطبيقات Flutter',
              dailyMinutes: const Value(60),
              progressPercent: const Value(40.0),
            ),
          );

      await db.into(db.skillStepsTable).insert(
            SkillStepsTableCompanion.insert(
              id: 'st_1',
              roadmapId: 'rm_1',
              weekNumber: 2,
              stepOrder: 1,
              title: 'إدارة الحالة بـ Riverpod',
              description: 'تطبيق عملي',
              resourceSearchQuery: 'Riverpod tutorial',
            ),
          );

      // 1. Schedule query
      final evQuery = await router.parseOfflineWithDb(
        'هي فكرة هو أنا النهاردة عندي إيه؟',
        prayerTimes: {'asr': '14:40', 'maghrib': '17:02'},
      );
      expect(evQuery.isQuerySummary, isTrue);
      expect(evQuery.queryScope, equals('today'));
      expect(evQuery.replyMessage, contains('محاضرة ذكاء اصطناعي'));

      // 2. Budget query
      final budgetQuery = await router.parseOfflineWithDb('صرفت كام النهاردة؟');
      expect(budgetQuery.isQuerySummary, isTrue);
      expect(budgetQuery.queryScope, equals('budget'));
      expect(budgetQuery.replyMessage, contains('175'));

      // 3. Debts query
      final debtQuery = await router.parseOfflineWithDb('مين ليه فلوس عندي؟');
      expect(debtQuery.isQuerySummary, isTrue);
      expect(debtQuery.queryScope, equals('debts'));
      expect(debtQuery.replyMessage, contains('كريم'));
      expect(debtQuery.replyMessage, contains('350'));

      // 4. Skills query
      final skillsQuery = await router.parseOfflineWithDb('وصلت فين في المهارات؟');
      expect(skillsQuery.isQuerySummary, isTrue);
      expect(skillsQuery.queryScope, equals('skills'));
      expect(skillsQuery.replyMessage, contains('Flutter'));
      expect(skillsQuery.replyMessage, contains('Riverpod'));

      // 5. Privacy-safe payload check (must NOT expose raw phone number)
      final snap = await LocalContextBuilder.buildSnapshot(db: db);
      final compact = snap.toCompactPayload('debts').toString();
      expect(compact, contains('كريم'));
      expect(compact, isNot(contains('01099999999')));
    });

    test('ParsedCommandResponse serializes reply_message and query_scope', () {
      final parsed = ParsedCommandResponse.fromJson({
        'transcribed_text': 'صرفت كام النهاردة؟',
        'intent_type': 'query_summary',
        'query_scope': 'budget',
        'reply_message': 'صرفت النهاردة 120 ج.م.',
        'events': [],
        'transactions': [],
        'debts': [],
      });

      expect(parsed.isQuerySummary, isTrue);
      expect(parsed.hasReply, isTrue);
      expect(parsed.queryScope, equals('budget'));
      expect(parsed.replyMessage, equals('صرفت النهاردة 120 ج.م.'));
      expect(parsed.toJson()['query_scope'], equals('budget'));
      expect(parsed.toJson()['reply_message'], equals('صرفت النهاردة 120 ج.م.'));
    });

    testWidgets('VoiceTextCaptureSheet displays Reply Card above input bar without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() async {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      });

      await tester.runAsync(() async {
        await db.into(db.transactionsTable).insert(
              TransactionsTableCompanion.insert(
                id: 'tx_ui_1',
                type: 'expense',
                amount: 220.0,
                category: 'طعام',
                note: const Value('غداء'),
                transactionDate: Value(DateTime.now()),
              ),
            );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: VoiceTextCaptureSheet(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final textField = find.byType(CupertinoTextField);
      await tester.ensureVisible(textField);
      await tester.enterText(textField, 'صرفت كام النهاردة؟');
      final sendBtn = find.byIcon(CupertinoIcons.paperplane_fill);
      await tester.ensureVisible(sendBtn);
      await tester.pump();

      await tester.runAsync(() async {
        await tester.tap(sendBtn);
        await Future.delayed(const Duration(milliseconds: 600));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const Key('fekra_reply_bubble_card')), findsOneWidget);
      expect(find.textContaining('220'), findsOneWidget);
      expect(find.text('عرض المصاريف'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsScreen exposes TTS voice reply toggle and updates provider', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final ttsFinder = find.text('قراءة الردود صوتياً (TTS)');
      await tester.scrollUntilVisible(
        ttsFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();

      expect(ttsFinder, findsOneWidget);
      expect(container.read(fekraProvider).settings.voiceReplyTtsEnabled, isFalse);

      await tester.ensureVisible(ttsFinder);
      await tester.tap(ttsFinder);
      await tester.pump();

      expect(container.read(fekraProvider).settings.voiceReplyTtsEnabled, isTrue);
      expect(tester.takeException(), isNull);
      // كل تغيير في الإعدادات بيجدول مزامنة بعد 3 ثواني. لو الاختبار قفل
      // الشجرة والمؤقت لسه شغال، الحزمة بتفشل. بنعدّي الـ3 ثواني هنا.
      await tester.pump(const Duration(seconds: 4));
    });
  });
}
