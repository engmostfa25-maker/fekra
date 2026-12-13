import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bank/wallet transaction detection WITHOUT SMS permission (Play rejects
/// READ_SMS for this use case). Instead, a NotificationListenerService reads
/// notifications posted by the bank apps the user picked, and everything is
/// parsed on-device. Raw notification text never leaves the phone; only a
/// confirmed transaction enters the user's own data.
class BankNotification {
  final String pkg;
  final String title;
  final String body;
  final DateTime at;

  const BankNotification({
    required this.pkg,
    required this.title,
    required this.body,
    required this.at,
  });

  factory BankNotification.fromJson(Map<String, dynamic> m) => BankNotification(
        pkg: m['pkg'] as String? ?? '',
        title: m['title'] as String? ?? '',
        body: m['body'] as String? ?? '',
        at: DateTime.fromMillisecondsSinceEpoch(m['ts'] as int? ?? 0),
      );
}

class ParsedBankTransaction {
  final double amount;
  final bool isExpense;
  final String counterparty;
  final String rawText;

  const ParsedBankTransaction({
    required this.amount,
    required this.isExpense,
    required this.counterparty,
    required this.rawText,
  });
}

class BankNotificationService {
  BankNotificationService._();

  static const _channel = MethodChannel('com.fekra.app/bank_listener');
  static const _events = EventChannel('com.fekra.app/bank_notif_events');

  /// Bank display name -> candidate Android package names.
  static const Map<String, List<String>> bankPackages = {
    'إنستاباي': ['com.egyptianbanks.instapay'],
    'فودافون كاش': ['com.emeint.android.myservices'],
    'البنك الأهلي': ['com.ofss.obdx.and.nbe.com.eg'],
    'بنك CIB': ['com.CIB.Digital.MB', 'com.cibeg.ddc1.digitalbanking.live'],
    'بنك مصر': ['com.BanqueMisr.MobileBanking'],
    'فوري': ['com.fawry.myfawry'],
  };

  static String bankNameFor(String pkg) {
    for (final e in bankPackages.entries) {
      if (e.value.contains(pkg)) return e.key;
    }
    return pkg;
  }

  static Future<bool> isListenerEnabled() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('isEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openListenerSettings() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('openSettings');
    } catch (_) {}
  }

  /// Push the union of packages for the chosen bank names to the native
  /// listener. An empty list disables watching entirely.
  static Future<void> syncWatchedPackages(List<String> bankNames) async {
    if (kIsWeb) return;
    final pkgs = <String>{
      for (final name in bankNames) ...(bankPackages[name] ?? const []),
    }.toList();
    try {
      await _channel.invokeMethod('setWatched', pkgs);
    } catch (_) {}
  }

  /// Live stream of bank notifications while the app is running.
  static Stream<BankNotification> stream() {
    if (kIsWeb) return const Stream.empty();
    return _events.receiveBroadcastStream().map((e) {
      try {
        return BankNotification.fromJson(
            jsonDecode(e as String) as Map<String, dynamic>);
      } catch (_) {
        return null;
      }
    }).where((n) => n != null).cast<BankNotification>();
  }

  /// Notifications that arrived while the app was dead.
  static Future<List<BankNotification>> drainQueue() async {
    if (kIsWeb) return const [];
    try {
      final list = await _channel.invokeMethod<List<dynamic>>('drainQueue');
      return (list ?? const [])
          .map((e) {
            try {
              return BankNotification.fromJson(
                  jsonDecode(e as String) as Map<String, dynamic>);
            } catch (_) {
              return null;
            }
          })
          .whereType<BankNotification>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static const _num = r'\d{1,3}(?:[,\u060C]\d{3})*(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?';
  static const _cur = 'جنيه|جنية|ج\.م|جم|EGP|egp|Egp|L\.E|LE';

  // Amount before currency (Arabic style) or currency before amount
  // (English style: "EGP 1,250.00").
  // (?![\\p{L}]): العملة لازم تكون كلمة لوحدها. "500 جمعية" كانت بتتقرا
  // 500 جم، و"5 LEFT" كانت بتتقرا 5 LE.
  static final _amountRe =
      RegExp('($_num)\\s*(?:$_cur)(?![\\p{L}])', unicode: true);
  static final _amountRe2 =
      RegExp('(?<![\\p{L}])(?:$_cur)\\s*($_num)', unicode: true);

  static const _expenseWords = [
    'خصم',
    'تم خصم',
    'سحب',
    'شراء',
    'دفع',
    'سداد',
    'تحويل إلى',
    'تحويل الى',
    'debited',
    'debit',
    'purchase',
    'withdrawal',
    'payment',
    'spent',
    'sent to',
  ];

  static const _incomeWords = [
    'إيداع',
    'ايداع',
    'إضافة رصيد',
    'اضافة',
    'استلمت',
    'استلام',
    'تحويل من',
    'credited',
    'credit',
    'deposit',
    'received',
    'refund',
    'مرتجع',
  ];

  static final _counterpartyRe = RegExp(
    r'(?:من|إلى|الى|from|to)\s+([^\n,.،؛]{2,40})',
    caseSensitive: false,
  );

  /// الأرقام الهندية (١٢٠٠) والفاصلة العربية بتتحول لأرقام عادية. قبل كده
  /// "تم خصم ١٢٠٠ جنيه" كانت بتتجاهل وماحدش بيعرف إن في عملية فاتت.
  static String _westernDigits(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x0660 && r <= 0x0669) {
        b.writeCharCode(0x30 + r - 0x0660);
      } else if (r >= 0x06F0 && r <= 0x06F9) {
        b.writeCharCode(0x30 + r - 0x06F0);
      } else if (r == 0x066B) {
        b.write('.');
      } else if (r == 0x066C) {
        b.write(',');
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  /// أول مبلغ في النص مش مسبوق بكلمة رصيد. قبل كده "رصيدك الحالي 5,000 جنيه.
  /// تم خصم 150 جنيه" كانت بتطلع مصروف 5000.
  static final _balanceBefore = RegExp(
    r'(?:رصيد\S*|المتاح|balance|available)\s*(?:الحالي|المتاح|هو|is|:)?\s*$',
    caseSensitive: false,
  );

  static RegExpMatch? _firstTransactionAmount(String text) {
    for (final re in [_amountRe, _amountRe2]) {
      for (final m in re.allMatches(text)) {
        final before = text.substring(0, m.start);
        if (_balanceBefore.hasMatch(before)) continue;
        return m;
      }
    }
    return null;
  }
  /// "تم تحويل 1,250 جنيه الى احمد": كلمة تحويل وبعدها الى بمسافة. قبل كده
  /// كنا بندور على "تحويل الى" ورا بعض بس، فالنص الطبيعي كان بيتجاهل.
  static final _transferTo = RegExp(r'تحويل[^\n]{0,40}?\s(?:إلى|الى)\s');

  /// Parse a notification's text into a transaction guess, or null when it
  /// does not look like a money movement. Heuristic by design: every parse is
  /// shown to the user for confirmation before it touches their data.
  static ParsedBankTransaction? parse(String text) {
    text = _westernDigits(text);
    final m = _firstTransactionAmount(text);
    if (m == null) return null;
    final amount =
        double.tryParse(m.group(1)!.replaceAll(RegExp(r'[,\u060C]'), ''));
    if (amount == null || amount <= 0) return null;

    final lower = text.toLowerCase();
    bool has(String w) => lower.contains(w.toLowerCase());
    final isExpense = _expenseWords.any(has) || _transferTo.hasMatch(text);
    final isIncome = _incomeWords.any(has);
    if (isExpense == isIncome) return null; // both or neither: not sure

    final cp = _counterpartyRe.firstMatch(text)?.group(1)?.trim() ?? '';
    return ParsedBankTransaction(
      amount: amount,
      isExpense: isExpense,
      counterparty: cp,
      rawText: text,
    );
  }
}
