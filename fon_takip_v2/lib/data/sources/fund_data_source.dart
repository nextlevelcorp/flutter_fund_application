import '../models/fund.dart';

/// Uygulamanın fon verisini nereden aldığını soyutlar.
///
/// TEFAS resmî ve belgelenmiş bir API sunmadığı için tek bir kaynağa bağlı
/// kalmak riskli. Ekranlar yalnızca bu arayüzü bilir; kaynak Ayarlar'dan
/// değiştirilebilir (TEFAS doğrudan, kendi statik JSON sunucunuz, demo).
abstract class FundDataSource {
  String get id;
  String get displayName;

  /// Tüm fonların listesi (kod, ad, tür, dönemsel getiriler).
  Future<List<FundSummary>> fetchFundList();

  /// Bir fonun günlük birim pay fiyatları, eskiden yeniye sıralı.
  Future<List<PricePoint>> fetchHistory(String code, FundPeriod period);

  /// Fon detayları. Kaynak desteklemiyorsa `null` döner.
  Future<FundDetail?> fetchDetail(FundSummary summary);
}

class DataSourceException implements Exception {
  DataSourceException(this.message, {this.retryable = false});
  final String message;
  final bool retryable;

  @override
  String toString() => message;
}
