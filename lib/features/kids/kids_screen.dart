/// قسم الأولاد: قايمة الأولاد، وكل ولد فيه دروسه وأسعاره.
/// الشكل من الموك اللي اتوافق عليه في ٨ ديسمبر.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/kids_models.dart';
import '../../providers/fekra_provider.dart';
import 'kid_screen.dart';

const Color kKidsInk = Color(0xFF1A1D21);
const Color kKidsMuted = Color(0xFF6B7280);
const Color kKidsLine = Color(0xFFE5E7EB);
const Color kKidsGreen = Color(0xFF166534);
const Color kKidsBlue = Color(0xFF007AFF);

TextStyle kidsStyle(double size,
        {FontWeight weight = FontWeight.w600, Color color = kKidsInk}) =>
    TextStyle(fontFamily: 'Cairo', fontSize: size, fontWeight: weight, color: color);

class KidsScreen extends ConsumerWidget {
  const KidsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fekraProvider);
    final kids = state.kids;
    final lessons = state.kidLessons;
    final cur = state.profile.currency;
    final total = kidsMonthlyLessons(lessons);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F8FA),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => context.pop(),
                      child: const Icon(CupertinoIcons.chevron_forward, size: 20, color: kKidsInk),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text('الأولاد',
                            style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: kKidsInk)),
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minSize: 0,
                      onPressed: () => showKidSheet(context, ref),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.add, size: 17, color: kKidsBlue),
                        Text('ولد',
                            style: kidsStyle(15,
                                weight: FontWeight.w700, color: kKidsBlue)),
                      ]),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: kids.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(CupertinoIcons.person_2, size: 34, color: kKidsMuted),
                              const SizedBox(height: 10),
                              Text('لسه مفيش ولد في القسم',
                                  style: kidsStyle(14, weight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text('دوس «+ ولد» وتكتب اسمه، وبعدها تضيف حصصه وفلوسها.',
                                  textAlign: TextAlign.center,
                                  style: kidsStyle(11.5, color: kKidsMuted)),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                        children: [
                          for (final kid in kids) ...[
                            _KidCard(
                                kid: kid,
                                lessons: lessonsOf(lessons, kid.id),
                                currency: cur),
                            const SizedBox(height: 12),
                          ],
                          if (kids.length > 1 && total > 0)
                            _TotalCard(kids: kids, lessons: lessons, currency: cur),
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

class _KidCard extends StatelessWidget {
  final Kid kid;
  final List<KidLesson> lessons;
  final String currency;
  const _KidCard({required this.kid, required this.lessons, required this.currency});

  @override
  Widget build(BuildContext context) {
    final monthly = kidMonthlyLessons(lessons, kid.id);
    return GestureDetector(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => KidScreen(kidId: kid.id))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: kKidsLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration:
                      const BoxDecoration(color: Color(0xFFE5F1FF), shape: BoxShape.circle),
                  child: Center(
                      child: Text(kid.name.characters.first,
                          style: kidsStyle(17, weight: FontWeight.w800, color: kKidsBlue))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kid.name, style: kidsStyle(15, weight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (kid.age != null) '${kid.age} سنين',
                          if (kid.school.trim().isNotEmpty) kid.school,
                        ].join(' • '),
                        style: kidsStyle(11, color: kKidsMuted),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${monthly.toStringAsFixed(0)} $currency',
                        style: kidsStyle(15, weight: FontWeight.w800)),
                    Text('في الشهر', style: kidsStyle(10.5, color: kKidsMuted)),
                  ],
                ),
              ],
            ),
            if (lessons.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('الأسعار في الشهر', style: kidsStyle(11.5, color: kKidsMuted)),
              const SizedBox(height: 6),
              for (final l in lessons) _LessonRow(lesson: l, currency: currency),
            ],
            if (kid.allowanceAmount != null && kid.allowanceAmount! > 0) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(CupertinoIcons.money_dollar_circle, size: 13, color: kKidsMuted),
                  const SizedBox(width: 5),
                  Text('مصروف ${kid.name}', style: kidsStyle(11.5)),
                  const Spacer(),
                  Text(
                      '${kid.allowanceAmount!.toStringAsFixed(0)} $currency، ${kid.allowanceLabel}',
                      style: kidsStyle(11.5, weight: FontWeight.w700)),
                ],
              ),
            ],
            if (monthly > 0) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(CupertinoIcons.checkmark_seal_fill,
                        size: 14, color: Color(0xFF34C759)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'دروس ${kid.name} بتتنزل في المحفظة ${monthly.toStringAsFixed(0)} $currency كل شهر',
                        style: kidsStyle(11, weight: FontWeight.w600, color: kKidsGreen),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  final KidLesson lesson;
  final String currency;
  const _LessonRow({required this.lesson, required this.currency});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.teacher.trim().isEmpty
                        ? lesson.subject
                        : '${lesson.subject} — ${lesson.teacher}',
                    style: kidsStyle(12.5, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (lesson.place.trim().isNotEmpty) ...[
                        const Icon(CupertinoIcons.location_solid, size: 11, color: kKidsMuted),
                        const SizedBox(width: 3),
                        Text(lesson.place, style: kidsStyle(10.5, color: kKidsMuted)),
                        const SizedBox(width: 8),
                      ],
                      const Icon(CupertinoIcons.clock, size: 11, color: kKidsMuted),
                      const SizedBox(width: 3),
                      Text('${lesson.day} ${lesson.timeLabel}',
                          style: kidsStyle(10.5, color: kKidsMuted)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${lesson.amount.toStringAsFixed(0)} $currency',
                    style: kidsStyle(12.5, weight: FontWeight.w800)),
                Text(lesson.billingLabel, style: kidsStyle(9.5, color: kKidsMuted)),
              ],
            ),
          ],
        ),
      );
}

class _TotalCard extends StatelessWidget {
  final List<Kid> kids;
  final List<KidLesson> lessons;
  final String currency;
  const _TotalCard({required this.kids, required this.lessons, required this.currency});

  @override
  Widget build(BuildContext context) {
    final total = kidsMonthlyLessons(lessons);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kKidsLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('إجمالي دروس الشهر', style: kidsStyle(13.5, weight: FontWeight.w800)),
              const Spacer(),
              Text('${total.toStringAsFixed(0)} $currency',
                  style: kidsStyle(13.5, weight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 4),
          Text('سطر لكل ولد في المحفظة:', style: kidsStyle(11, color: kKidsMuted)),
          const SizedBox(height: 4),
          Text(
            '${kids.map((k) => 'دروس ${k.name} ${kidMonthlyLessons(lessons, k.id).toStringAsFixed(0)}').join(' + ')} = ${total.toStringAsFixed(0)} $currency',
            style: kidsStyle(11.5, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// شيت إضافة/تعديل ولد.
Future<void> showKidSheet(BuildContext context, WidgetRef ref, {Kid? existing}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final ageCtrl = TextEditingController(text: existing?.age?.toString() ?? '');
  final schoolCtrl = TextEditingController(text: existing?.school ?? '');
  final allowanceCtrl = TextEditingController(
      text: existing?.allowanceAmount == null
          ? ''
          : existing!.allowanceAmount!.toStringAsFixed(0));
  var mode = existing?.allowanceMode ?? Kid.allowanceExpense;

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                  child: Text(existing == null ? 'ولد جديد' : 'تعديل ${existing.name}',
                      style: kidsStyle(15, weight: FontWeight.w800))),
              const SizedBox(height: 12),
              KidsField(label: 'الاسم', controller: nameCtrl, hint: 'يوسف'),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: KidsField(
                        label: 'السن', controller: ageCtrl, hint: '10', number: true)),
                const SizedBox(width: 10),
                Expanded(
                    child: KidsField(
                        label: 'المدرسة', controller: schoolCtrl, hint: 'مدرسة النيل')),
              ]),
              const SizedBox(height: 12),
              Text('مصروف الولد (اختياري)', style: kidsStyle(11, color: kKidsMuted)),
              const SizedBox(height: 6),
              KidsField(label: 'المبلغ', controller: allowanceCtrl, hint: '200', number: true),
              const SizedBox(height: 8),
              KidTwoWay(
                right: 'مصروف',
                left: 'التزام جاي',
                rightSelected: mode == Kid.allowanceExpense,
                onChanged: (isRight) => setSheetState(() =>
                    mode = isRight ? Kid.allowanceExpense : Kid.allowanceCommitment),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: CupertinoButton(
                  color: kKidsBlue,
                  borderRadius: BorderRadius.circular(14),
                  onPressed: () {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final allowance = double.tryParse(allowanceCtrl.text.trim());
                    final notifier = ref.read(fekraProvider.notifier);
                    if (existing == null) {
                      notifier.addKid(
                        name: name,
                        age: int.tryParse(ageCtrl.text.trim()),
                        school: schoolCtrl.text.trim(),
                        allowanceAmount: allowance,
                        allowanceMode: mode,
                      );
                    } else {
                      notifier.updateKid(existing.copyWith(
                        name: name,
                        age: int.tryParse(ageCtrl.text.trim()),
                        school: schoolCtrl.text.trim(),
                        allowanceAmount: allowance,
                        allowanceMode: mode,
                      ));
                    }
                    Navigator.of(ctx).pop();
                  },
                  child: Text('حفظ',
                      style: kidsStyle(14, weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class KidsField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final bool number;
  const KidsField(
      {super.key,
      required this.label,
      required this.controller,
      required this.hint,
      this.number = false});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: kidsStyle(11, color: kKidsMuted)),
          const SizedBox(height: 4),
          CupertinoTextField(
            controller: controller,
            placeholder: hint,
            keyboardType: number ? TextInputType.number : TextInputType.text,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            style: kidsStyle(12.5),
            placeholderStyle: kidsStyle(12.5, color: kKidsMuted),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kKidsLine),
            ),
          ),
        ],
      );
}

/// التحكم ثنائي الاتجاه اللي هو اختاره: اختيار واحد بس، والافتراضي متظبط.
class KidTwoWay extends StatelessWidget {
  final String right;
  final String left;
  final bool rightSelected;
  final ValueChanged<bool>? onChanged;
  const KidTwoWay({
    super.key,
    required this.right,
    required this.left,
    required this.rightSelected,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Expanded(child: _half(right, rightSelected, () => onChanged?.call(true))),
          Expanded(child: _half(left, !rightSelected, () => onChanged?.call(false))),
        ]),
      );

  Widget _half(String label, bool selected, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6)]
                : null,
          ),
          child: Center(
            child: Text(label,
                style: kidsStyle(11.5,
                    weight: FontWeight.w700, color: selected ? kKidsInk : kKidsMuted)),
          ),
        ),
      );
}
