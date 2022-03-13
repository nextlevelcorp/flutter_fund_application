class Item {
  final String key;
  final String code;
  final String name;
  final double value;
  final double purchaseAmount;
  final double returnAmount;
  final double percentageReturn;
  final String purchaseDate;
  final double unitPriceAtToday;
  final List dateList;
  final List dateListParsed;
  final List valueList;
  final List valueListwithPercentage;
  final Map dateValueMap;
  final Map dateValueMapWithPercentage;
  final Map dateValueMapWithPercandPurcAmount;
  final List spots;

  Item(
      {this.key,
      this.code,
      this.name,
      this.value,
      this.purchaseAmount,
      this.returnAmount,
      this.percentageReturn,
      this.purchaseDate,
      this.unitPriceAtToday,
      this.dateList,
      this.dateListParsed,
      this.valueList,
      this.valueListwithPercentage,
      this.dateValueMap,
      this.dateValueMapWithPercentage,
      this.dateValueMapWithPercandPurcAmount,
      this.spots});
}
