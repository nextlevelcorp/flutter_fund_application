import 'package:hive/hive.dart';

part 'old_item.g.dart';

@HiveType(typeId: 1)
class OldItem {
  @HiveField(0)
  final String key;
  @HiveField(1)
  final String code;
  @HiveField(2)
  final String name;
  @HiveField(3)
  final double purchaseAmount;
  @HiveField(4)
  final double returnAmount;
  @HiveField(5)
  final double percentageReturn;
  @HiveField(6)
  final String purchaseDate;
  @HiveField(7)
  final String sellDate;

  OldItem({
    this.key,
    this.code,
    this.name,
    this.purchaseAmount,
    this.returnAmount,
    this.percentageReturn,
    this.purchaseDate,
    this.sellDate,
  });
}
