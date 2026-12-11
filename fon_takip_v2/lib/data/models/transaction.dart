enum TxType { buy, sell }

/// Kullanıcının bir fonda yaptığı alım ya da satım işlemi.
///
/// Eski uygulamada her kayıt "tutar + tarih"ti ve satış ayrı bir kutuya
/// taşınıyordu. Burada her işlem pay adedi ve birim fiyatla tutulur; böylece
/// aynı fona birden çok alım, kısmi satış ve gerçekleşen kâr/zarar mümkün olur.
class FundTransaction {
  const FundTransaction({
    required this.id,
    required this.fundCode,
    required this.fundName,
    required this.type,
    required this.date,
    required this.units,
    required this.unitPrice,
    this.note,
  });

  final String id;
  final String fundCode;
  final String fundName;
  final TxType type;
  final DateTime date;
  final double units;
  final double unitPrice;
  final String? note;

  double get amount => units * unitPrice;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fundCode': fundCode,
        'fundName': fundName,
        'type': type.name,
        'date': date.toIso8601String(),
        'units': units,
        'unitPrice': unitPrice,
        if (note != null) 'note': note,
      };

  factory FundTransaction.fromJson(Map<String, dynamic> j) => FundTransaction(
        id: j['id'] as String,
        fundCode: j['fundCode'] as String,
        fundName: j['fundName'] as String? ?? '',
        type: TxType.values.byName(j['type'] as String),
        date: DateTime.parse(j['date'] as String),
        units: (j['units'] as num).toDouble(),
        unitPrice: (j['unitPrice'] as num).toDouble(),
        note: j['note'] as String?,
      );
}
