/// موك الخزنة: ٤ شاشات للعرض بس، مش موصولة بأي حاجة ومش بتتخزن في الحالة.
/// بيتصور من test/vault_mock_render_test.dart.
import 'package:flutter/material.dart';

const Color _ink = Color(0xFF1A1D21);
const Color _muted = Color(0xFF6B7280);
const Color _line = Color(0xFFE5E7EB);
const Color _blue = Color(0xFF007AFF);
const Color _bg = Color(0xFFF7F8FA);
const Color _amber = Color(0xFFB45309);
const Color _amberBg = Color(0xFFFFF7ED);
const Color _amberLine = Color(0xFFFED7AA);
const Color _red = Color(0xFFB91C1C);

TextStyle _s(double size, {FontWeight weight = FontWeight.w600, Color color = _ink}) =>
    TextStyle(fontFamily: 'Cairo', fontSize: size, fontWeight: weight, color: color);

Widget _shell(Widget body) => Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(backgroundColor: _bg, body: SafeArea(child: body)),
    );

Widget _header({required String title, Widget? left, bool back = true}) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Row(
        children: [
          if (back)
            const Icon(Icons.chevron_left, size: 24, color: _ink)
          else
            const SizedBox(width: 17),
          Expanded(
            child: Center(
              child: Text(title,
                  style: _s(17, weight: FontWeight.w800)),
            ),
          ),
          left ?? const SizedBox(width: 17),
        ],
      ),
    );

Widget _card({required Widget child, EdgeInsets? padding}) => Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: child,
    );

Widget _warnBox({
  required String title,
  required String body,
  IconData icon = Icons.smartphone,
}) =>
    Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _amberBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _amberLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _amber),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _s(12, weight: FontWeight.w800, color: _amber)),
                const SizedBox(height: 3),
                Text(body, style: _s(11, color: _amber, weight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );

class _EntryRow extends StatelessWidget {
  final String name;
  final String sub;
  final String letter;
  final Color color;

  const _EntryRow({
    required this.name,
    required this.sub,
    required this.letter,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => _card(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(letter,
                  style: _s(15, weight: FontWeight.w800, color: color)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: _s(13.5, weight: FontWeight.w700)),
                  const SizedBox(height: 1),
                  Text(sub, style: _s(11, color: _muted, weight: FontWeight.w500)),
                ],
              ),
            ),
            const Icon(Icons.chevron_left, size: 18, color: _muted),
          ],
        ),
      );
}

/// ١) قايمة الخزنة.
class VaultListMock extends StatelessWidget {
  const VaultListMock({super.key});

  @override
  Widget build(BuildContext context) => _shell(
        Column(
          children: [
            _header(
              title: 'الخزنة',
              left: Row(
                children: [
                  const Icon(Icons.add, size: 18, color: _blue),
                  const SizedBox(width: 4),
                  Text('جديد', style: _s(14, weight: FontWeight.w700, color: _blue)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.lock_outline, size: 13, color: Color(0xFF166534)),
                            const SizedBox(width: 4),
                            Text('مفتوحة دلوقتي',
                                style: _s(10.5, weight: FontWeight.w700, color: const Color(0xFF166534))),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text('4 مدخلات', style: _s(11, color: _muted, weight: FontWeight.w500)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _warnBox(
                    title: 'كل حاجة هنا على الموبايل بس',
                    body: 'مفيش نسخة على السيرفر ولا في الكلاود. اللي بتحفظه هنا مش بيطلع من الجهاز.',
                  ),
                  const SizedBox(height: 8),
                  _warnBox(
                    title: 'لو غيّرت الموبايل أو مسحت التطبيق، مش هترجع',
                    body: 'المدخلات بتتمسح مع التطبيق. مفيش استرجاع، ومفيش نسخة احتياطية.',
                    icon: Icons.warning_amber_rounded,
                  ),
                  const SizedBox(height: 12),
                  const _EntryRow(
                    name: 'فيسبوك',
                    sub: 'mostafa@••••.com',
                    letter: 'ف',
                    color: Color(0xFF1877F2),
                  ),
                  const SizedBox(height: 8),
                  const _EntryRow(
                    name: 'جيميل',
                    sub: 'mostafa@example.com',
                    letter: 'ج',
                    color: Color(0xFFEA4335),
                  ),
                  const SizedBox(height: 8),
                  const _EntryRow(
                    name: 'انستجرام',
                    sub: 'mostafa_dev',
                    letter: 'إ',
                    color: Color(0xFFC13584),
                  ),
                  const SizedBox(height: 8),
                  const _EntryRow(
                    name: 'راوتر البيت',
                    sub: 'admin',
                    letter: 'ر',
                    color: Color(0xFF0F766E),
                  ),
                  const SizedBox(height: 14),
                  Text('الخزنة بتتقفل لوحدها لما تسيب التطبيق.',
                      style: _s(10.5, color: _muted, weight: FontWeight.w500)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// ٢) مدخل مفتوح.
class VaultEntryMock extends StatelessWidget {
  const VaultEntryMock({super.key});

  Widget _field(String label, Widget value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _s(11, color: _muted, weight: FontWeight.w500)),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _line),
            ),
            child: value,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) => _shell(
        Column(
          children: [
            _header(
              title: 'فيسبوك',
              left: const Icon(Icons.edit_outlined, size: 18, color: _ink),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                children: [
                  _card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _field(
                          'الإيميل أو اليوزر',
                          Row(
                            children: [
                              Expanded(
                                child: Text('mostafa@example.com',
                                    style: _s(13, weight: FontWeight.w600)),
                              ),
                              Text('انسخ',
                                  style: _s(11, weight: FontWeight.w700, color: _blue)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _field(
                          'الباسورد',
                          Row(
                            children: [
                              Expanded(
                                child: Text('••••••••••',
                                    style: _s(14, weight: FontWeight.w700)),
                              ),
                              const Icon(Icons.visibility_outlined, size: 17, color: _muted),
                              const SizedBox(width: 10),
                              Text('انسخ',
                                  style: _s(11, weight: FontWeight.w700, color: _blue)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _field(
                          'ملاحظة',
                          Text('الحساب الأساسي',
                              style: _s(12.5, color: _muted, weight: FontWeight.w500)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () {},
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _blue,
                        elevation: 0,
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text('انسخ الباسورد',
                          style: _s(14, weight: FontWeight.w700, color: Colors.white)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _line),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text('انسخ الإيميل',
                          style: _s(14, weight: FontWeight.w700, color: _ink)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Text('مسح المدخل',
                        style: _s(12.5, weight: FontWeight.w700, color: _red)),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.smartphone, size: 13, color: _muted),
                      const SizedBox(width: 5),
                      Text('محفوظ على الموبايل بس، مش على السيرفر.',
                          style: _s(10.5, color: _muted, weight: FontWeight.w500)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

/// ٣) إضافة مدخل.
class VaultAddMock extends StatelessWidget {
  const VaultAddMock({super.key});

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(t, style: _s(11.5, color: _muted, weight: FontWeight.w600)),
      );

  Widget _input(String text, {IconData? trailing, Color? color}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _line),
        ),
        child: Row(
          children: [
            Expanded(child: Text(text, style: _s(13, color: color ?? _ink))),
            if (trailing != null) Icon(trailing, size: 17, color: _blue),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: const Color(0xFFE9EBEF),
          body: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 14),
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: _bg,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                    ),
                    child: _addBody(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _addBody(BuildContext context) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                  color: const Color(0xFFD1D5DB), borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 8),
            _header(title: 'مدخل جديد', back: false, left: Text('إلغاء',
                style: _s(13, color: _muted, weight: FontWeight.w600))),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                children: [
                  _label('الاسم'),
                  _input('فيسبوك'),
                  const SizedBox(height: 12),
                  _label('الإيميل أو اليوزر'),
                  _input('mostafa@example.com'),
                  const SizedBox(height: 12),
                  _label('الباسورد'),
                  _input('••••••••••', trailing: Icons.autorenew_rounded),
                  const SizedBox(height: 4),
                  Text('دوس على العلامة عشان التطبيق يولّد باسورد قوي.',
                      style: _s(10, color: _muted, weight: FontWeight.w500)),
                  const SizedBox(height: 12),
                  _label('ملاحظة (اختياري)'),
                  _input('الحساب الأساسي', color: _muted),
                  const SizedBox(height: 16),
                  _warnBox(
                    title: 'قبل ما تحفظ، اعرف الحقيقتين دول',
                    body: 'المدخل بيتحفظ على الموبايل ده بس، ومش بيتبعت للسيرفر ولا للكلاود.\n'
                        'ولو غيّرت الموبايل أو مسحت التطبيق، المدخل مش هيرجع تاني. مفيش نسخة احتياطية.',
                    icon: Icons.warning_amber_rounded,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: _blue,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.check, size: 14, color: Colors.white),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('فهمت إن مفيش نسخة احتياطية، واحفظه على مسؤوليتي.',
                            style: _s(11.5, weight: FontWeight.w600)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () {},
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _blue,
                        elevation: 0,
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text('احفظ المدخل',
                          style: _s(14, weight: FontWeight.w700, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ],
      );
}

/// ٤) قفل الخزنة.
class VaultGateMock extends StatelessWidget {
  const VaultGateMock({super.key});

  @override
  Widget build(BuildContext context) => _shell(
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            children: [
              const Spacer(flex: 2),
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFDBE3FF)),
                ),
                child: const Icon(Icons.lock_outline, size: 40, color: Color(0xFF1E40AF)),
              ),
              const SizedBox(height: 18),
              Text('الخزنة مقفولة', style: _s(19, weight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('افتحها ببصمة الإصبع أو بوشك.',
                  textAlign: TextAlign.center,
                  style: _s(12, color: _muted, weight: FontWeight.w500)),
              const Spacer(flex: 2),
              SizedBox(
                height: 50,
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _blue,
                    elevation: 0,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.fingerprint, size: 22, color: Colors.white),
                      const SizedBox(width: 8),
                      Text('بصمة الإصبع',
                          style: _s(15, weight: FontWeight.w700, color: Colors.white)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 50,
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {},
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: _line),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.face, size: 22, color: _ink),
                  label: Text('بوشك',
                      style: _s(15, weight: FontWeight.w700, color: _ink)),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.smartphone, size: 13, color: _muted),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text('المفتاح على الموبايل بس، ومش بيطلع منه.',
                        style: _s(10.5, color: _muted, weight: FontWeight.w500)),
                  ),
                ],
              ),
              const Spacer(),
            ],
          ),
        ),
      );
}
