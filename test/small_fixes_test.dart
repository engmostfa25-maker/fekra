import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/features/account/account_deletion.dart';
import 'package:fekra/features/agenda/agenda_common.dart';
import 'package:fekra/models/fekra_models.dart';

void main() {
  test('شكل الأجندة المحفوظ بيرجع لنوعه، والمجهول بيرجع null', () {
    expect(agendaModeFromName('kanban'), AgendaViewMode.kanban);
    expect(agendaModeFromName('timeline'), AgendaViewMode.timeline);
    expect(agendaModeFromName('list'), AgendaViewMode.list);
    expect(agendaModeFromName('calendar'), AgendaViewMode.calendar);
    expect(agendaModeFromName(''), isNull);
    expect(agendaModeFromName(null), isNull);
    expect(agendaModeFromName('كانبان'), isNull);
  });

  test('الافتراضي كالندر، والاختيار بيتحفظ في الإعدادات', () {
    final s = AppSettings(lastSyncTime: DateTime(2026));
    expect(s.agendaViewMode, '');
    final picked = s.copyWith(agendaViewMode: AgendaViewMode.kanban.name);
    expect(picked.agendaViewMode, 'kanban');
    expect(picked.themeMode, s.themeMode);
    expect(picked.quietStartHour, s.quietStartHour);
  });

  test('إيميل الحذف لازم يطابق إيميل الحساب', () {
    expect(deleteEmailMatches('a@b.com', 'a@b.com'), true);
    expect(deleteEmailMatches('  A@B.com ', 'a@b.com'), true);
    expect(deleteEmailMatches('a@b.co', 'a@b.com'), false);
    expect(deleteEmailMatches('', 'a@b.com'), false);
    expect(deleteEmailMatches('a@b.com', null), false);
    expect(deleteEmailMatches('a@b.com', ''), false);
  });

  test('الشاشات بتستخدم الإصلاحات دي فعلاً', () {
    final calendar = File('lib/screens/calendar.dart').readAsStringSync();
    expect(calendar.contains('agendaModeFromName'), true);
    expect(calendar.contains('copyWith(agendaViewMode: mode.name)'), true);

    final provider = File('lib/providers/fekra_provider.dart').readAsStringSync();
    expect(provider.contains("'agendaViewMode'"), true);
    expect(provider.contains("setMap['agendaViewMode']"), true);

    final voice = File('lib/features/ai_companion/screens/voice_companion_screen.dart').readAsStringSync();
    expect(voice.contains('_PromptChip'), false);
    expect(voice.contains('كان يومي طويل'), false);
    expect(voice.contains('ساعدني أختار خطوة لبكرة'), false);

    final deletion = File('lib/features/account/account_deletion.dart').readAsStringSync();
    expect(deletion.contains('DeleteAccountDialog'), true);
    expect(deletion.contains('deleteEmailMatches'), true);
  });
}
