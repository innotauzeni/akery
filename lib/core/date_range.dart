/// Reporting periods. Ranges are [from, to) – `to` is exclusive.
enum Period { today, week, month }

class DateSpan {
  final DateTime from;
  final DateTime to;
  const DateSpan(this.from, this.to);
}

/// Today = midnight to midnight. Week = Monday to next Monday.
/// Month = 1st to 1st of next month.
DateSpan spanFor(Period p, DateTime now) {
  switch (p) {
    case Period.today:
      return DateSpan(DateTime(now.year, now.month, now.day),
          DateTime(now.year, now.month, now.day + 1));
    case Period.week:
      final monday = now.day - (now.weekday - DateTime.monday);
      return DateSpan(DateTime(now.year, now.month, monday),
          DateTime(now.year, now.month, monday + 7));
    case Period.month:
      return DateSpan(DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1));
  }
}

String periodLabel(Period p) => switch (p) {
      Period.today => 'Today',
      Period.week => 'This week',
      Period.month => 'This month',
    };

/// The period just before [p]: yesterday, last week, last month.
DateSpan previousSpanFor(Period p, DateTime now) {
  final cur = spanFor(p, now);
  switch (p) {
    case Period.today:
      return DateSpan(DateTime(cur.from.year, cur.from.month, cur.from.day - 1), cur.from);
    case Period.week:
      return DateSpan(DateTime(cur.from.year, cur.from.month, cur.from.day - 7), cur.from);
    case Period.month:
      return DateSpan(DateTime(cur.from.year, cur.from.month - 1, 1), cur.from);
  }
}

String previousLabel(Period p) => switch (p) {
      Period.today => 'yesterday',
      Period.week => 'last week',
      Period.month => 'last month',
    };

/// % change from [previous] to [current]. Null when there is nothing to compare.
double? percentChange(int current, int previous) {
  if (previous <= 0) return null;
  return (current - previous) / previous * 100;
}
