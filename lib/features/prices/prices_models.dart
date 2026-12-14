/// سعر الذهب والدولار ليوم واحد، محسوب على السيرفر ومخزّن لكل المستخدمين.
class PriceSnapshot {
  final DateTime day;
  final double goldUsdOz;
  final double usdEgp;
  final double gram24;
  final double gram21;
  final double gram18;
  final DateTime fetchedAt;

  const PriceSnapshot({
    required this.day,
    required this.goldUsdOz,
    required this.usdEgp,
    required this.gram24,
    required this.gram21,
    required this.gram18,
    required this.fetchedAt,
  });

  factory PriceSnapshot.fromRow(Map<String, dynamic> row) => PriceSnapshot(
        day: DateTime.parse(row['day'].toString()),
        goldUsdOz: (row['gold_usd_oz'] as num).toDouble(),
        usdEgp: (row['usd_egp'] as num).toDouble(),
        gram24: (row['gold_egp_gram_24'] as num).toDouble(),
        gram21: (row['gold_egp_gram_21'] as num).toDouble(),
        gram18: (row['gold_egp_gram_18'] as num).toDouble(),
        fetchedAt: DateTime.parse(row['fetched_at'].toString()).toLocal(),
      );

  /// 6,400
  static String thousands(double value) {
    final text = value.toStringAsFixed(0);
    final out = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) out.write(',');
      out.write(text[i]);
    }
    return out.toString();
  }

  String get dollarLabel => usdEgp.toStringAsFixed(2);
}
