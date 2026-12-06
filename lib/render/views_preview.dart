// ملف معاينة فقط (مش جزء من التطبيق): بيشغّل شاشة الأجندة ببيانات تجريبية
// عشان ناخد سكرين شوتس للأشكال الجديدة قبل ما تتشحن.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../core/theme/app_theme.dart';
import '../features/agenda/agenda_common.dart';
import '../models/fekra_models.dart';
import '../providers/fekra_provider.dart';
import '../screens/calendar.dart';

class PreviewNotifier extends FekraNotifier {
  PreviewNotifier(FekraState seeded) {
    state = seeded;
  }
}

const previewProfile = UserProfile(
  fullName: 'مصطفى',
  profession: 'مبرمج',
  currency: 'ج.م',
  monthlySalary: 12000,
  salaryDay: 1,
  workDays: ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'],
  workStartHour: 9,
  workEndHour: 17,
  targetSkill: 'Flutter',
  vacationStudyMinutes: 90,
);

List<FekraEvent> previewSampleEvents(DateTime now) {
  final today = agendaDayOf(now);
  DateTime at(int dayOffset, int hour, [int minute = 0]) =>
      DateTime(today.year, today.month, today.day + dayOffset, hour, minute);

  return [
    FekraEvent(
      id: 'p1',
      title: 'مراجعة كود تطوير مع العميل',
      type: EventType.work,
      startTime: at(0, 10),
      endTime: at(0, 11, 30),
      isCompleted: true,
    ),
    FekraEvent(
      id: 'p2',
      title: 'اجتماع ميتا: متابعة المتجر',
      type: EventType.work,
      startTime: at(0, 13),
      endTime: at(0, 14),
    ),
    FekraEvent(
      id: 'p3',
      title: 'مذاكرة فلاتر: إدارة الحالة',
      type: EventType.skill,
      startTime: at(0, 19),
      endTime: at(0, 20, 30),
    ),
    FekraEvent(
      id: 'p4',
      title: 'قسط النت',
      type: EventType.finance,
      startTime: at(0, 9),
      endTime: at(0, 9, 30),
      linkedAmount: 350,
      linkedTxType: TransactionType.expense,
    ),
    FekraEvent(
      id: 'p5',
      title: 'تسليم شاشة المحفظة في فكرة',
      type: EventType.work,
      startTime: at(1, 11),
      endTime: at(1, 13),
    ),
    FekraEvent(
      id: 'p6',
      title: 'جيم',
      type: EventType.personal,
      startTime: at(1, 18),
      endTime: at(1, 19),
    ),
    FekraEvent(
      id: 'p7',
      title: 'مكالمة مع مصطفى بخصوص السيرفر',
      type: EventType.work,
      startTime: at(2, 12),
      endTime: at(2, 12, 45),
    ),
    FekraEvent(
      id: 'p8',
      title: 'مراجعة مهارة: خطة الأسبوع',
      type: EventType.skill,
      startTime: at(3, 20),
      endTime: at(3, 21),
    ),
    FekraEvent(
      id: 'p9',
      title: 'دفع فاتورة الكهرباء',
      type: EventType.finance,
      startTime: at(4, 10),
      endTime: at(4, 10, 30),
      linkedAmount: 240,
      linkedTxType: TransactionType.expense,
    ),
    FekraEvent(
      id: 'p10',
      title: 'قراءة 20 صفحة',
      type: EventType.personal,
      startTime: at(5, 22),
      endTime: at(5, 22, 45),
    ),
    FekraEvent(
      id: 'p11',
      title: 'مراجعة أودو: تقرير الأمان',
      type: EventType.work,
      startTime: at(-2, 15),
      endTime: at(-2, 16),
    ),
    FekraEvent(
      id: 'p12',
      title: 'تحديث بروفايل فكرة',
      type: EventType.skill,
      startTime: at(-1, 21),
      endTime: at(-1, 22),
      isCompleted: true,
    ),
  ];
}

AgendaViewMode _modeFromQuery() {
  final raw = Uri.base.queryParameters['view'];
  switch (raw) {
    case 'calendar':
      return AgendaViewMode.calendar;
    case 'kanban':
      return AgendaViewMode.kanban;
    case 'timeline':
      return AgendaViewMode.timeline;
    default:
      return AgendaViewMode.list;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar', null);
  final seeded = FekraState(
    profile: previewProfile,
    settings: AppSettings(lastSyncTime: DateTime.now()),
    vault: const EmergencyVaultConfig(),
    events: previewSampleEvents(DateTime.now()),
  );
  runApp(
    ProviderScope(
      overrides: [
        fekraProvider.overrideWith((ref) => PreviewNotifier(seeded)),
      ],
      child: PreviewApp(initialMode: _modeFromQuery()),
    ),
  );
}

class PreviewApp extends StatelessWidget {
  final AgendaViewMode initialMode;

  const PreviewApp({Key? key, required this.initialMode}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('ar'),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: CalendarScreen(initialMode: initialMode),
    );
  }
}
