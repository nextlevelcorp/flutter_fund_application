import 'package:hive/hive.dart';

part 'value.g.dart';

@HiveType(typeId: 0)
class Value {
  @HiveField(0)
  dynamic key;
  @HiveField(1)
  String name;
  @HiveField(2)
  String date;
  @HiveField(3)
  double purchaseAmount;

  Value({
    this.key,
    this.name,
    this.date,
    this.purchaseAmount,
  });
}
