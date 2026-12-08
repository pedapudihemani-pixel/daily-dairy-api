import 'package:intl/intl.dart';

class AppFormatters {
  static String rupees(int paise, {bool showSign = false}) {
    final absRupees = paise.abs() / 100.0;
    final hasDecimals = paise.abs() % 100 != 0;
    final formatted = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: hasDecimals ? 2 : 0,
    ).format(absRupees);

    if (paise < 0) return '-$formatted';
    if (showSign && paise > 0) return '+$formatted';
    return formatted;
  }

  static String shortDate(String yyyyMmDd) {
    try {
      final dt = DateTime.parse(yyyyMmDd);
      return DateFormat('EEE, d MMM').format(dt);
    } catch (_) {
      return yyyyMmDd;
    }
  }

  static String frequencyLabel(String freq, List<int> weekdays) {
    switch (freq) {
      case 'daily':
        return 'Daily';
      case 'alternate':
        return 'Alternate Days';
      case 'weekdays':
        const names = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
        final list = weekdays.map((d) => names[d] ?? '$d').join(', ');
        return 'Weekdays ($list)';
      default:
        return freq;
    }
  }
}
