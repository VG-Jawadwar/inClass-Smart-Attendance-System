/// Centralized date/time conversion helpers:
/// - Write dates to MongoDB in ISO 8601 UTC format (e.g. `2026-08-29T13:19:48.912Z`).
/// - Parse dates from MongoDB (BSON `DateTime` or ISO string) into IST (`UTC+05:30`) wall-clock `DateTime`.
class DateTimeUtils {
  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  /// Current time in IST wall-clock `DateTime`.
  static DateTime nowIst() {
    final ist = DateTime.now().toUtc().add(istOffset);
    return DateTime(
      ist.year,
      ist.month,
      ist.day,
      ist.hour,
      ist.minute,
      ist.second,
      ist.millisecond,
      ist.microsecond,
    );
  }

  /// Parses a MongoDB `DateTime` or ISO-8601 string and converts it to IST (`UTC+05:30`).
  static DateTime parseToIst(dynamic raw, {DateTime? fallback}) {
    if (raw == null) return fallback ?? nowIst();

    DateTime? parsed;
    if (raw is DateTime) {
      parsed = raw;
    } else {
      var str = raw.toString().trim();
      if (str.isEmpty) return fallback ?? nowIst();
      // Handle accidental wrapper strings like ISODate('...')
      if (str.startsWith('ISODate(') && str.endsWith(')')) {
        str = str.substring(8, str.length - 1).replaceAll("'", '').replaceAll('"', '').trim();
      }
      parsed = DateTime.tryParse(str);
    }

    if (parsed == null) return fallback ?? nowIst();

    final utc = parsed.isUtc ? parsed : parsed.toUtc();
    final ist = utc.add(istOffset);
    return DateTime(
      ist.year,
      ist.month,
      ist.day,
      ist.hour,
      ist.minute,
      ist.second,
      ist.millisecond,
      ist.microsecond,
    );
  }

  /// Converts an IST wall-clock `DateTime` (or UTC `DateTime`) to an ISO-8601 UTC string for MongoDB.
  static String toIsoUtcString(DateTime dt) {
    if (dt.isUtc) {
      return dt.toIso8601String();
    }
    final utc = DateTime.utc(
      dt.year,
      dt.month,
      dt.day,
      dt.hour,
      dt.minute,
      dt.second,
      dt.millisecond,
      dt.microsecond,
    ).subtract(istOffset);
    return utc.toIso8601String();
  }
}
