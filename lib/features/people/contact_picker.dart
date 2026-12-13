import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

import '../auth/services/phone_format.dart';

/// جهة اتصال اختارها المستخدم من موبايله.
class PickedContact {
  final String name;
  final String phone;
  const PickedContact({required this.name, required this.phone});
}

/// بيرجّع الرقم بالشكل اللي بنكتبه في دفتر الناس: 01xxxxxxxxx.
/// لو الرقم مش مصري أو مش موبايل، بنسيب أرقامه زي ما هي.
String localPhoneFromContact(String raw) {
  final e164 = EgyptPhone.normalize(raw);
  if (e164 == null) return raw.replaceAll(RegExp(r'[^0-9+]'), '');
  return '0${e164.substring(3)}';
}

/// نفس القناة اللي شاشة المايك بتستخدمها لفتح إعدادات التطبيق.
const MethodChannel _settingsChannel = MethodChannel('com.fekra.app/mic_permission');

/// بتفتح شاشة إعدادات التطبيق عند إذن جهات الاتصال، عشان لو رفض
/// "متسألش تاني" يبقى قدامه طريق يفتحه بنفسه.
Future<void> _openAppSettings() async {
  try {
    await _settingsChannel.invokeMethod('openAppSettings');
  } catch (_) {}
}

/// إذن جهات الاتصال بيتطلب هنا بس، ولما المستخدم يدوس الزرار.
/// لو رفض، بنشرحله ونديله تلات طرق: يجرّب تاني، يفتح الإعدادات، أو يكتب الرقم بنفسه.
Future<bool?> _showDeniedDialog(BuildContext context) {
  return showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('محتاجين إذن جهات الاتصال'),
      content: const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'عشان نجيب الاسم والرقم من موبايلك، فكرة محتاج إذن جهات الاتصال. '
          'لو مش عايز، عادي: اكتب الرقم بإيدك والزرار شغال زي ما هو.',
          style: TextStyle(fontSize: 13, fontFamily: 'Cairo'),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('اكتب الرقم بنفسي'),
        ),
        CupertinoDialogAction(
          onPressed: () {
            Navigator.pop(ctx);
            _openAppSettings();
          },
          child: const Text('افتح إعدادات الموبايل'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('جرّب تاني'),
        ),
      ],
    ),
  );
}

/// الإذن ماشي بس قراية القايمة نفسها فشلت: رسالة مختلفة، عشان ميبقاش
/// المستخدم فاكر إن الإذن هو المشكلة وهو واخده.
Future<void> _showReadFailedDialog(BuildContext context) {
  return showCupertinoDialog<void>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('معرفناش نقرا جهات الاتصال'),
      content: const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'الإذن موجود، بس الموبايل ما رجّعش القايمة. اقفل التطبيق وافتحه تاني، '
          'أو اكتب الرقم بإيدك دلوقتي.',
          style: TextStyle(fontSize: 13, fontFamily: 'Cairo'),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () {
            Navigator.pop(ctx);
            _openAppSettings();
          },
          child: const Text('افتح إعدادات الموبايل'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('اكتب الرقم بنفسي'),
        ),
      ],
    ),
  );
}

/// بتفتح جهات اتصال الموبايل وترجّع اللي المستخدم اختاره، أو null لو قفل.
Future<PickedContact?> pickContactFromDevice(BuildContext context) async {
  for (var attempt = 0; attempt < 2; attempt++) {
    var granted = false;
    try {
      granted = await FlutterContacts.requestPermission(readonly: true);
    } catch (_) {
      granted = false;
    }
    if (!granted) {
      if (!context.mounted) return null;
      final retry = await _showDeniedDialog(context);
      if (retry != true) return null;
      continue;
    }

    List<Contact> raw = const [];
    try {
      raw = await FlutterContacts.getContacts(withProperties: true, withPhoto: false);
    } catch (_) {
      if (!context.mounted) return null;
      await _showReadFailedDialog(context);
      return null;
    }

    final seen = <String>{};
    final contacts = <PickedContact>[];
    for (final c in raw) {
      final phones = c.phones.where((p) => p.number.trim().isNotEmpty);
      if (phones.isEmpty) continue;
      final phone = localPhoneFromContact(phones.first.number);
      if (phone.isEmpty || !seen.add(phone)) continue;
      contacts.add(PickedContact(name: c.displayName.trim(), phone: phone));
    }
    contacts.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    if (!context.mounted) return null;
    if (contacts.isEmpty) {
      await showCupertinoDialog<void>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('مفيش أرقام في جهات الاتصال'),
          content: const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
                'الإذن موجود، بس مفيش ولا جهة اتصال فيها رقم على الموبايل. '
                'لو عندك أرقام محفوظة في حساب جوجل، اتأكد إن مزامنة جهات الاتصال شغالة. '
                'وتقدر تكتب الرقم بإيدك عادي.',
                style: TextStyle(fontSize: 13, fontFamily: 'Cairo')),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () {
                Navigator.pop(ctx);
                _openAppSettings();
              },
              child: const Text('افتح إعدادات الموبايل'),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(ctx),
              child: const Text('تمام'),
            ),
          ],
        ),
      );
      return null;
    }

    return showModalBottomSheet<PickedContact>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ContactPickerSheet(contacts: contacts),
    );
  }
  return null;
}

/// قايمة جهات الاتصال ببحث. بتاخد القايمة جاهزة عشان تتعرض في المعاينة
/// كمان من غير الموبايل.
class ContactPickerSheet extends StatefulWidget {
  final List<PickedContact> contacts;

  const ContactPickerSheet({Key? key, required this.contacts}) : super(key: key);

  @override
  State<ContactPickerSheet> createState() => _ContactPickerSheetState();
}

class _ContactPickerSheetState extends State<ContactPickerSheet> {
  final _search = TextEditingController();
  late List<PickedContact> _visible = widget.contacts;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _filter(String q) {
    final query = q.trim();
    setState(() {
      _visible = query.isEmpty
          ? widget.contacts
          : widget.contacts
              .where((c) =>
                  c.name.contains(query) ||
                  c.phone.replaceAll(' ', '').contains(query.replaceAll(' ', '')))
              .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: onSurface.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Text('اختار من جهات الاتصال',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Cairo',
                          color: onSurface)),
                  const Spacer(),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minSize: 0,
                    onPressed: () => Navigator.pop(context),
                    child: Icon(CupertinoIcons.xmark, size: 18, color: muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CupertinoTextField(
                controller: _search,
                onChanged: _filter,
                placeholder: 'دوّر بالاسم أو الرقم',
                prefix: const Padding(
                  padding: EdgeInsets.only(left: 8, right: 4),
                  child: Icon(CupertinoIcons.search, size: 16, color: Color(0xFF8E8E93)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _visible.isEmpty
                  ? Center(
                      child: Text('مفيش نتايج',
                          style: TextStyle(fontFamily: 'Cairo', color: muted)),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                      itemCount: _visible.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: onSurface.withValues(alpha: 0.06),
                      ),
                      itemBuilder: (context, i) {
                        final c = _visible[i];
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: const Color(0xFF007AFF).withValues(alpha: 0.12),
                            child: Text(
                              c.name.isEmpty ? '؟' : c.name.characters.first,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontFamily: 'Cairo',
                                  color: Color(0xFF007AFF)),
                            ),
                          ),
                          title: Text(
                            c.name.isEmpty ? c.phone : c.name,
                            style: TextStyle(
                                fontSize: 13.5,
                                fontFamily: 'Cairo',
                                color: onSurface,
                                fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            c.phone,
                            style: TextStyle(
                                fontSize: 11.5,
                                fontFamily: 'Cairo',
                                color: muted),
                          ),
                          onTap: () => Navigator.pop(context, c),
                        );
                      },
                    ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
