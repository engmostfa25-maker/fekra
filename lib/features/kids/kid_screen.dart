/// ولد واحد مفتوح: دروسه، فلوسه، والتحكم ثنائي الاتجاه في المصروف.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/kids_models.dart';
import '../../providers/fekra_provider.dart';
import 'kids_screen.dart';

class KidScreen extends ConsumerWidget {
  final String kidId;
  const KidScreen({super.key, required this.kidId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final kid = state.kids.where((k) => k.id == kidId).toList();
    if (kid.isEmpty) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('الولد', style: TextStyle(fontFamily: 'Cairo'))),
          body: Center(child: Text('الولد ده مش موجود', style: kidsStyle(13))),
        ),
      );
    }
    final k = kid.first;
    final cur = state.profile.currency;
    final lessons = lessonsOf(state.kidLessons, kidId);
    final monthly = kidMonthlyLessons(state.kidLessons, kidId);
    final notifier = ref.read(fekraProvider.notifier);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F8FA),
        appBar: AppBar(
          backgroundColor: const Color(0xFFF7F8FA),
          elevation: 0,
          centerTitle: true,
          title: Text(k.name,
              style: kidsStyle(16, weight: FontWeight.w800)),
          actions: [
            IconButton(
              icon: const Icon(CupertinoIcons.pencil, size: 18, color: kKidsInk),
              onPressed: () => showKidSheet(context, ref, existing: k),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(color: kKidsBlue, shape: BoxShape.circle),
                      child: Center(
                          child: Text(k.name.characters.first,
                              style: kidsStyle(18,
                                  weight: FontWeight.w800, color: Colors.white))),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [
                              k.name,
                              if (k.age != null) '${k.age} سنين',
                              if (k.school.trim().isNotEmpty) k.school,
                            ].join('، '),
                            style: kidsStyle(13.5, weight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text('${lessons.length} دروس، ${monthly.toStringAsFixed(0)} $cur في الشهر',
                              style: kidsStyle(11, color: kKidsMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('الدروس', style: kidsStyle(14, weight: FontWeight.w800)),
                  const Spacer(),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minSize: 0,
                    onPressed: () => showKidLessonSheet(context, ref, kid: k),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.add, size: 15, color: kKidsBlue),
                      Text('حصة',
                          style: kidsStyle(13,
                              weight: FontWeight.w700, color: kKidsBlue)),
                    ]),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (lessons.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kKidsLine),
                  ),
                  child: Text('لسه مفيش حصص. دوس + حصة وتكتب المادة والمدرس والمكان واليوم والساعة.',
                      style: kidsStyle(11.5, color: kKidsMuted)),
                ),
              for (final l in lessons) ...[
                _KidLessonCard(lesson: l, kidName: k.name, currency: cur),
                const SizedBox(height: 10),
              ],
              if (monthly > 0) ...[
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    color: kKidsBlue,
                    borderRadius: BorderRadius.circular(14),
                    onPressed: () {
                      final err = notifier.payKidMonthlyLessons(k.id);
                      if (err != null) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(err)));
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'اتسجلت في المحفظة: دروس ${k.name} ${monthly.toStringAsFixed(0)} $cur',
                              style: kidsStyle(12, color: Colors.white)),
                          backgroundColor: const Color(0xFF16A34A),
                        ),
                      );
                    },
                    child: Text('دفعت دروس الشهر ${monthly.toStringAsFixed(0)} $cur',
                        style: kidsStyle(13.5, weight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text('الفلوس', style: kidsStyle(14, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kKidsLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('مصروف ${k.name}', style: kidsStyle(12.5, weight: FontWeight.w700)),
                        const Spacer(),
                        Text(
                            k.allowanceAmount == null
                                ? 'مش محدد'
                                : '${k.allowanceAmount!.toStringAsFixed(0)} $cur',
                            style: kidsStyle(12.5, weight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    KidTwoWay(
                      right: 'مصروف',
                      left: 'التزام جاي',
                      rightSelected: k.allowanceMode == Kid.allowanceExpense,
                      onChanged: (isRight) => notifier.updateKid(k.copyWith(
                        allowanceMode:
                            isRight ? Kid.allowanceExpense : Kid.allowanceCommitment,
                      )),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'مصروف: بيتحسب في المحفظة أول ما تديله. التزام جاي: بيتحجز من أول الشهر وبيظهر في اللي جاي.',
                      style: kidsStyle(10.5, color: kKidsMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(CupertinoIcons.creditcard, size: 14, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 6),
                        Text('سطر المحفظة اللي بيتكوّن', style: kidsStyle(12, weight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      monthly > 0
                          ? 'دروس ${k.name}، ${monthly.toStringAsFixed(0)} $cur، كل شهر (مصروف متكرر)'
                          : 'لسه مفيش حصص كل شهر، فمفيش سطر شهري.',
                      style: kidsStyle(11.5),
                    ),
                    const SizedBox(height: 2),
                    Text('بيتسجل لما تدوس دفعت دروس الشهر، مش لوحده.',
                        style: kidsStyle(10.5, color: kKidsMuted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KidLessonCard extends ConsumerWidget {
  final KidLesson lesson;
  final String kidName;
  final String currency;
  const _KidLessonCard(
      {required this.lesson, required this.kidName, required this.currency});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(fekraProvider.notifier);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kKidsLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(lesson.subject, style: kidsStyle(13, weight: FontWeight.w800))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF), borderRadius: BorderRadius.circular(8)),
                child: Text('${lesson.amount.toStringAsFixed(0)} $currency، ${lesson.billingLabel}',
                    style: kidsStyle(10.5, weight: FontWeight.w700, color: kKidsBlue)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (lesson.teacher.trim().isNotEmpty) ...[
                const Icon(CupertinoIcons.person, size: 12, color: kKidsMuted),
                const SizedBox(width: 4),
                Text(lesson.teacher, style: kidsStyle(11.5)),
                const SizedBox(width: 10),
              ],
              if (lesson.place.trim().isNotEmpty) ...[
                const Icon(CupertinoIcons.location_solid, size: 12, color: kKidsMuted),
                const SizedBox(width: 4),
                Text(lesson.place, style: kidsStyle(11.5)),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(CupertinoIcons.clock, size: 12, color: kKidsMuted),
              const SizedBox(width: 4),
              Text('${lesson.day}، ${lesson.timeLabel}', style: kidsStyle(11.5)),
              const SizedBox(width: 10),
              const Icon(CupertinoIcons.bell, size: 12, color: Color(0xFFF59E0B)),
              const SizedBox(width: 4),
              Text('تذكير قبلها بنص ساعة', style: kidsStyle(10.5, color: kKidsMuted)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (!lesson.isMonthly)
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minSize: 0,
                  onPressed: () {
                    final err = notifier.payKidLesson(lesson.id);
                    if (err != null) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(err)));
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'اتسجلت في المحفظة: ${lesson.subject} — $kidName ${lesson.amount.toStringAsFixed(0)} $currency',
                            style: kidsStyle(12, color: Colors.white)),
                        backgroundColor: const Color(0xFF16A34A),
                      ),
                    );
                  },
                  child: Text('دفعت الجلسة',
                      style: kidsStyle(11.5, weight: FontWeight.w700, color: kKidsBlue)),
                ),
              const Spacer(),
              GestureDetector(
                onTap: () => showKidLessonSheet(context, ref, kidId: lesson.kidId, existing: lesson),
                child: Text('تعديل',
                    style: kidsStyle(11.5, weight: FontWeight.w600, color: kKidsMuted)),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () => notifier.deleteKidLesson(lesson.id),
                child: Text('مسح',
                    style: kidsStyle(11.5,
                        weight: FontWeight.w600, color: const Color(0xFFFF3B30))),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// شيت إضافة/تعديل حصة، وفيه اختيار الفلوس (كل شهر / كل جلسة).
Future<void> showKidLessonSheet(
  BuildContext context,
  WidgetRef ref, {
  Kid? kid,
  String? kidId,
  KidLesson? existing,
}) async {
  final targetKidId = existing?.kidId ?? kidId ?? kid?.id ?? '';
  final subjectCtrl = TextEditingController(text: existing?.subject ?? '');
  final teacherCtrl = TextEditingController(text: existing?.teacher ?? '');
  final placeCtrl = TextEditingController(text: existing?.place ?? '');
  final amountCtrl = TextEditingController(
      text: existing == null ? '' : existing.amount.toStringAsFixed(0));
  var day = existing?.day ?? 'السبت';
  var hour = existing?.hour ?? 16;
  var minute = existing?.minute ?? 0;
  var billing = existing?.billing ?? KidLesson.billingMonthly;

  const days = ['السبت', 'الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
  final cur = ref.read(fekraProvider).profile.currency;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16, left: 16, right: 16, top: 14),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                    child: Text(existing == null ? 'حصة جديدة' : 'تعديل الحصة',
                        style: kidsStyle(15, weight: FontWeight.w800))),
                const SizedBox(height: 12),
                KidsField(label: 'المادة', controller: subjectCtrl, hint: 'فيزياء'),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                      child: KidsField(
                          label: 'المدرس', controller: teacherCtrl, hint: 'مستر أحمد')),
                  const SizedBox(width: 10),
                  Expanded(
                      child:
                          KidsField(label: 'المكان', controller: placeCtrl, hint: 'سنتر النور')),
                ]),
                const SizedBox(height: 10),
                Text('اليوم', style: kidsStyle(11, color: kKidsMuted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final d in days)
                      GestureDetector(
                        onTap: () => setSheetState(() => day = d),
                        child: Container(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: day == d ? kKidsBlue : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(d,
                              style: kidsStyle(11,
                                  weight: FontWeight.w700,
                                  color: day == d ? Colors.white : kKidsInk)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الساعة', style: kidsStyle(11, color: kKidsMuted)),
                        const SizedBox(height: 6),
                        Container(
                          height: 120,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: kKidsLine),
                          ),
                          child: CupertinoPicker(
                            itemExtent: 34,
                            scrollController:
                                FixedExtentScrollController(initialItem: hour),
                            onSelectedItemChanged: (i) => setSheetState(() => hour = i),
                            children: [
                              for (var h = 0; h < 24; h++)
                                Center(
                                    child: Text(
                                        KidLesson(
                                                id: 'x',
                                                kidId: 'x',
                                                subject: '',
                                                day: day,
                                                hour: h,
                                                amount: 0)
                                            .timeLabel,
                                        style: kidsStyle(12.5))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الدقايق', style: kidsStyle(11, color: kKidsMuted)),
                        const SizedBox(height: 6),
                        Container(
                          height: 120,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: kKidsLine),
                          ),
                          child: CupertinoPicker(
                            itemExtent: 34,
                            scrollController: FixedExtentScrollController(
                                initialItem: minute ~/ 5),
                            onSelectedItemChanged: (i) =>
                                setSheetState(() => minute = i * 5),
                            children: [
                              for (var m = 0; m < 60; m += 5)
                                Center(
                                    child: Text(m.toString().padLeft(2, '0'),
                                        style: kidsStyle(12.5))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                Text('الفلوس', style: kidsStyle(14, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kKidsLine),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KidsField(
                          label: 'المبلغ', controller: amountCtrl, hint: '300', number: true),
                      const SizedBox(height: 10),
                      Text('بتتحسب إزاي؟', style: kidsStyle(11, color: kKidsMuted)),
                      const SizedBox(height: 6),
                      KidTwoWay(
                        right: 'كل شهر',
                        left: 'كل جلسة',
                        rightSelected: billing == KidLesson.billingMonthly,
                        onChanged: (isRight) => setSheetState(() => billing =
                            isRight ? KidLesson.billingMonthly : KidLesson.billingPerSession),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'كل شهر هي الافتراضي لو ما اخترتش حاجة، عشان اللي مش بيفتح الإعدادات يلاقيها مظبوطة.',
                        style: kidsStyle(10.5, color: kKidsMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(CupertinoIcons.calendar, size: 14, color: Color(0xFF34C759)),
                        const SizedBox(width: 6),
                        Text('هتتنزل في مواعيدي', style: kidsStyle(12, weight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        '$day ${KidLesson(id: 'x', kidId: 'x', subject: '', day: day, hour: hour, minute: minute, amount: 0).timeLabel}، كل أسبوع، ومعاها تنبيه قبلها بنص ساعة.',
                        style: kidsStyle(11.5),
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        const Icon(CupertinoIcons.creditcard, size: 14, color: Color(0xFF34C759)),
                        const SizedBox(width: 6),
                        Text('وفي المحفظة', style: kidsStyle(12, weight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        billing == KidLesson.billingMonthly
                            ? 'دروس ${kid?.name ?? ''}، ${amountCtrl.text.trim().isEmpty ? 'المبلغ' : amountCtrl.text.trim()} $cur، كل شهر، لما تدوس دفعت دروس الشهر.'
                            : '${subjectCtrl.text.trim().isEmpty ? 'الحصة' : subjectCtrl.text.trim()}، ${amountCtrl.text.trim().isEmpty ? 'المبلغ' : amountCtrl.text.trim()} $cur، كل جلسة، لما تدوس دفعت الجلسة.',
                        style: kidsStyle(11.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    color: kKidsBlue,
                    borderRadius: BorderRadius.circular(14),
                    onPressed: () {
                      final subject = subjectCtrl.text.trim();
                      final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                      if (subject.isEmpty || amount <= 0 || targetKidId.isEmpty) return;
                      final notifier = ref.read(fekraProvider.notifier);
                      final lesson = KidLesson(
                        id: existing?.id ??
                            DateTime.now().microsecondsSinceEpoch.toString(),
                        kidId: targetKidId,
                        subject: subject,
                        teacher: teacherCtrl.text.trim(),
                        place: placeCtrl.text.trim(),
                        day: day,
                        hour: hour,
                        minute: minute,
                        amount: amount,
                        billing: billing,
                        eventIds: existing?.eventIds ?? const [],
                      );
                      notifier.saveKidLesson(lesson);
                      Navigator.of(ctx).pop();
                    },
                    child: Text('احفظ الحصة',
                        style: kidsStyle(13.5, weight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
