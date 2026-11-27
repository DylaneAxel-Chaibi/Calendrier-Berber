/// Amazigh (Kabyle) calendar date with conversion to and from Gregorian.
///
/// Rules:
///  * 1 Yennayer == January 12 (Gregorian).
///  * Kabyle year == Gregorian year + 950 (12 Jan 2026 == 1 Yennayer 2976).
///  * A Kabyle year starts on 12 Jan of Gregorian year G and ends on 11 Jan of
///    G + 1. It is a leap year (366 days) exactly when that span contains
///    February 29, i.e. when G is a Gregorian leap year. The extra day is
///    Furar 29.
///  * Dates are calendar dates: time-of-day and time zone are ignored.
class KabyleDate implements Comparable<KabyleDate> {
  /// Kabyle year = Gregorian year + [yearOffset].
  static const int yearOffset = 950;

  /// Gregorian month/day on which 1 Yennayer falls.
  static const int yennayerGregorianMonth = 1;
  static const int yennayerGregorianDay = 12;

  static const List<String> monthNames = <String>[
    'Yennayer',
    'Furar',
    'Meɣres',
    'Yebrir',
    'Mayyu',
    'Yunyu',
    'Yulyu',
    'Ɣuct',
    'Ctember',
    'Tuber',
    'Wamber',
    'Dujembeṛ',
  ];

  /// Day names indexed from Sunday (0) to Saturday (6).
  static const List<String> dayNames = <String>[
    'Acer',
    'Arim',
    'Aram',
    'Ahad',
    'Amhad',
    'Sem',
    'Sed',
  ];

  static const List<int> _monthLengths = <int>[
    31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31, //
  ];

  static final RegExp _formatTokens =
      RegExp(r"'[^']*'|yyyy|yy|MMMM|MMM|MM|M|dd|d|EEEE|EEE");

  final int year;
  final int month; // 1..12
  final int day; // 1..daysInMonth

  /// Creates a validated Kabyle date. Throws [ArgumentError] if invalid.
  KabyleDate(this.year, this.month, this.day) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Must be between 1 and 12');
    }
    final int max = daysInMonthOf(year, month);
    if (day < 1 || day > max) {
      throw ArgumentError.value(
          day, 'day', 'Must be between 1 and $max for ${monthNames[month - 1]} $year');
    }
  }

  /// Converts a Gregorian [date] (only y/m/d are used) to a Kabyle date.
  factory KabyleDate.fromGregorian(DateTime date) {
    final DateTime d = DateTime.utc(date.year, date.month, date.day);
    int gregorianStartYear = date.year;
    if (d.isBefore(DateTime.utc(
        gregorianStartYear, yennayerGregorianMonth, yennayerGregorianDay))) {
      gregorianStartYear -= 1;
    }
    final DateTime start = DateTime.utc(
        gregorianStartYear, yennayerGregorianMonth, yennayerGregorianDay);
    int remaining = d.difference(start).inDays;
    final int kabyleYear = gregorianStartYear + yearOffset;

    int m = 1;
    while (remaining >= daysInMonthOf(kabyleYear, m)) {
      remaining -= daysInMonthOf(kabyleYear, m);
      m++;
    }
    return KabyleDate(kabyleYear, m, remaining + 1);
  }

  /// Current date in the Kabyle calendar (device local date).
  factory KabyleDate.now() => KabyleDate.fromGregorian(DateTime.now());

  /// Converts to a Gregorian [DateTime] at local midnight.
  DateTime toGregorian() {
    final int gregorianStartYear = year - yearOffset;
    return DateTime(
      gregorianStartYear,
      yennayerGregorianMonth,
      yennayerGregorianDay + dayOfYear - 1,
    );
  }

  /// Whether Kabyle [kabyleYear] has 366 days (Furar has 29 days).
  static bool isLeapYear(int kabyleYear) {
    final int g = kabyleYear - yearOffset;
    return (g % 4 == 0 && g % 100 != 0) || g % 400 == 0;
  }

  /// Number of days in [month] (1..12) of Kabyle [year].
  static int daysInMonthOf(int year, int month) {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Must be between 1 and 12');
    }
    if (month == 2 && isLeapYear(year)) return 29;
    return _monthLengths[month - 1];
  }

  /// Number of days in this date's month.
  int daysInMonth() => daysInMonthOf(year, month);

  /// Number of days in this date's year (365 or 366).
  int get daysInYear => isLeap ? 366 : 365;

  bool get isLeap => isLeapYear(year);

  /// 1-based day number within the Kabyle year.
  int get dayOfYear {
    int total = day;
    for (int m = 1; m < month; m++) {
      total += daysInMonthOf(year, m);
    }
    return total;
  }

  /// True on 1 Yennayer (Amazigh New Year).
  bool get isYennayer => month == 1 && day == 1;

  /// ISO weekday: 1 = Monday ... 7 = Sunday.
  int get weekday => toGregorian().weekday;

  String get monthName => monthNames[month - 1];

  String get weekdayName => dayNames[weekday % 7];

  KabyleDate addDays(int days) {
    final DateTime g = toGregorian();
    return KabyleDate.fromGregorian(DateTime(g.year, g.month, g.day + days));
  }

  /// Whole days from [other] to this date (positive if this is later).
  int differenceInDays(KabyleDate other) {
    final DateTime a = toGregorian();
    final DateTime b = other.toGregorian();
    return DateTime.utc(a.year, a.month, a.day)
        .difference(DateTime.utc(b.year, b.month, b.day))
        .inDays;
  }

  KabyleDate copyWith({int? year, int? month, int? day}) =>
      KabyleDate(year ?? this.year, month ?? this.month, day ?? this.day);

  /// Formats using these tokens (wrap literals in single quotes):
  /// yyyy, yy, MMMM (name), MMM (3 letters), MM, M, dd, d, EEEE, EEE.
  ///
  /// Example: `format("EEEE d MMMM yyyy")` -> "Lexmis 12 Yennayer 2976".
  String format(String pattern) {
    return pattern.replaceAllMapped(_formatTokens, (Match m) {
      final String t = m[0]!;
      switch (t) {
        case 'yyyy':
          return year.toString().padLeft(4, '0');
        case 'yy':
          return (year % 100).toString().padLeft(2, '0');
        case 'MMMM':
          return monthName;
        case 'MMM':
          final List<String> chars = monthName.split('');
          return chars.take(3).join();
        case 'MM':
          return month.toString().padLeft(2, '0');
        case 'M':
          return month.toString();
        case 'dd':
          return day.toString().padLeft(2, '0');
        case 'd':
          return day.toString();
        case 'EEEE':
          return weekdayName;
        case 'EEE':
          return weekdayName.split('').take(3).join();
        default:
          if (t == "''") return "'";
          return t.substring(1, t.length - 1);
      }
    });
  }

  /// e.g. "12 Yennayer 2976".
  String toFormattedString() => format('d MMMM yyyy');

  /// e.g. "Lexmis 12 Yennayer 2976".
  String toLongString() => format('EEEE d MMMM yyyy');

  /// e.g. "2976-01-12".
  String toIsoLikeString() => format('yyyy-MM-dd');

  @override
  String toString() => toFormattedString();

  @override
  int compareTo(KabyleDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  bool isBefore(KabyleDate other) => compareTo(other) < 0;
  bool isAfter(KabyleDate other) => compareTo(other) > 0;

  bool operator <(KabyleDate other) => compareTo(other) < 0;
  bool operator <=(KabyleDate other) => compareTo(other) <= 0;
  bool operator >(KabyleDate other) => compareTo(other) > 0;
  bool operator >=(KabyleDate other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KabyleDate &&
          other.year == year &&
          other.month == month &&
          other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);
}