import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Türkçe sayı / para / tarih biçimleri.
abstract final class Fmt {
  static final _tl = NumberFormat.currency(
    locale: 'tr_TR',
    symbol: '₺',
    decimalDigits: 2,
  );
  static final _tlCompact = NumberFormat.compactCurrency(
    locale: 'tr_TR',
    symbol: '₺',
  );
  static final _num = NumberFormat.decimalPatternDigits(
    locale: 'tr_TR',
    decimalDigits: 2,
  );
  static final _price = NumberFormat.decimalPatternDigits(
    locale: 'tr_TR',
    decimalDigits: 6,
  );
  static final _units = NumberFormat.decimalPatternDigits(
    locale: 'tr_TR',
    decimalDigits: 4,
  );
  static final _int = NumberFormat.decimalPattern('tr_TR');
  static final _num1 = NumberFormat.decimalPatternDigits(locale: 'tr_TR', decimalDigits: 1);
  static final _date = DateFormat('d MMM y', 'tr_TR');
  static final _dateShort = DateFormat('dd.MM.yy', 'tr_TR');
  static final _monthYear = DateFormat('MMM yy', 'tr_TR');

  static String tl(double v) => _tl.format(v);
  static String tlCompact(double v) => _tlCompact.format(v);
  static String signedTl(double v) => '${v > 0 ? '+' : ''}${_tl.format(v)}';
  static String number(double v) => _num.format(v);
  static String price(double v) => _price.format(v);
  static String units(double v) => _units.format(v);
  static String integer(num v) => _int.format(v);
  static String pct(double v) => '%${_num.format(v)}';
  static String signedPct(double v) =>
      '${v > 0
          ? '+'
          : v < 0
          ? '−'
          : ''}%${_num.format(v.abs())}';
  /// Grafik ekseni için kısa yüzde: "%250", "−%12".
  static String axisPct(double v) {
    final whole = (v - v.roundToDouble()).abs() < 0.05;
    final r = v.abs() >= 10 || whole
        ? v.round().abs().toString()
        : _num1.format(v.abs());
    return '${v < 0 ? '−' : ''}%$r';
  }

  static String date(DateTime d) => _date.format(d);
  static String dateShort(DateTime d) => _dateShort.format(d);
  static String monthYear(DateTime d) => _monthYear.format(d);

  /// "1.234,56" ya da "1234.56" gibi kullanıcı girişini sayıya çevirir.
  static double? parse(String s) {
    s = s.trim().replaceAll(' ', '').replaceAll('₺', '');
    if (s.isEmpty) return null;
    if (s.contains(',')) s = s.replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(s);
  }
}

/// Kazanç/kayıp renkleri (tema ile uyumlu).
extension PnlColors on BuildContext {
  Color pnlColor(double v) {
    final dark = Theme.of(this).brightness == Brightness.dark;
    if (v > 0) return dark ? const Color(0xFF34D399) : const Color(0xFF059669);
    if (v < 0) return dark ? const Color(0xFFFB7185) : const Color(0xFFE11D48);
    return Theme.of(this).colorScheme.onSurfaceVariant;
  }
}
