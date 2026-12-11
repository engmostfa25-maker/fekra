// ميعاد موجود بيبقى متكرر من غير ما يتمسح ويتعمل من جديد.
//
// القاعدة بتتكتب على الميعاد نفسه، والنسخ بتتولد وقت العرض، فالتكرار مش
// بيكرر صفوف في القاعدة ومش بيزود نسخ محفوظة.
import 'package:fekra/features/agenda/agenda_expander.dart';
import 'package:fekra/features/agenda/recurrence.dart';
import 'package:fekra/models/fekra_models.dart';
import 'package:fekra/providers/fekra_provider.dart';
import 'package:flutter_test/flutter_test.dart';

FekraEvent _ev(
  String id,
  DateTime start, {
  EventSource source = EventSource.user,
  String title = 'دكتور أسنان',
}) =>
    FekraEvent(
      id: id,
      title: title,
      type: EventType.medical,
      source: source,
      startTime: start,
      endTime: start.add(const Duration(hours: 1)),
    );

/// المواعيد اللي بتظهر فعلاً بين يومين (شاملين).
List<FekraEvent> _between(FekraNotifier n, DateTime from, DateTime to) =>
    expandStoredBetween(n.state.events, from, to);

void main() {
  group('ميعاد موجود بيبدأ يتكرر', () {
    test('كل يوم: من يومه هو، ومش قبل كده', () {
      final n = FekraNotifier();
      final start = DateTime(2026, 12, 10, 9);
      n.addEvent(event: _ev('e1', start));

      n.setEventRecurrence('e1', Recurrence.daily());

      final days = _between(n, DateTime(2026, 12, 9), DateTime(2026, 12, 12));
      expect(days.length, 3);
      expect(days.map((e) => e.startTime.day), [10, 11, 12]);
      expect(days.every((e) => e.startTime.hour == 9), isTrue);
      expect(days.every((e) => e.title == 'دكتور أسنان'), isTrue);
    });

    test('أسبوعي: نفس يوم الأسبوع اللي الميعاد فيه', () {
      final n = FekraNotifier();
      final start = DateTime(2026, 12, 10, 18);
      n.addEvent(event: _ev('e1', start));

      n.setEventRecurrence(
          'e1', Recurrence.weekly({start.weekday}));

      final days = _between(n, DateTime(2026, 12, 10), DateTime(2026, 12, 23));
      expect(days.length, 2);
      expect(days.every((e) => e.startTime.weekday == start.weekday), isTrue);
    });

    test('شهري: نفس يوم الشهر في الشهر اللي بعده', () {
      final n = FekraNotifier();
      final start = DateTime(2026, 12, 15, 20);
      n.addEvent(event: _ev('e1', start));

      n.setEventRecurrence('e1', Recurrence.monthly(start.day));

      final days = _between(n, DateTime(2026, 12, 1), DateTime(2027, 2, 20));
      expect(days.map((e) => '${e.startTime.month}-${e.startTime.day}'),
          ['12-15', '1-15', '2-15']);
    });

    test('القاعدة بتتحفظ على الميعاد نفسه، ومفيش صفوف جديدة', () {
      final n = FekraNotifier();
      n.addEvent(event: _ev('e1', DateTime(2026, 12, 10, 9)));

      n.setEventRecurrence('e1', Recurrence.daily());

      expect(n.state.events.length, 1);
      expect(n.state.events.single.recurrenceRule, 'DAILY');
      expect(n.state.events.single.isSeries, isTrue);
    });
  });

  group('إيقاف التكرار', () {
    test('بيرجّعه ميعاد واحد في يومه ومفيش نسخ بعده', () {
      final n = FekraNotifier();
      n.addEvent(event: _ev('e1', DateTime(2026, 12, 10, 9)));
      n.setEventRecurrence('e1', Recurrence.daily());

      n.setEventRecurrence('e1', Recurrence.none);

      final days = _between(n, DateTime(2026, 12, 9), DateTime(2026, 12, 20));
      expect(days.length, 1);
      expect(days.single.startTime.day, 10);
      expect(n.state.events.single.recurrenceRule, isNull);
      expect(n.state.events.single.isSeries, isFalse);
    });
  });

  group('حالات مش بتتغير', () {
    test('وقت الشغل والصلوات ثابتة: مالهاش تكرار', () {
      final n = FekraNotifier();
      n.addEvent(
          event: _ev('w1', DateTime(2026, 12, 10, 12),
              source: EventSource.workHours, title: 'شغل'));

      n.setEventRecurrence('w1', Recurrence.daily());

      expect(n.state.events.single.recurrenceRule, isNull);
    });

    test('الاستثناء بيمسك يومه: مش بنحوله لسلسلة', () {
      final n = FekraNotifier();
      n.addEvent(
          event: FekraEvent(
        id: 'x1',
        title: 'دكتور',
        type: EventType.medical,
        startTime: DateTime(2026, 12, 11, 9),
        endTime: DateTime(2026, 12, 11, 10),
        seriesId: 's1',
        occurrenceDate: DateTime(2026, 12, 11),
      ));

      n.setEventRecurrence('x1', Recurrence.daily());

      expect(n.state.events.single.recurrenceRule, isNull);
      expect(n.state.events.single.isException, isTrue);
    });

    test('نفس القاعدة مرتين مش بتزوّد صف ولا بتغيّر حاجة', () {
      final n = FekraNotifier();
      n.addEvent(event: _ev('e1', DateTime(2026, 12, 10, 9)));
      n.setEventRecurrence('e1', Recurrence.daily());
      final before = n.state.events.single;

      n.setEventRecurrence('e1', Recurrence.daily());

      expect(n.state.events.length, 1);
      expect(identical(n.state.events.single, before), isTrue);
    });
  });

  group('نسخة متولدة بتحوّل على السلسلة', () {
    test('لو التكرار اتغيّر من على نسخة، السلسلة الأم هي اللي بتتغير', () {
      final n = FekraNotifier();
      final start = DateTime(2026, 12, 10, 9);
      n.addEvent(event: _ev('e1', start));
      n.setEventRecurrence('e1', Recurrence.daily());

      final day = _between(n, DateTime(2026, 12, 11), DateTime(2026, 12, 11));
      expect(day.single.id, 'e1@2026-12-11');

      n.setEventRecurrence(day.single.id, Recurrence.monthly(11));

      expect(n.state.events.length, 1);
      expect(n.state.events.single.recurrenceRule, 'MONTHLY:11');
    });

    test('القاعدة المعروضة على نسخة هي قاعدة السلسلة مش «مش متكرر»', () {
      final n = FekraNotifier();
      n.addEvent(event: _ev('e1', DateTime(2026, 12, 10, 9)));
      n.setEventRecurrence('e1', Recurrence.daily());
      final day = _between(n, DateTime(2026, 12, 12), DateTime(2026, 12, 12));

      expect(n.recurrenceFor(day.single).label, 'كل يوم');
      expect(n.recurrenceFor(n.state.events.single).label, 'كل يوم');
      expect(
          n.recurrenceFor(_ev('plain', DateTime(2026, 12, 12, 9))).repeats,
          isFalse);
    });
  });
}
