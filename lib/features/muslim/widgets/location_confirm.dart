import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/muslim_settings_model.dart';
import '../providers/muslim_provider.dart';

/// A city list with a search box. Picking one confirms the location.
Future<void> showCityPickerSheet(BuildContext context, MuslimNotifier notifier) {
  final theme = Theme.of(context);
  var query = '';
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: StatefulBuilder(
        builder: (ctx, setSt) {
          final cities = CityPreset.presets
              .where((c) => query.isEmpty || c.name.contains(query) || c.country.contains(query))
              .toList();
          return Material(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Container(
            height: MediaQuery.of(ctx).size.height * 0.75,
            padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('اختار مدينتك لحساب مواقيت الأذان:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: theme.colorScheme.onSurface)),
                const SizedBox(height: 10),
                CupertinoSearchTextField(
                  placeholder: 'ابحث عن مدينة أو دولة',
                  onChanged: (v) => setSt(() => query = v.trim()),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.separated(
                    itemCount: cities.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: theme.colorScheme.outlineVariant),
                    itemBuilder: (context, i) {
                      final c = cities[i];
                      return ListTile(
                        leading: const Icon(CupertinoIcons.location_solid, color: Color(0xFF10B981)),
                        title: Text(c.name, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: theme.colorScheme.onSurface)),
                        subtitle: Text(c.country, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                        onTap: () {
                          notifier.selectCity(c);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
            ),
          );
        },
      ),
    ),
  );
}

/// Asks the user to confirm where they are. Allowing location reads the phone's
/// position; refusing, or a phone with location off, leads to picking a city.
/// Either way the answer is stored and the result says which place is used.
Future<void> showLocationConfirm(BuildContext context, MuslimNotifier notifier) async {
  final useGps = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: const Text('أكد موقعك'),
      content: const Text(
        'مواقيت الأذان بتتحسب حسب مكانك بالظبط، والوقت بيتظبط حسب بلدك. تسمح لفكرة تعرف موقعك؟',
        textAlign: TextAlign.right,
      ),
      actions: [
        CupertinoDialogAction(onPressed: () => Navigator.pop(ctx, false), child: const Text('هختار مدينتي بإيدي')),
        CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx, true), child: const Text('تأكيد موقعي')),
      ],
    ),
  );
  if (useGps == null || !context.mounted) return;

  if (useGps) {
    final ok = await notifier.detectAndApplyLocation();
    if (!context.mounted) return;
    if (ok) {
      final city = notifier.current.cityName;
      final accepted = await showCupertinoDialog<bool>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('الموقع المستخدم'),
          content: Text('هنحسب مواقيت الأذان على: $city', textAlign: TextAlign.right),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.pop(ctx, false), child: const Text('غيّرها')),
            CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx, true), child: const Text('تمام')),
          ],
        ),
      );
      if (accepted == true) {
        await notifier.confirmLocation();
        return;
      }
    } else {
      await showCupertinoDialog<void>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('مقدرتش أعرف موقعك'),
          content: const Text(
            'الإذن مرفوض أو الموقع مقفول على الموبايل. اختار مدينتك وهنحسب المواقيت عليها.',
            textAlign: TextAlign.right,
          ),
          actions: [
            CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx), child: const Text('اختار مدينة')),
          ],
        ),
      );
    }
    if (!context.mounted) return;
  }
  await showCityPickerSheet(context, notifier);
}
