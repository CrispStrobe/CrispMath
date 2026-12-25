// lib/engine/calc/calc_functions_applied.dart
//
// Dates, finance, geometry, uncertainty, chemistry and everyday formulas for
// the extended calculator language.

import 'dart:math' as math;

import '../polynomial.dart' show Rational;
import 'calc_constants.dart';
import 'calc_datasets.dart';
import 'calc_dates.dart';
import 'calc_evaluator.dart';
import 'calc_functions.dart';
import 'calc_functions_stats.dart';
import 'calc_number.dart';
import 'calc_units.dart';
import 'calc_value.dart';

UnitExpr _u(String name) => UnitExpr.of(CalcUnits.byName(name)!);

DateValue _date(CalcEnv env, List<CalcValue> a, int i, {bool now = false}) {
  if (i >= a.length) return env.resolve(now ? 'now' : 'today') as DateValue;
  return _asDate(a[i]);
}

DateValue _asDate(CalcValue v) {
  final p = v.plain;
  if (p is DateValue) return p;
  if (p is TextValue) {
    final d = parseDate(p.text);
    if (d != null) return d;
  }
  throw const CalcError('a date such as 2026-06-01 is required');
}

DateTime _dayOf(CalcValue v) {
  final t = _asDate(v).time;
  return DateTime.utc(t.year, t.month, t.day);
}

final List<CalcFunction> _dates = [
  fn('date', 'Dates', 'date(year[, month, day])', 'Build a date.', 'date(2026, 6, 1)', '2026-06-01', (env, a) {
    final y = asInt(a[0]), m = intArg(a, 1, 1), d = intArg(a, 2, 1);
    return parseDate('${'$y'.padLeft(4, '0')}-$m-$d') ?? (throw const CalcError('not a valid date'));
  }),
  fn('datetime', 'Dates', 'datetime(year[, month, day, hour, minute, second])', 'Build a date with a time. One argument alone is read as a Unix timestamp when it is above 9999.', 'datetime(2026, 6, 1, 14, 30)', '2026-06-01T14:30:00', (env, a) {
    if (a.length == 1 && asNum(a[0]).re.abs() > 9999) return _fromUnix(asNum(a[0]));
    final v = [for (var i = 0; i < 6; i++) intArg(a, i, i == 1 || i == 2 ? 1 : 0)];
    String two(int n) => '$n'.padLeft(2, '0');
    return parseDate('${'${v[0]}'.padLeft(4, '0')}-${v[1]}-${v[2]}T${v[3]}:${two(v[4])}:${two(v[5])}') ??
        (throw const CalcError('not a valid date'));
  }),
  fn('days', 'Dates', 'days(from, to[, basis])', 'Days between two dates. Basis: 0 US 30/360, 1 actual (default), 2 actual/360, 3 actual/365, 4 European 30/360.', 'days(2026-01-01, 2026-12-25)', '358',
      (env, a) => Quantity.int(dayCount(_dayOf(a[0]), _dayOf(a[1]), intArg(a, 2, 1)))),
  fn('yearfrac', 'Dates', 'yearfrac(from, to[, basis])', 'Years between two dates (same bases as days).', 'yearfrac(2026-01-01, 2026-07-01, 0)', '0.5',
      (env, a) => real(yearFraction(_dayOf(a[0]), _dayOf(a[1]), intArg(a, 2, 1)))),
  fn('ymd', 'Dates', 'ymd(from, to)', 'Whole years, months and days between two dates.', 'ymd(2025-05-30, 2026-08-23)', '[1, 2, 24]', (env, a) {
    var x = DateValue(_dayOf(a[0])), y = DateValue(_dayOf(a[1]));
    if (y.time.isBefore(x.time)) (x, y) = (y, x);
    var months = (y.time.year - x.time.year) * 12 + y.time.month - x.time.month;
    if (addMonths(x, months).time.isAfter(y.time)) months--;
    final rest = y.time.difference(addMonths(x, months).time).inDays;
    return ListValue([Quantity.int(months ~/ 12), Quantity.int(months % 12), Quantity.int(rest)]);
  }),
  fn('addDays', 'Dates', 'addDays(date, n)', 'Date n days later.', 'addDays(2026-02-27, 3)', '2026-03-02', (env, a) => addToDate(_asDate(a[0]), Quantity(asNum(a[1])), 1)),
  fn('addMonths', 'Dates', 'addMonths(date, n)', 'Date n months later; the day is limited to the length of the month.', 'addMonths(2026-01-31, 1)', '2026-02-28', (env, a) => addMonths(_asDate(a[0]), asInt(a[1], max: 200000))),
  fn('addYears', 'Dates', 'addYears(date, n)', 'Date n years later.', 'addYears(2024-02-29, 1)', '2025-02-28', (env, a) => addMonths(_asDate(a[0]), 12 * asInt(a[1], max: 10000))),
  fn('addTime', 'Dates', 'addTime(date, time)', 'Date plus a span of time.', 'addTime(2026-06-01, 36 h)', '2026-06-02T12:00:00', (env, a) => addToDate(_asDate(a[0]), asQuantity(a[1]), 1)),
  fn('year', 'Dates', 'year([date])', 'Year of a date (today without argument).', 'year(2026-06-01)', '2026', (env, a) => Quantity.int(_date(env, a, 0).time.year)),
  fn('month', 'Dates', 'month([date])', 'Month of a date.', 'month(2026-06-01)', '6', (env, a) => Quantity.int(_date(env, a, 0).time.month)),
  fn('day', 'Dates', 'day([date])', 'Day of the month.', 'day(2026-06-15)', '15', (env, a) => Quantity.int(_date(env, a, 0).time.day)),
  fn('weekday', 'Dates', 'weekday([date, from_sunday])', 'Day of the week, 1 for Monday (or for Sunday with from_sunday = 1).', 'weekday(2026-06-01)', '1', (env, a) {
    final d = _date(env, a, 0).time.weekday;
    return Quantity.int(flag(a, 1) ? d % 7 + 1 : d);
  }),
  fn('week', 'Dates', 'week([date, from_sunday])', 'ISO week number, or weeks that start on Sunday.', 'week(2026-06-01)', '23', (env, a) {
    final t = _date(env, a, 0).time;
    if (!flag(a, 1)) return Quantity.int(isoWeek(t));
    final first = DateTime.utc(t.year).weekday % 7;
    return Quantity.int((dayOfYear(t) - 1 + first) ~/ 7 + 1);
  }),
  fn('yearday', 'Dates', 'yearday([date])', 'Day of the year.', 'yearday(2026-06-01)', '152', (env, a) => Quantity.int(dayOfYear(_date(env, a, 0).time))),
  fn('daysInMonth', 'Dates', 'daysInMonth([date])', 'Length of the month.', 'daysInMonth(2028-02-01)', '29', (env, a) => Quantity.int(daysInMonthOf(_date(env, a, 0).time))),
  fn('timevalue', 'Dates', 'timevalue([date])', 'Time of day in hours.', 'timevalue(2026-06-01T14:30)', '14.5', (env, a) {
    final t = _date(env, a, 0, now: true).time;
    return plain(Num.int(t.hour * 3600 + t.minute * 60 + t.second) / Num.int(3600));
  }),
  fn('timeofday', 'Dates', 'timeofday(hours[, 12])', 'Time of day, also past midnight; with 12 as am or pm.', 'timeofday(23:00 + 3 h)', '2:00', (env, a) {
    final q = asQuantity(a[0]);
    final hours = q.isPlain ? q.n.real : convertTo(q, _u('h')).n.real;
    final minutes = (hours * 60).round() % 1440;
    final h = minutes ~/ 60, m = '${minutes % 60}'.padLeft(2, '0');
    final half = a.length > 1 && asInt(a[1]) == 12;
    return ShownValue(q, half ? '${(h + 11) % 12 + 1}:$m ${h < 12 ? 'am' : 'pm'}' : '$h:$m');
  }),
  fn('time', 'Dates', 'time()', 'Current time of day in hours.', 'time() < 24', 'true', (env, a) => plain(Num.int(env.now.hour * 3600 + env.now.minute * 60 + env.now.second) / Num.int(3600))),
  fn('timestamp', 'Dates', 'timestamp([date])', 'Unix timestamp; the clock time is taken as UTC.', 'timestamp(2026-01-01)', '1767225600', (env, a) => Quantity.int(_date(env, a, 0, now: true).time.millisecondsSinceEpoch ~/ 1000)),
  fn('stamptodate|unix2date', 'Dates', 'stamptodate(seconds)', 'UTC date of a Unix timestamp.', 'stamptodate(1767225600)', '2026-01-01T00:00:00', (env, a) {
    final q = asQuantity(a[0]);
    return _fromUnix(q.isPlain ? q.n : convertTo(q, _u('s')).n);
  }),
  fn('epoch', 'Dates', 'epoch(yyyymmdd.hhmmss[, offset])', 'Unix timestamp of a date written as digits; offset is the UTC offset in hours.', 'epoch(20260101.120000)', '1767268800', (env, a) {
    final digits = (asNum(a[0]) * Num.int(1000000)).re.round();
    final d = digits ~/ 1000000, t = digits % 1000000;
    final date = parseDate('${'${d ~/ 10000}'.padLeft(4, '0')}-${d ~/ 100 % 100}-${d % 100}T${t ~/ 10000}:${'${t ~/ 100 % 100}'.padLeft(2, '0')}:${'${t % 100}'.padLeft(2, '0')}') ??
        (throw const CalcError('not a valid date'));
    return Quantity.int(date.time.millisecondsSinceEpoch ~/ 1000 - ((a.length > 1 ? asReal(a[1]) : 0) * 3600).round());
  }),
  fn('lunarphase', 'Dates', 'lunarphase([date])', 'Phase of the moon from 0 to 1 (0 new, 0.5 full), good to a few minutes of time.', 'round(lunarphase(2026-01-03T10:03), 3)', '0.5', (env, a) => real(double.parse(lunarPhase(_date(env, a, 0, now: true).time).toStringAsFixed(6)))),
  fn('nextlunarphase', 'Dates', 'nextlunarphase(phase[, from])', 'When the moon next reaches a phase (UTC, rounded to the minute).', 'nextlunarphase(0.5, 2026-01-01) to date', '2026-01-03', (env, a) {
    final p = asQuantity(a[0]);
    final phase = p.isPlain ? p.n.real : p.base.real / (2 * math.pi);
    final t = nextLunarPhase(_date(env, a, 1, now: true).time, phase % 1).add(const Duration(seconds: 30));
    return DateValue(DateTime.utc(t.year, t.month, t.day, t.hour, t.minute), hasTime: true);
  }),
];

DateValue _fromUnix(Num seconds) {
  final s = seconds.real;
  if (s.abs() > 2.5e11) throw const CalcError('date is out of range');
  return DateValue(DateTime.fromMillisecondsSinceEpoch(s.floor() * 1000, isUtc: true), hasTime: true);
}

// --- Finance. Money keeps its unit; rates and periods are plain numbers. ---

Quantity _scale(CalcValue money, double factor) {
  final q = asQuantity(money);
  return Quantity(q.n * Num.real(factor), q.unit);
}

double _amount(CalcValue v, UnitExpr unit) {
  final q = asQuantity(v);
  if (q.unit.isEmpty) return q.n.real;
  return convertTo(q, unit).n.real;
}

UnitExpr _money(Iterable<CalcValue> values) {
  for (final v in values) {
    final q = asQuantity(v);
    if (!q.unit.isEmpty) return q.unit;
  }
  return UnitExpr.empty;
}

double _growth(double r, double n) => math.pow(1 + r, n).toDouble();

/// Present value of one unit paid each period.
double _annuity(double r, double n) => r == 0 ? n : (1 - _growth(r, -n)) / r;

double _payment(double r, double n, double pv, double fv, bool start) =>
    -(pv + fv * _growth(r, -n)) / _annuity(r, n) / (start ? 1 + r : 1);

double _future(double r, double n, double pmt, double pv, bool start) =>
    -(pv * _growth(r, n) + pmt * (start ? 1 + r : 1) * (r == 0 ? n : (_growth(r, n) - 1) / r));

/// Interest part of the payment in [period].
double _interest(double r, double period, double n, double pv, double fv, bool start) {
  final pmt = _payment(r, n, pv, fv, start);
  if (start && period == 1) return 0;
  final balance = _future(r, period - 1, pmt, pv, start);
  return balance * r / (start ? 1 + r : 1);
}

double _span(CalcValue from, CalcValue to, int basis) {
  final a = _dayOf(from), b = _dayOf(to);
  if (!a.isBefore(b)) throw const CalcError('the first date must be before the second');
  return basis == 1 ? yearFraction(a, b, 1) : dayCount(a, b, basis) / (basis == 3 ? 365 : 360);
}

/// Coupon dates count back from maturity and keep its day.
DateTime _couponBefore(DateTime maturity, DateTime at, int months) {
  var k = 0;
  while (addMonths(DateValue(maturity), -k * months).time.isAfter(at)) {
    k++;
  }
  return addMonths(DateValue(maturity), -k * months).time;
}

double _tbillDays(List<CalcValue> a) {
  final days = dayCount(_dayOf(a[0]), _dayOf(a[1]), 1);
  if (days <= 0 || days > 366) throw const CalcError('maturity must be within one year after settlement');
  return days.toDouble();
}

final List<CalcFunction> _finance = [
  fn('fv|FV', 'Finance', 'fv(rate, periods, payment[, present, at_start])', 'Future value of regular payments (money paid out is negative).', 'round(fv(5%/12, 120, -100), 2)', '15528.23', (env, a) {
    final unit = _money([a[2], ...a.skip(3).take(1)]);
    return Quantity(Num.real(_future(asReal(a[0]), asReal(a[1]), _amount(a[2], unit), a.length > 3 ? _amount(a[3], unit) : 0, flag(a, 4))), unit);
  }),
  fn('pv', 'Finance', 'pv(rate, periods, payment[, future, at_start])', 'Present value of regular payments.', 'round(pv(5%/12, 120, -100), 2)', '9428.14', (env, a) {
    final unit = _money([a[2], ...a.skip(3).take(1)]);
    final r = asReal(a[0]), n = asReal(a[1]);
    final fv = a.length > 3 ? _amount(a[3], unit) : 0.0;
    return Quantity(Num.real(-(_amount(a[2], unit) * (flag(a, 4) ? 1 + r : 1) * _annuity(r, n) + fv * _growth(r, -n))), unit);
  }),
  fn('pmt', 'Finance', 'pmt(rate, periods, present[, future, at_start])', 'Regular payment that settles a loan.', 'round(pmt(5%/12, 360, 200000), 2)', '-1073.64', (env, a) {
    final unit = _money(a.skip(2).take(2));
    return Quantity(Num.real(_payment(asReal(a[0]), asReal(a[1]), _amount(a[2], unit), a.length > 3 ? _amount(a[3], unit) : 0, flag(a, 4))), unit);
  }),
  fn('loan', 'Finance', 'loan(amount, rate, years)', 'Monthly payment for a loan at a yearly interest rate.', 'loan(200000, 4%, 30)', '954.83 per month', (env, a) {
    final amount = asQuantity(a[0]);
    final months = asReal(a[2]) * 12, rate = asReal(a[1]) / 12;
    if (!(months > 0) || !months.isFinite) throw const CalcError('the loan needs a term in years');
    final each = rate == 0 ? 1 / months : rate / (1 - math.pow(1 + rate, -months));
    final paid = Quantity(real(amount.n.real * each).n, amount.unit);
    return ShownValue(paid, '${paid.n.real.toStringAsFixed(2)}${amount.isPlain ? '' : ' ${amount.unit}'} per month');
  }),
  fn('ipmt', 'Finance', 'ipmt(rate, period, periods, present[, future, at_start])', 'Interest part of one payment.', 'round(ipmt(5%/12, 1, 360, 200000), 2)', '-833.33', (env, a) {
    final unit = _money(a.skip(3).take(2));
    return Quantity(Num.real(_interest(asReal(a[0]), asReal(a[1]), asReal(a[2]), _amount(a[3], unit), a.length > 4 ? _amount(a[4], unit) : 0, flag(a, 5))), unit);
  }),
  fn('ppmt', 'Finance', 'ppmt(rate, period, periods, present[, future, at_start])', 'Principal part of one payment.', 'round(ppmt(5%/12, 1, 360, 200000), 2)', '-240.31', (env, a) {
    final unit = _money(a.skip(3).take(2));
    final r = asReal(a[0]), n = asReal(a[2]), pv = _amount(a[3], unit), fv = a.length > 4 ? _amount(a[4], unit) : 0.0;
    return Quantity(Num.real(_payment(r, n, pv, fv, flag(a, 5)) - _interest(r, asReal(a[1]), n, pv, fv, flag(a, 5))), unit);
  }),
  fn('nper', 'Finance', 'nper(rate, payment, present[, future, at_start])', 'Number of payments needed.', 'round(nper(5%/12, -1000, 100000), 2)', '129.63', (env, a) {
    final unit = _money(a.skip(1).take(3));
    final r = asReal(a[0]), fv = a.length > 3 ? _amount(a[3], unit) : 0.0;
    final p = _amount(a[1], unit) * (flag(a, 4) ? 1 + r : 1), pv = _amount(a[2], unit);
    if (r == 0) return real(-(pv + fv) / p);
    final ratio = (p - fv * r) / (p + pv * r);
    if (ratio <= 0) throw const CalcError('the payment never covers the interest');
    return real(math.log(ratio) / math.log(1 + r));
  }),
  fn('rate', 'Finance', 'rate(periods, payment, present[, future, at_start])', 'Interest rate per period.', 'round(rate(360, -1073.64, 200000)*12*100, 3)', '5', (env, a) {
    final unit = _money(a.skip(1).take(3));
    final n = asReal(a[0]), p = _amount(a[1], unit), pv = _amount(a[2], unit), fv = a.length > 3 ? _amount(a[3], unit) : 0.0;
    double f(double r) => pv + p * (flag(a, 4) ? 1 + r : 1) * _annuity(r, n) + fv * _growth(r, -n);
    // Scan outward from zero for a sign change, then bisect.
    var last = f(1e-12), at = 1e-12;
    for (var step = 1e-6; at < 1e4; step *= 1.3) {
      final next = f(at + step);
      if (last.sign != next.sign) return real(_root(f, at, at + step));
      at += step;
      last = next;
    }
    last = f(-1e-12);
    at = -1e-12;
    for (var step = 1e-6; at - step > -1; step = math.min(step * 1.3, (1 + at) / 4)) {
      final next = f(at - step);
      if (last.sign != next.sign) return real(_root(f, at - step, at));
      at -= step;
      last = next;
      if (1 + at < 1e-6) break;
    }
    throw const CalcError('no interest rate fits those amounts');
  }),
  fn('ispmt', 'Finance', 'ispmt(rate, period, periods, present)', 'Interest of one period when the principal is repaid evenly.', 'ispmt(10%, 1, 3, 1000)', '-66.6666666666667', (env, a) => _scale(a[3], -asReal(a[0]) * (1 - asReal(a[1]) / asReal(a[2])))),
  fn('compound', 'Finance', 'compound(principal, rate, per_year, years)', 'Value after compound interest.', 'round(compound(1000, 5%, 12, 10), 2)', '1647.01', (env, a) => _scale(a[0], _growth(asReal(a[1]) / asReal(a[2]), asReal(a[2]) * asReal(a[3])))),
  fn('continuous', 'Finance', 'continuous(principal, rate, years)', 'Value after continuously compounded interest.', 'round(continuous(1000, 5%, 10), 2)', '1648.72', (env, a) => _scale(a[0], math.exp(asReal(a[1]) * asReal(a[2])))),
  fn('effect', 'Finance', 'effect(nominal, per_year)', 'Effective annual rate.', 'effect(12%, 12)', '0.12682503013197', (env, a) => real(_growth(asReal(a[0]) / asReal(a[1]), asReal(a[1])) - 1)),
  fn('nominal', 'Finance', 'nominal(effective, per_year)', 'Nominal annual rate.', 'nominal(12.6825030131970%, 12)', '0.12', (env, a) => real(double.parse((asReal(a[1]) * (_growth(asReal(a[0]), 1 / asReal(a[1])) - 1)).toStringAsPrecision(14)))),
  fn('g_duration', 'Finance', 'g_duration(rate, present, future)', 'Periods until an investment reaches a value.', 'round(g_duration(5%, 1000, 2000), 3)', '14.207', (env, a) {
    final unit = _money(a.skip(1));
    return real(math.log(_amount(a[2], unit) / _amount(a[1], unit)) / math.log(1 + asReal(a[0])));
  }),
  fn('zeroCoupon', 'Finance', 'zeroCoupon(face, rate, years)', 'Price of a zero-coupon bond.', 'round(zeroCoupon(1000, 5%, 10), 2)', '613.91', (env, a) => _scale(a[0], _growth(asReal(a[1]), -asReal(a[2])))),
  fn('levelCoupon', 'Finance', 'levelCoupon(face, coupon_rate, per_year, years, market_rate)', 'Price of a bond with regular coupons.', 'round(levelCoupon(1000, 6%, 2, 10, 5%), 2)', '1077.95', (env, a) {
    final m = asReal(a[2]), n = m * asReal(a[3]), r = asReal(a[4]) / m;
    return _scale(a[0], asReal(a[1]) / m * _annuity(r, n) + _growth(r, -n));
  }),
  fn('sln', 'Finance', 'sln(cost, salvage, life)', 'Straight-line depreciation per period.', 'sln(10000, 1000, 9)', '1000', (env, a) => env.binary('/', env.binary('-', a[0], a[1]), a[2])),
  fn('syd', 'Finance', 'syd(cost, salvage, life, period)', 'Sum-of-years depreciation in a period.', 'syd(10000, 1000, 9, 1)', '1800', (env, a) {
    final life = asNum(a[2]), two = Num.int(2);
    return env.binary('*', env.binary('-', a[0], a[1]), plain((life - asNum(a[3]) + Num.one) * two / (life * (life + Num.one))));
  }),
  fn('dollarde', 'Finance', 'dollarde(price, denominator)', 'Price quoted in fractions as a decimal.', 'dollarde(1.02, 16)', '1.125', (env, a) {
    final x = asNum(a[0]), d = asNum(a[1]);
    final whole = truncateNum(x);
    return plain(whole + (x - whole) * Num.int(10).pow(Num.int(_places(d))) / d);
  }),
  fn('dollarfr', 'Finance', 'dollarfr(price, denominator)', 'Decimal price as a quote in fractions.', 'dollarfr(1.125, 16)', '1.02', (env, a) {
    final x = asNum(a[0]), d = asNum(a[1]);
    final whole = truncateNum(x);
    return plain(whole + (x - whole) * d / Num.int(10).pow(Num.int(_places(d))));
  }),
  fn('accrintm', 'Finance', 'accrintm(issue, settlement, rate[, par, basis])', 'Accrued interest of a security that pays at maturity.', 'accrintm(2026-01-01, 2026-07-01, 6%, 1000, 0)', '30', (env, a) => _scale(a.length > 3 ? a[3] : Quantity.int(1000), asReal(a[2]) * _span(a[0], a[1], intArg(a, 4, 0)))),
  fn('accrint', 'Finance', 'accrint(issue, first_interest, settlement, rate, par, frequency[, basis])', 'Accrued interest of a security with regular coupons.', 'accrint(2026-01-01, 2026-07-01, 2026-04-01, 6%, 1000, 2, 0)', '15', (env, a) {
    final f = asInt(a[5]), basis = intArg(a, 6, 0);
    if (!const {1, 2, 4}.contains(f)) throw const CalcError('the frequency is 1, 2 or 4');
    final months = 12 ~/ f;
    final issue = _dayOf(a[0]), first = _dayOf(a[1]), settle = _dayOf(a[2]);
    if (!issue.isBefore(settle)) throw const CalcError('the issue date must be before settlement');
    // Add the fraction of every coupon period that lies in the span.
    var end = first, total = 0.0;
    while (end.isBefore(settle)) {
      end = addMonths(DateValue(first), months * (((end.year - first.year) * 12 + end.month - first.month) ~/ months + 1)).time;
    }
    for (var k = 0; k < 2000; k++) {
      final start = addMonths(DateValue(end), -months).time;
      final from = start.isBefore(issue) ? issue : start, to = end.isAfter(settle) ? settle : end;
      if (from.isBefore(to)) {
        final length = switch (basis) { 1 => dayCount(start, end, 1).toDouble(), 3 => 365 / f, _ => 360 / f };
        total += dayCount(from, to, basis) / length;
      }
      if (!start.isAfter(issue)) break;
      end = start;
    }
    return _scale(a[4], asReal(a[3]) / f * total);
  }),
  fn('received', 'Finance', 'received(settlement, maturity, investment, discount[, basis])', 'Amount received at maturity.', 'received(2026-01-01, 2026-07-01, 970, 6%, 0)', '1000', (env, a) => _scale(a[2], 1 / (1 - asReal(a[3]) * _span(a[0], a[1], intArg(a, 4, 0))))),
  fn('disc', 'Finance', 'disc(settlement, maturity, price, redemption[, basis])', 'Discount rate of a security.', 'disc(2026-01-01, 2026-07-01, 97, 100, 0)', '0.06', (env, a) {
    final unit = _money(a.skip(2).take(2));
    final r = _amount(a[3], unit);
    return real((r - _amount(a[2], unit)) / r / _span(a[0], a[1], intArg(a, 4, 0)));
  }),
  fn('intrate', 'Finance', 'intrate(settlement, maturity, investment, redemption[, basis])', 'Interest rate of a fully invested security.', 'intrate(2026-01-01, 2026-07-01, 1000, 1030, 0)', '0.06', (env, a) {
    final unit = _money(a.skip(2).take(2));
    final i = _amount(a[2], unit);
    return real((_amount(a[3], unit) - i) / i / _span(a[0], a[1], intArg(a, 4, 0)));
  }),
  fn('pricedisc', 'Finance', 'pricedisc(settlement, maturity, discount, redemption[, basis])', 'Price of a discounted security.', 'pricedisc(2026-01-01, 2026-07-01, 6%, 100, 0)', '97', (env, a) => _scale(a[3], 1 - asReal(a[2]) * _span(a[0], a[1], intArg(a, 4, 0)))),
  fn('pricemat', 'Finance', 'pricemat(settlement, maturity, issue, rate, yield[, basis])', 'Price per 100 of a security that pays interest at maturity.', 'round(pricemat(2026-04-01, 2026-07-01, 2026-01-01, 6%, 5%, 0), 4)', '100.2284', (env, a) {
    final basis = intArg(a, 5, 0);
    final whole = _span(a[2], a[1], basis), left = _span(a[0], a[1], basis);
    final done = _dayOf(a[2]) == _dayOf(a[0]) ? 0.0 : _span(a[2], a[0], basis);
    final rate = asReal(a[3]);
    return real(100 * ((1 + whole * rate) / (1 + left * asReal(a[4])) - done * rate));
  }),
  fn('coupnum', 'Finance', 'coupnum(settlement, maturity, frequency)', 'Coupons still to be paid.', 'coupnum(2026-01-25, 2027-11-15, 2)', '4', (env, a) {
    final f = asInt(a[2]);
    if (!const {1, 2, 4}.contains(f)) throw const CalcError('the frequency is 1, 2 or 4');
    final settle = _dayOf(a[0]), maturity = _dayOf(a[1]);
    if (!settle.isBefore(maturity)) throw const CalcError('the first date must be before the second');
    final last = _couponBefore(maturity, settle, 12 ~/ f);
    return Quantity.int(((maturity.year - last.year) * 12 + maturity.month - last.month) * f ~/ 12);
  }),
  fn('tbilleq', 'Finance', 'tbilleq(settlement, maturity, discount)', 'Bond-equivalent yield of a Treasury bill.', 'round(tbilleq(2026-03-31, 2026-06-01, 9.14%), 6)', '0.094151', (env, a) {
    final days = _tbillDays(a), d = asReal(a[2]);
    if (days <= 182) return real(365 * d / (360 - d * days));
    // Over half a year, one coupon payment compounds.
    final price = 1 - d * days / 360, t = days / 365;
    return real((-2 * t + 2 * math.sqrt(t * t - (2 * t - 1) * (1 - 1 / price))) / (2 * t - 1));
  }),
  fn('tbillprice', 'Finance', 'tbillprice(settlement, maturity, discount)', 'Price per 100 of a Treasury bill.', 'tbillprice(2026-03-31, 2026-06-01, 9%)', '98.45', (env, a) => plain(Num.int(100) * (Num.one - asNum(a[2]) * Num.int(_tbillDays(a).toInt()) / Num.int(360)))),
  fn('tbillyield', 'Finance', 'tbillyield(settlement, maturity, price)', 'Yield of a Treasury bill.', 'round(tbillyield(2026-03-31, 2026-06-01, 98.45), 6)', '0.091417', (env, a) {
    final p = asReal(a[2]);
    return real((100 - p) / p * 360 / _tbillDays(a));
  }),
];

int _places(Num d) {
  if (!d.isInteger || d.re < 1) throw const CalcError('the denominator must be a positive integer');
  return (math.log(d.re) / math.ln10 - 1e-12).ceil();
}

double _root(double Function(double) f, double lo, double hi) {
  final rising = f(lo) < 0;
  for (var i = 0; i < 200; i++) {
    final mid = (lo + hi) / 2;
    if (mid == lo || mid == hi) break;
    if ((f(mid) < 0) == rising) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return (lo + hi) / 2;
}

// --- Geometry ---

final Num _pi = Num.real(math.pi);
Num _fraction(int a, int b) => Num.rational(Rational(BigInt.from(a), BigInt.from(b)));

/// factor · a · b · …
Quantity _product(CalcEnv env, Num factor, List<CalcValue> parts) =>
    asQuantity(parts.fold<CalcValue>(plain(factor), (x, y) => env.binary('*', x, y).plain));
Quantity _power(CalcEnv env, Num factor, CalcValue side, int n) => _product(env, factor, List.filled(n, side));

CalcFunction _shape(String name, String params, String what, String example, String expected, CalcCall f) =>
    fn(name, 'Geometry', '$name($params)', what, example, expected, f);

Quantity _hypot(CalcEnv env, CalcValue a, CalcValue b) =>
    powQuantity(asQuantity(env.binary('+', _power(env, Num.one, a, 2), _power(env, Num.one, b, 2))), plain(_fraction(1, 2)));

final List<CalcFunction> _geometry = [
  _shape('circle', 'radius', 'Area of a circle.', 'circle(2 m)', '12.5663706144 m²', (e, a) => _power(e, _pi, a[0], 2)),
  _shape('circumference', 'radius', 'Circumference of a circle.', 'circumference(2 m)', '12.5663706144 m', (e, a) => _product(e, _pi * Num.int(2), a)),
  _shape('cone', 'radius, height', 'Volume of a cone.', 'cone(1, 3)', '3.14159265358979', (e, a) => _product(e, _pi * _fraction(1, 3), [a[0], a[0], a[1]])),
  _shape('coneSa', 'radius, height', 'Surface area of a cone.', 'coneSa(3, 4)', '75.398223686155', (e, a) => _product(e, _pi, [a[0], e.binary('+', a[0], _hypot(e, a[0], a[1]))])),
  _shape('cube', 'side', 'Volume of a cube.', 'cube(2 m)', '8 m³', (e, a) => _power(e, Num.one, a[0], 3)),
  _shape('cubeSa', 'side', 'Surface area of a cube.', 'cubeSa(2 m)', '24 m²', (e, a) => _power(e, Num.int(6), a[0], 2)),
  _shape('cylinder', 'radius, height', 'Volume of a cylinder.', 'cylinder(1, 2)', '6.28318530717959', (e, a) => _product(e, _pi, [a[0], a[0], a[1]])),
  _shape('cylinderSa', 'radius, height', 'Surface area of a cylinder.', 'cylinderSa(1, 1)', '12.5663706143592', (e, a) => _product(e, _pi * Num.int(2), [a[0], e.binary('+', a[0], a[1])])),
  _shape('parallelogram', 'base, height', 'Area of a parallelogram.', 'parallelogram(3 m, 2 m)', '6 m²', (e, a) => _product(e, Num.one, a)),
  _shape('parallelogramPerimeter', 'a, b', 'Perimeter of a parallelogram.', 'parallelogramPerimeter(3, 2)', '10', (e, a) => _product(e, Num.int(2), [e.binary('+', a[0], a[1])])),
  _shape('rectprism', 'length, width, height', 'Volume of a box.', 'rectprism(2, 3, 4)', '24', (e, a) => _product(e, Num.one, a)),
  _shape('rectprismSa', 'length, width, height', 'Surface area of a box.', 'rectprismSa(2, 3, 4)', '52', (e, a) => _product(e, Num.int(2), [e.binary('+', e.binary('+', _product(e, Num.one, [a[0], a[1]]), _product(e, Num.one, [a[0], a[2]])), _product(e, Num.one, [a[1], a[2]]))])),
  _shape('triangleprism', 'length, width, height', 'Volume of a prism with a triangular base.', 'triangleprism(2, 3, 4)', '12', (e, a) => _product(e, _fraction(1, 2), a)),
  _shape('pyramid', 'length, width, height', 'Volume of a pyramid with a rectangular base.', 'pyramid(3, 4, 5)', '20', (e, a) => _product(e, _fraction(1, 3), a)),
  _shape('tetrahedron', 'side', 'Volume of a regular tetrahedron.', 'tetrahedron(6)', '25.4558441227157', (e, a) => _power(e, Num.real(math.sqrt2 / 12), a[0], 3)),
  _shape('tetrahedronSa', 'side', 'Surface area of a regular tetrahedron.', 'tetrahedronSa(2)', '6.92820323027551', (e, a) => _power(e, Num.real(math.sqrt(3)), a[0], 2)),
  _shape('tetrahedronHeight', 'side', 'Height of a regular tetrahedron.', 'tetrahedronHeight(3)', '2.44948974278318', (e, a) => _product(e, Num.real(math.sqrt(6) / 3), a)),
  _shape('sqpyramid', 'side', 'Volume of a square pyramid with equal edges.', 'sqpyramid(6)', '50.9116882454314', (e, a) => _power(e, Num.real(math.sqrt2 / 6), a[0], 3)),
  _shape('sqpyramidSa', 'side', 'Surface area of a square pyramid with equal edges.', 'sqpyramidSa(1)', '2.73205080756888', (e, a) => _power(e, Num.real(1 + math.sqrt(3)), a[0], 2)),
  _shape('sqpyramidHeight', 'side', 'Height of a square pyramid with equal edges.', 'sqpyramidHeight(2)', '1.4142135623731', (e, a) => _product(e, Num.real(math.sqrt2 / 2), a)),
  _shape('rect', 'length, width', 'Area of a rectangle.', 'rect(3 m, 50 cm)', '1.5 m²', (e, a) => _product(e, Num.one, a)),
  _shape('rectPerimeter', 'length, width', 'Perimeter of a rectangle.', 'rectPerimeter(3, 2)', '10', (e, a) => _product(e, Num.int(2), [e.binary('+', a[0], a[1])])),
  _shape('sphere', 'radius', 'Volume of a sphere.', 'sphere(1)', '4.18879020478639', (e, a) => _power(e, _pi * _fraction(4, 3), a[0], 3)),
  _shape('sphereSa', 'radius', 'Surface area of a sphere.', 'sphereSa(1)', '12.5663706143592', (e, a) => _power(e, _pi * Num.int(4), a[0], 2)),
  _shape('square', 'side', 'Area of a square.', 'square(3 m)', '9 m²', (e, a) => _power(e, Num.one, a[0], 2)),
  _shape('squarePerimeter', 'side', 'Perimeter of a square.', 'squarePerimeter(3)', '12', (e, a) => _product(e, Num.int(4), a)),
  _shape('trapezoid', 'a, b, height', 'Area of a trapezoid.', 'trapezoid(3, 5, 2)', '8', (e, a) => _product(e, _fraction(1, 2), [e.binary('+', a[0], a[1]), a[2]])),
  _shape('triangle', 'base, height', 'Area of a triangle.', 'triangle(3, 4)', '6', (e, a) => _product(e, _fraction(1, 2), a)),
  _shape('trianglePerimeter', 'a, b, c', 'Perimeter of a triangle.', 'trianglePerimeter(3, 4, 5)', '12', (e, a) => asQuantity(e.binary('+', e.binary('+', a[0], a[1]), a[2]))),
  _shape('hypot', 'a, b', 'Hypotenuse of a right triangle.', 'hypot(3 m, 4 m)', '5 m', (e, a) => _hypot(e, a[0], a[1])),
  _shape('linearfunction', 'x1, y1, x2, y2', 'Line through two points.', 'linearfunction(1, 3, 2, 5)', '2*x + 1', (e, a) {
    final x1 = asReal(a[0]), y1 = asReal(a[1]), x2 = asReal(a[2]), y2 = asReal(a[3]);
    if (x1 == x2) throw const CalcError('the points need different x values');
    final m = (y2 - y1) / (x2 - x1);
    return TextValue(polynomialText([y1 - m * x1, m]));
  }),
];

// --- Uncertainty ---

final List<CalcFunction> _uncertainty = [
  fn('uncertainty', 'Uncertainty', 'uncertainty(x, error[, relative])', 'x with a standard uncertainty: relative by default, absolute with relative = 0. x ± error is the short form.', 'uncertainty(200, 2, 0)', '200.0 ± 2.0', (env, a) {
    final q = asQuantity(a[0]);
    if (flag(a, 2, true)) return Quantity(Num.measured(q.n, (q.n.real * asReal(a[1])).abs()), q.unit);
    return env.binary('±', q, a[1]);
  }),
  fn('errorPart', 'Uncertainty', 'errorPart(x[, relative])', 'The uncertainty of a value.', 'errorPart(200 ± 2)', '2', (env, a) {
    final q = asQuantity(a[0]);
    if (flag(a, 1)) return real(q.n.sigma / q.n.real.abs());
    return Quantity(Num.real(q.n.sigma), q.unit);
  }),
  fn('valuePart|midpoint', 'Uncertainty', 'valuePart(x)', 'The value without its uncertainty.', 'valuePart(200 ± 2)', '200', (env, a) {
    final q = asQuantity(a[0]);
    return Quantity(q.n.isUncertain ? Num.real(q.n.re) : q.n, q.unit);
  }),
  fn('lowerEndpoint', 'Uncertainty', 'lowerEndpoint(x)', 'Value minus uncertainty.', 'lowerEndpoint(200 ± 2)', '198', (env, a) {
    final q = asQuantity(a[0]);
    return Quantity(Num.real(q.n.real - q.n.sigma), q.unit);
  }),
  fn('upperEndpoint', 'Uncertainty', 'upperEndpoint(x)', 'Value plus uncertainty.', 'upperEndpoint(200 ± 2)', '202', (env, a) {
    final q = asQuantity(a[0]);
    return Quantity(Num.real(q.n.real + q.n.sigma), q.unit);
  }),
  fn('interval', 'Uncertainty', 'interval(low, high)', 'The midpoint with half the width as uncertainty.', 'interval(198, 202)', '200.0 ± 2.0', (env, a) {
    final lo = asQuantity(a[0]), hi = convertTo(asQuantity(a[1]), lo.unit);
    return Quantity(Num.measured((lo.n + hi.n) / Num.int(2), (hi.n - lo.n).real.abs() / 2), lo.unit);
  }),
  fn('codata', 'Uncertainty', 'codata(name)', 'A physical constant with its CODATA 2022 standard uncertainty.', 'codata(G_newton)', '(6.67430e-11 ± 1.5e-15) m³/(kg·s²)', (env, a) {
    final c = physicalConstantTable[(a[0] as TextValue).text.trim()];
    if (c == null) throw const CalcError('unknown constant');
    return Quantity(Num.measured(c.$2.n, c.$3), c.$2.unit);
  }, text: {0}),
];

// --- Chemistry and planets ---

final Map<String, (String, String, double, double?)> _elements = {
  for (final e in elements) ...{e.$1: e, e.$2: e},
};

(String, String, double, double?) _element(String text) {
  final t = text.trim();
  final n = int.tryParse(t);
  if (n != null && n >= 1 && n <= elements.length) return elements[n - 1];
  return _elements[t] ?? _elements[t.toLowerCase()] ?? (throw CalcError('unknown element "$t"'));
}

const _subscripts = '₀₁₂₃₄₅₆₇₈₉';

/// Relative mass of a formula such as `Ca(OH)2` or `CuSO4·5H2O`.
double formulaMass(String formula) {
  var s = formula.replaceAll(RegExp(r'\s'), '');
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(_subscripts[i], '$i');
  }
  if (s.isEmpty || s.length > 200) throw const CalcError('a chemical formula is required');
  double group(String part) {
    final stack = <double>[0];
    final token = RegExp(r'([A-Z][a-z]?)(\d*)|([(\[])|([)\]])(\d*)');
    var at = 0;
    for (final m in token.allMatches(part)) {
      if (m.start != at) throw CalcError('"$formula" is not a chemical formula');
      at = m.end;
      if (m[1] != null) {
        final e = _elements[m[1]!] ?? (throw CalcError('unknown element "${m[1]}"'));
        stack.last += e.$3 * (m[2]!.isEmpty ? 1 : int.parse(m[2]!));
      } else if (m[3] != null) {
        stack.add(0);
      } else {
        if (stack.length < 2) throw const CalcError('unbalanced brackets in the formula');
        final inner = stack.removeLast();
        stack.last += inner * (m[5]!.isEmpty ? 1 : int.parse(m[5]!));
      }
    }
    if (at != part.length || stack.length != 1) throw CalcError('"$formula" is not a chemical formula');
    return stack.single;
  }

  var total = 0.0;
  for (final part in s.split(RegExp(r'[·*.•⋅]'))) {
    final m = RegExp(r'^(\d*)(.+)$').firstMatch(part) ?? (throw CalcError('"$formula" is not a chemical formula'));
    total += (m[1]!.isEmpty ? 1 : int.parse(m[1]!)) * group(m[2]!);
  }
  return total;
}

Num _mass(CalcValue formula) => parseDecimal(formulaMass((formula as TextValue).text).toStringAsPrecision(12));

/// Period and group from the atomic number.
(int, int?) _place(int z) {
  const noble = [0, 2, 10, 18, 36, 54, 86, 118];
  final period = noble.indexWhere((n) => n >= z);
  final at = z - noble[period - 1], length = noble[period] - noble[period - 1];
  if (z == 1) return (1, 1);
  if (z == 2) return (1, 18);
  if (at <= 2) return (period, at);
  final back = noble[period] - z;
  if (length == 8) return (period, 18 - back);
  if (length == 32 && at >= 3 && at <= 16) return (period, at == 3 ? 3 : null);
  return (period, 18 - back);
}

final List<CalcFunction> _data = [
  fn('molmass', 'Chemistry', 'molmass(formula)', 'Molar mass of a chemical formula.', 'molmass(H2O)', '18.015 g/mol', (env, a) => Quantity(_mass(a[0]), unitFromText('g/mol')), text: {0}),
  fn('mass', 'Chemistry', 'mass(amount, formula)', 'Mass of an amount of a substance (a plain number is in mol).', 'mass(2 mol, H2O)', '36.03 g', (env, a) {
    final q = asQuantity(a[0]);
    final n = q.isPlain ? q.n : convertTo(q, _u('mol')).n;
    return Quantity(n * _mass(a[1]), _u('g'));
  }, text: {1}),
  fn('molarity', 'Chemistry', 'molarity(amount, volume)', 'Concentration (plain numbers are in mol and L).', 'molarity(2 mol, 500 mL)', '4 mol/L', (env, a) {
    final n = asQuantity(a[0]), v = asQuantity(a[1]);
    return Quantity((n.isPlain ? n.n : convertTo(n, _u('mol')).n) / (v.isPlain ? v.n : convertTo(v, _u('L')).n), unitFromText('mol/L'));
  }),
  fn('atom', 'Chemistry', 'atom(element[, property])', 'Element data by symbol, name or number: weight (default), name, symbol, number, period, group, density.', 'atom(Fe)', '55.845', (env, a) {
    final e = _element((a[0] as TextValue).text);
    final z = elements.indexOf(e) + 1;
    switch (a.length > 1 ? (a[1] as TextValue).text.trim().toLowerCase() : 'weight') {
      case 'weight' || 'mass':
        return plain(parseDecimal('${e.$3}'));
      case 'name':
        return TextValue(e.$2);
      case 'symbol':
        return TextValue(e.$1);
      case 'number':
        return Quantity.int(z);
      case 'period':
        return Quantity.int(_place(z).$1);
      case 'group':
        final g = _place(z).$2;
        return g == null ? const TextValue('f-block') : Quantity.int(g);
      case 'density':
        if (e.$4 == null) throw CalcError('no density is known for ${e.$2}');
        return Quantity(parseDecimal('${e.$4}'), unitFromText('g/cm^3'));
    }
    throw const CalcError('properties: weight, name, symbol, number, period, group, density');
  }, text: {0, 1}),
  fn('planet', 'Astronomy', 'planet(name[, property])', 'Planet data: mass (default), radius, gravity, distance, year, day, escape, density.', 'planet(Earth, gravity)', '9.82 m/s²', (env, a) {
    final name = (a[0] as TextValue).text.trim().toLowerCase();
    final p = planets.where((p) => p.name.toLowerCase() == name).firstOrNull ?? (throw CalcError('unknown planet "$name"'));
    final (value, unit) = switch (a.length > 1 ? (a[1] as TextValue).text.trim().toLowerCase() : 'mass') {
      'mass' => (p.mass, 'kg'),
      'radius' => (p.radius, 'km'),
      'gravity' => (p.gravity, 'm s^-2'),
      'distance' => ('${p.distance}e6', 'km'),
      'year' => (p.year, 'd'),
      'day' => (p.day, 'h'),
      'escape' => (p.escape, 'km s^-1'),
      'density' => (p.density, 'kg m^-3'),
      _ => throw const CalcError('properties: mass, radius, gravity, distance, year, day, escape, density'),
    };
    return Quantity(parseDecimal(value), unitFromText(unit));
  }, text: {0, 1}),
  fn('constants', 'Uncertainty', 'constants(word)', 'Physical constants whose name contains a word.', 'constants(rydberg)', '["R_inf"]', (env, a) {
    final word = (a[0] as TextValue).text.trim().toLowerCase();
    return ListValue([for (final c in physicalConstants) if ('${c.$1} ${c.$2} ${c.$6}'.toLowerCase().contains(word)) TextValue(c.$1.split('|').first)]);
  }, text: {0}),
];

// --- Everyday formulas ---

int _gauge(CalcValue v) {
  final t = (v as TextValue).text.trim();
  final aught = RegExp(r'^(\d+)/0$').firstMatch(t);
  if (aught != null) return 1 - int.parse(aught[1]!);
  if (RegExp(r'^00+$').hasMatch(t)) return 1 - t.length;
  return int.tryParse(t) ?? (throw CalcError('"$t" is not a wire gauge'));
}

Num _awg(CalcValue v) => Num.real(0.127 * math.pow(92, (36 - _gauge(v)) / 39));

const _drillNumbers = [
  '.2280', '.2210', '.2130', '.2090', '.2055', '.2040', '.2010', '.1990', '.1960', '.1935', //
  '.1910', '.1890', '.1850', '.1820', '.1800', '.1770', '.1730', '.1695', '.1660', '.1610', //
  '.1590', '.1570', '.1540', '.1520', '.1495', '.1470', '.1440', '.1405', '.1360', '.1285', //
  '.1200', '.1160', '.1130', '.1110', '.1100', '.1065', '.1040', '.1015', '.0995', '.0980', //
  '.0960', '.0935', '.0890', '.0860', '.0820', '.0810', '.0785', '.0760', '.0730', '.0700', //
  '.0670', '.0635', '.0595', '.0550', '.0520', '.0465', '.0430', '.0420', '.0410', '.0400',
];
const _drillLetters = [
  '.234', '.238', '.242', '.246', '.250', '.257', '.261', '.266', '.272', '.277', //
  '.281', '.290', '.295', '.302', '.316', '.323', '.332', '.339', '.348', '.358', //
  '.368', '.377', '.386', '.397', '.404', '.413',
];

Num _db(CalcValue v) {
  final q = asQuantity(v);
  if (q.dim != levelDim) throw const CalcError('a level in dB or Np is required');
  return convertTo(q, _u('dB')).n;
}

/// [value] over an optional reference of the same kind.
Num _ratioOf(List<CalcValue> a) {
  if (a.length < 2) return asNum(a[0]);
  return asNum(multiplyQuantities(asQuantity(a[0]), asQuantity(a[1]), divide: true));
}

final List<CalcFunction> _levels = [
  fn('powerlevel', 'Levels', 'powerlevel(ratio[, reference])', 'Level of a power ratio, 10·log10, in dB.', 'powerlevel(50 W, 2 W)', '13.9794000867 dB',
      (env, a) => Quantity(toDecibels(_ratioOf(a), 10), _u('dB'))),
  fn('fieldlevel', 'Levels', 'fieldlevel(ratio[, reference])', 'Level of a ratio of voltages, pressures or other amplitudes, 20·log10, in dB.', 'fieldlevel(10)', '20 dB',
      (env, a) => Quantity(toDecibels(_ratioOf(a), 20), _u('dB'))),
  fn('powerratio', 'Levels', 'powerratio(level)', 'Power ratio behind a level.', 'powerratio(20 dB)', '100', (env, a) => Quantity(fromDecibels(_db(a[0]), 10))),
  fn('fieldratio', 'Levels', 'fieldratio(level)', 'Amplitude ratio behind a level.', 'fieldratio(20 dB)', '10', (env, a) => Quantity(fromDecibels(_db(a[0]), 20))),
  fn('levelsum', 'Levels', 'levelsum(level, …)', 'Level of independent sources together, adding their powers.', 'levelsum(60 dBSPL, 60 dBSPL)', '63.0102999566 dBSPL', (env, a) {
    final items = [for (final v in a) ...v is ListValue ? v.items : [v]];
    final unit = asQuantity(items.first).unit;
    var sum = Num.zero;
    for (final v in items) {
      final q = asQuantity(v);
      if (q.dim != levelDim && q.unit.single?.decibels == null) {
        throw const CalcError('levels such as dB or dBm are required');
      }
      sum = sum + fromDecibels(q.dim == levelDim ? _db(q) : convertTo(q, unit).n, 10);
    }
    final total = Quantity(toDecibels(sum, 10), unit);
    return total.dim == levelDim ? convertTo(Quantity(total.n, _u('dB')), unit) : total;
  }),
];

final List<CalcFunction> _everyday = [
  fn('bmi', 'Everyday', 'bmi(weight, height)', 'Body mass index in kg/m².', 'round(bmi(127 lb, 5 ft 4 in), 1)', '21.8', (env, a) {
    final w = convertTo(asQuantity(a[0]), _u('kg')).n, h = convertTo(asQuantity(a[1]), _u('m')).n;
    return plain(w / (h * h));
  }),
  fn('awg', 'Everyday', 'awg(gauge)', 'Cross-section of an American wire gauge; 0000 or 4/0 for large sizes.', 'awg(36)', '0.0126676869774 mm²', (env, a) {
    final d = _awg(a[0]);
    return Quantity(_pi * d * d / Num.int(4), unitFromText('mm^2'));
  }, text: {0}),
  fn('awgd', 'Everyday', 'awgd(gauge)', 'Diameter of an American wire gauge.', 'awgd(36)', '0.127 mm', (env, a) => Quantity(_awg(a[0]), _u('mm')), text: {0}),
  fn('drillbit', 'Everyday', 'drillbit(size)', 'Diameter of a US drill number or letter, or the nearest one for a diameter.', 'drillbit("A")', '0.234 in', null, lazy: (env, node) {
    final v = env.apply(calcFunctions['string']!, [TextValue(node.source.isEmpty ? '' : node.source.first.replaceAll('"', '').trim())]) as TextValue;
    final t = v.text;
    final inch = _u('in');
    if (RegExp(r'^[A-Z]$').hasMatch(t)) return Quantity(parseDecimal(_drillLetters[t.codeUnitAt(0) - 65]), inch);
    final n = int.tryParse(t);
    if (n != null) {
      if (n < 1 || n > _drillNumbers.length) throw const CalcError('drill numbers run from 1 to 60');
      return Quantity(parseDecimal(_drillNumbers[n - 1]), inch);
    }
    final d = convertTo(asQuantity(env.eval(node.args.first)), inch).n.real;
    final sizes = {
      for (var i = 0; i < _drillNumbers.length; i++) '${i + 1}': double.parse(_drillNumbers[i]),
      for (var i = 0; i < _drillLetters.length; i++) String.fromCharCode(65 + i): double.parse(_drillLetters[i]),
    };
    if (d < 0.038 || d > 0.42) throw const CalcError('no numbered or lettered drill is that size');
    final best = sizes.entries.reduce((x, y) => (y.value - d).abs() < (x.value - d).abs() ? y : x);
    return TextValue(best.key);
  }),
  fn('geodistance|gpsdistance', 'Everyday', 'geodistance(lat1, lon1, lat2, lon2)', 'Distance on the WGS 84 ellipsoid; plain numbers are degrees.', 'round(geodistance(48.8566, 2.3522, 51.5074, -0.1278), 1)', '343.9 km', (env, a) {
    double at(int i) {
      final q = asQuantity(a[i]);
      return q.isPlain ? q.n.real * math.pi / 180 : env.angleInRadians(q).real;
    }

    return Quantity(Num.real(_vincenty(at(0), at(1), at(2), at(3)) / 1000), _u('km'));
  }),
  fn('dof', 'Everyday', 'dof(focal_length, f_number, distance[, blur_circle])', 'Depth of field of a photo; the blur circle is 0.03 mm (full frame) by default.', 'dof(50 mm, 2.8, 5 m)', '1.71051690429 m', (env, a) {
    final f = convertTo(asQuantity(a[0]), _u('m')).n.real, d = convertTo(asQuantity(a[2]), _u('m')).n.real;
    final c = a.length > 3 ? convertTo(asQuantity(a[3]), _u('m')).n.real : 0.03e-3;
    final h = f * f / (asReal(a[1]) * c) + f;
    if (d >= h) return real(double.infinity);
    return Quantity(Num.real(d * (h - f) / (h - d) - d * (h - f) / (h + d - 2 * f)), _u('m'));
  }),
  fn('raid', 'Everyday', 'raid(level, capacity, disks[, stripes])', 'Usable capacity of a RAID array (0 when the layout is impossible).', 'raid(5, 4 TB, 4)', '12 TB', (env, a) {
    final level = asInt(a[0]), n = asInt(a[2]), s = intArg(a, 3, 2);
    final count = switch (level) {
      0 => n >= 1 ? n : 0,
      1 => n >= 2 ? 1 : 0,
      2 => () {
          // Hamming code: p check disks cover 2^p − p − 1 data disks.
          var p = 2;
          while ((1 << p) - 1 < n) {
            p++;
          }
          return n >= 3 ? n - p : 0;
        }(),
      3 || 4 || 5 => n >= 3 ? n - 1 : 0,
      6 => n >= 4 ? n - 2 : 0,
      10 => n >= 4 && n.isEven ? n ~/ 2 : 0,
      50 => s >= 2 && n >= 3 * s && n % s == 0 ? n - s : 0,
      60 => s >= 2 && n >= 4 * s && n % s == 0 ? n - 2 * s : 0,
      _ => throw const CalcError('RAID levels: 0, 1, 2, 3, 4, 5, 6, 10, 50, 60'),
    };
    return env.binary('*', a[1], Quantity.int(count));
  }),
  fn('ramlatency', 'Everyday', 'ramlatency(data_rate, cas[, word, per_clock])', 'Memory latency for a data rate in MT/s.', 'ramlatency(3600, 18)', '10 ns', (env, a) {
    final per = Num.int(intArg(a, 3, 2)), word = Num.int(intArg(a, 2, 1));
    final transfer = Num.int(1000) / asNum(a[0]);
    return Quantity(transfer * per * asNum(a[1]) + transfer * (word - Num.one), _u('ns'));
  }),
  fn('nounit|stripUnits|numval', 'Everyday', 'nounit(x)', 'The number without its unit.', 'nounit(5 km)', '5', (env, a) => plain(tidyUnit(asQuantity(a[0])).n), maps: true),
];

/// Inverse geodesic on WGS 84, in metres (Vincenty; spherical fallback for
/// nearly antipodal points, where the iteration does not settle).
double _vincenty(double p1, double l1, double p2, double l2) {
  const a = 6378137.0, f = 1 / 298.257223563, b = a * (1 - f);
  final u1 = math.atan((1 - f) * math.tan(p1)), u2 = math.atan((1 - f) * math.tan(p2));
  final s1 = math.sin(u1), c1 = math.cos(u1), s2 = math.sin(u2), c2 = math.cos(u2);
  final l = l2 - l1;
  var lam = l;
  for (var i = 0; i < 500; i++) {
    final sl = math.sin(lam), cl = math.cos(lam);
    final sinS = math.sqrt(math.pow(c2 * sl, 2) + math.pow(c1 * s2 - s1 * c2 * cl, 2));
    if (sinS == 0) return 0;
    final cosS = s1 * s2 + c1 * c2 * cl, sigma = math.atan2(sinS, cosS);
    final sinA = c1 * c2 * sl / sinS, cos2A = 1 - sinA * sinA;
    final cosM = cos2A == 0 ? 0.0 : cosS - 2 * s1 * s2 / cos2A;
    final c = f / 16 * cos2A * (4 + f * (4 - 3 * cos2A));
    final last = lam;
    lam = l + (1 - c) * f * sinA * (sigma + c * sinS * (cosM + c * cosS * (-1 + 2 * cosM * cosM)));
    if ((lam - last).abs() < 1e-12) {
      final uu = cos2A * (a * a - b * b) / (b * b);
      final aa = 1 + uu / 16384 * (4096 + uu * (-768 + uu * (320 - 175 * uu)));
      final bb = uu / 1024 * (256 + uu * (-128 + uu * (74 - 47 * uu)));
      final d = bb * sinS * (cosM + bb / 4 * (cosS * (-1 + 2 * cosM * cosM) - bb / 6 * cosM * (-3 + 4 * sinS * sinS) * (-3 + 4 * cosM * cosM)));
      return b * aa * (sigma - d);
    }
  }
  final h = math.pow(math.sin((p2 - p1) / 2), 2) + math.cos(p1) * math.cos(p2) * math.pow(math.sin(l / 2), 2);
  return 2 * 6371008.8 * math.asin(math.min(1, math.sqrt(h)));
}

final List<CalcFunction> appliedFunctions = [
  ..._dates,
  ..._finance,
  ..._geometry,
  ..._uncertainty,
  ..._data,
  ..._levels,
  ..._everyday,
];
