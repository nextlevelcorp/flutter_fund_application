import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/transaction.dart';

/// İşlemleri, izleme listesini ve ayarları cihazda saklar.
class PortfolioStore {
  PortfolioStore(this._prefs);
  final SharedPreferences _prefs;

  static const _txKey = 'portfolio:transactions';
  static const _watchKey = 'portfolio:watchlist';

  List<FundTransaction> loadTransactions() {
    final raw = _prefs.getString(_txKey);
    if (raw == null) return [];
    return [
      for (final j in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
        FundTransaction.fromJson(j)
    ];
  }

  Future<void> saveTransactions(List<FundTransaction> txs) =>
      _prefs.setString(_txKey, jsonEncode([for (final t in txs) t.toJson()]));

  Set<String> loadWatchlist() => (_prefs.getStringList(_watchKey) ?? []).toSet();

  Future<void> saveWatchlist(Set<String> codes) =>
      _prefs.setStringList(_watchKey, codes.toList()..sort());

  /// Yedek: tüm işlemler ve izleme listesi tek bir JSON metni olarak.
  String exportBackup(List<FundTransaction> txs, Set<String> watchlist) =>
      const JsonEncoder.withIndent('  ').convert({
        'app': 'fon_takip',
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'transactions': [for (final t in txs) t.toJson()],
        'watchlist': watchlist.toList()..sort(),
      });

  static (List<FundTransaction>, Set<String>) parseBackup(String text) {
    final j = jsonDecode(text);
    if (j is! Map<String, dynamic> || j['app'] != 'fon_takip') {
      throw const FormatException('Bu bir Fon Takip yedeği değil.');
    }
    return (
      [
        for (final t in (j['transactions'] as List).cast<Map<String, dynamic>>())
          FundTransaction.fromJson(t)
      ],
      ((j['watchlist'] as List?) ?? const []).cast<String>().toSet(),
    );
  }
}
