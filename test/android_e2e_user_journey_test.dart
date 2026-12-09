import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fekra/core/theme/app_theme.dart';
import 'package:fekra/database/app_database.dart';
import 'package:fekra/features/admin/admin_panel_screen.dart';
import 'package:fekra/features/ai_router/models/parsed_command_models.dart';
import 'package:fekra/features/ai_router/widgets/confirmation_bottom_sheet.dart';
import 'package:fekra/features/ai_router/widgets/voice_text_capture_sheet.dart';
import 'package:fekra/features/auth/presentation/auth_screen.dart';
import 'package:fekra/features/auth/presentation/onboarding_screen.dart';
import 'package:fekra/features/auth/presentation/quick_setup_wizard.dart';
import 'package:fekra/features/skills/models/skill_roadmap_models.dart';
import 'package:fekra/features/skills/screens/skill_roadmap_detail_screen.dart';
import 'package:fekra/features/skills/screens/skills_list_screen.dart';
import 'package:fekra/features/skills/widgets/skill_setup_wizard_sheet.dart';
import 'package:fekra/features/subscription/paywall_screen.dart';
import 'package:fekra/screens/calendar.dart';
import 'package:fekra/screens/dashboard.dart';
import 'package:fekra/screens/goal_planner.dart';
import 'package:fekra/screens/people_ledger.dart';
import 'package:fekra/screens/profile.dart';
import 'package:fekra/screens/settings.dart';
import 'package:fekra/screens/student_hub.dart';
import 'package:fekra/screens/wallet.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('ar', null);
    try {
      await Supabase.initialize(
        url: 'https://sewwvdpvpmhigswidyla.supabase.co',
        anonKey: 'sb_publishable_-vu2I635fIfrGSPzQqzsxw_kJ4EDXDv',
      );
    } catch (_) {}
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget child, {
    AppDatabase? db,
  }) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final testDb = db ?? AppDatabase.forTesting(NativeDatabase.memory());
    if (db == null) {
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        // الحفظ بيجدول debounce ٣ ثواني للمزامنة، والداشبورد عنده مؤقت
        // ٨ ثواني. لو ما سيبناوش يخلصوا، الاختبار بيفشل بـ«Timer is still
        // pending» وهو مش عيب في التطبيق.
        await tester.pump(const Duration(seconds: 9));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(() => testDb.close());
      });
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: child,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('E2E Android Audit: OnboardingScreen', (tester) async {
    await pumpScreen(tester, const OnboardingScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: AuthScreen', (tester) async {
    await pumpScreen(tester, const AuthScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: QuickSetupWizardScreen', (tester) async {
    await pumpScreen(tester, const QuickSetupWizardScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: DashboardScreen', (tester) async {
    await pumpScreen(tester, const DashboardScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: CalendarScreen', (tester) async {
    await pumpScreen(tester, const CalendarScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: WalletScreen', (tester) async {
    await pumpScreen(tester, const WalletScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: PeopleLedgerScreen', (tester) async {
    await pumpScreen(tester, const PeopleLedgerScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: GoalPlannerScreen', (tester) async {
    await pumpScreen(tester, const GoalPlannerScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: StudentHubScreen', (tester) async {
    await pumpScreen(tester, const StudentHubScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: ProfileScreen', (tester) async {
    await pumpScreen(tester, const ProfileScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: SettingsScreen', (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: PaywallScreen', (tester) async {
    await pumpScreen(tester, const PaywallScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: AdminPanelScreen', (tester) async {
    await pumpScreen(tester, const AdminPanelScreen());
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: SkillsListScreen & SkillRoadmapDetailScreen', (tester) async {
    await pumpScreen(tester, const SkillsListScreen());
    expect(tester.takeException(), isNull);

    final sampleRoadmap = SkillRoadmapItem(
      id: 'rm_1',
      skillTitle: 'تطوير تطبيقات Flutter',
      currentLevel: 'beginner',
      dailyMinutes: 60,
      targetWeeks: 4,
      preferredAnchor: 'after_isha',
      progressPercent: 0.25,
      createdAt: DateTime.now(),
      steps: [
        SkillStepItem(
          id: 'st_1',
          roadmapId: 'rm_1',
          weekNumber: 1,
          stepOrder: 1,
          title: 'أساسيات لغة Dart',
          description: 'تعلّم المتغيرات والدوال والكلاسات',
          resourcePlatform: 'YouTube',
          resourceSearchQuery: 'Dart Arabic tutorial',
          isCompleted: false,
        ),
      ],
    );
    await pumpScreen(tester, SkillRoadmapDetailScreen(roadmap: sampleRoadmap));
    expect(tester.takeException(), isNull);
  });

  testWidgets('E2E Android Audit: VoiceTextCaptureSheet & CategorizedConfirmationSheet & SkillSetupWizardSheet', (tester) async {
    await pumpScreen(tester, const Scaffold(body: VoiceTextCaptureSheet()));
    expect(tester.takeException(), isNull);

    final sampleResponse = ParsedCommandResponse(
      transcribedText: '500 جنيه من كريم وعندي ميعاد بكره مع الدكتور الساعه 8:00 دكتور اسنان هو 1000 جنيه جمعيه',
      events: [
        ParsedEventItem(
          title: 'موعد دكتور أسنان',
          category: 'appointment',
          instructorOrPlace: 'دكتور أسنان',
          startTime: DateTime.now().add(const Duration(days: 1)),
          durationMinutes: 45,
        ),
      ],
      transactions: [
        ParsedTransactionItem(
          type: 'income',
          amount: 500,
          category: 'تحصيل وإيرادات',
          note: 'من كريم',
        ),
        ParsedTransactionItem(
          type: 'expense',
          amount: 1000,
          category: 'التزامات وجمعية',
          note: 'دفع جمعية',
        ),
      ],
      debts: [
        ParsedDebtItem(
          personName: 'محمد عبدالله',
          direction: 'borrowed_from_them',
          amount: 300,
          note: 'سلفة',
        ),
      ],
    );

    await pumpScreen(
      tester,
      Scaffold(
        body: CategorizedConfirmationSheet(
          initialResponse: sampleResponse,
          onConfirm: (_) {},
          onCancel: () {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, const Scaffold(body: SkillSetupWizardSheet()));
    expect(tester.takeException(), isNull);
  });
}
