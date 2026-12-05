/// Egyptian mobile numbers: +20 followed by 1[0125] and 8 more digits.
class EgyptPhone {
  /// Returns E.164 (+201XXXXXXXXX) or null when [raw] is not a valid Egyptian mobile.
  static String? normalize(String raw) {
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('0020')) d = d.substring(4);
    if (d.startsWith('20') && d.length == 12) d = d.substring(2);
    if (d.startsWith('0')) d = d.substring(1);
    if (!RegExp(r'^1[0125][0-9]{8}$').hasMatch(d)) return null;
    return '+20$d';
  }

  /// "+201012345678" -> "0101 234 5678"-style display, for confirmation text.
  static String display(String e164) {
    final d = e164.replaceFirst('+20', '0');
    if (d.length != 11) return e164;
    return '${d.substring(0, 4)} ${d.substring(4, 7)} ${d.substring(7)}';
  }
}
