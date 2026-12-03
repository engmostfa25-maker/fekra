import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/fekra_models.dart';
import '../../providers/fekra_provider.dart';

/// Real CSV export: writes the user's transactions and events to a UTF-8
/// (BOM) CSV so Arabic opens correctly in Excel, then opens the share sheet.
class DataExport {
  DataExport._();

  static String _esc(String v) =>
      '"${v.replaceAll('"', '""')}"';

  static String _txType(TransactionType t) {
    switch (t) {
      case TransactionType.expense:
        return 'مصروف';
      case TransactionType.income:
        return 'دخل';
      case TransactionType.personLent:
        return 'سلفة لشخص';
      case TransactionType.personBorrowed:
        return 'استلفت من شخص';
      case TransactionType.goalDeposit:
        return 'إيداع هدف';
    }
  }

  /// Full CSV text: transactions section then events section.
  static String buildCsv(FekraState s) {
    final df = DateFormat('yyyy-MM-dd HH:mm');
    final b = StringBuffer()
      ..writeln('المعاملات')
      ..writeln('النوع,المبلغ,العملة,التصنيف,الوصف,الشخص,التاريخ');
    for (final t in s.transactions) {
      b.writeln([
        _esc(_txType(t.type)),
        t.amount.toStringAsFixed(2),
        _esc(s.profile.currency),
        _esc(t.category),
        _esc(t.description),
        _esc(t.personName ?? ''),
        _esc(df.format(t.date)),
      ].join(','));
    }
    b
      ..writeln()
      ..writeln('المواعيد')
      ..writeln('العنوان,البداية,النهاية,منتهي');
    for (final e in s.events) {
      b.writeln([
        _esc(e.title),
        _esc(df.format(e.startTime)),
        _esc(df.format(e.endTime)),
        e.isCompleted ? 'نعم' : 'لا',
      ].join(','));
    }
    return b.toString();
  }

  /// Write the CSV and open the system share sheet. Returns false when the
  /// platform cannot share (web) so the caller can say so.
  static Future<bool> exportAndShare(FekraState s) async {
    if (kIsWeb) return false;
    try {
      final dir = await getTemporaryDirectory();
      final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
      final file = File('${dir.path}/fekra-export-$stamp.csv');
      // BOM makes Excel detect UTF-8 so Arabic renders correctly.
      await file.writeAsString('\uFEFF${buildCsv(s)}', flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'text/csv')],
        text: 'تصدير بيانات فكرة',
      );
      return true;
    } catch (e) {
      debugPrint('DataExport failed: $e');
      return false;
    }
  }
}
