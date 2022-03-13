// returns all values of the selected fund details
import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../main.dart';
import '../models/value.dart';
import '../models/item.dart';

double roundDouble(double value, int places) {
  double mod = pow(10.0, places);
  return ((value * mod).round().toDouble() / mod);
}

class FetchValues extends ChangeNotifier {
  Future<void> getFundValues() async {
    List<Item> items = [];
    List jsonDataList = [];
    List detailValueList = [];

    await Future.forEach(valueBox.values, (Value v) async {
      List responses = await Future.wait([
        http.get(Uri.parse(
            'https://ws.spk.gov.tr/PortfolioValues/api/PortfoyDegerleri/${v.name}/4/${v.date}/${DateFormat('MM-dd-yyyy').format(DateTime.now())}'))
      ]);
      //print(responses.length);

      Future.forEach(responses, (var response) async {
        if (response.statusCode == 200) {
          var jsonData = json.decode(response.body);

          jsonDataList.add(jsonData);
          detailValueList.add(v);

          //print(jsonDataList.length);
        }
        /* else {
      throw Exception('Failed to load data');
    } */
      });
    });

    await Future.forEach(jsonDataList, (var i) async {
      List valueList = await i.map((e) => e["BirimPayDegeri"]).toList();

      List valueListWithPercentage = [];
      List valueListWithPercAndPurcAmount = [];

      for (var n = 0; n < valueList.length - 1; n++) {
        valueListWithPercentage
            .add(((valueList[n + 1] - valueList[0]) / valueList[0] * 100));

        valueListWithPercAndPurcAmount.add(
            ((valueList[n + 1] - valueList[0]) / valueList[0] * 100) *
                (detailValueList[jsonDataList.indexOf(i)].purchaseAmount));
      }

      valueListWithPercentage.insert(0, 0);

      valueListWithPercAndPurcAmount.insert(0, 0);

      Map dateValueMapWithPercentage = Map.fromIterables(
          i.map((e) => e["Tarih"]).toList(), valueListWithPercentage);

      List<FlSpot> spots = [];

      spots = [];
      dateValueMapWithPercentage.forEach((key, value) => spots.add(FlSpot(
          DateTime.parse(key).millisecondsSinceEpoch.toDouble(),
          roundDouble(value.toDouble(), 2))));

      Item item = Item(
        key: detailValueList[jsonDataList.indexOf(i)].key,
        code: i[0]['FonKodu'],
        name: i[0]['FonUnvani'],
        value: i[0]['BirimPayDegeri'],
        purchaseAmount: detailValueList[jsonDataList.indexOf(i)].purchaseAmount,
        returnAmount: ((((i.map((e) => e["BirimPayDegeri"]).toList())[
                            (i.map((e) => e["BirimPayDegeri"]).toList())
                                    .length -
                                1] -
                        (i.map((e) => e["BirimPayDegeri"]).toList())[0]) /
                    (i.map((e) => e["BirimPayDegeri"]).toList())[0]) *
                detailValueList[jsonDataList.indexOf(i)].purchaseAmount)
            .toDouble(),
        percentageReturn: (((i.map((e) => e["BirimPayDegeri"]).toList())[
                        (i.map((e) => e["BirimPayDegeri"]).toList()).length -
                            1] -
                    (i.map((e) => e["BirimPayDegeri"]).toList())[0]) /
                (i.map((e) => e["BirimPayDegeri"]).toList())[0]) *
            100,
        purchaseDate:
            DateFormat('dd.MM.yyyy').format(DateTime.parse(i[0]['Tarih'])),
        unitPriceAtToday: i[i.length - 1]['BirimPayDegeri'],
        dateList: i.map((e) => e["Tarih"]).toList(),
        dateListParsed: (i.map((e) => e["Tarih"]).toList())
            .map((e) => DateTime.parse(e))
            .toList(),
        valueList: i.map((e) => e["BirimPayDegeri"]).toList(),
        valueListwithPercentage: valueListWithPercentage,
        dateValueMap: Map.fromIterables(
            (i.map((e) => e["Tarih"]).toList())
                .map((e) => DateTime.parse(e))
                .toList(),
            (i.map((e) => e["BirimPayDegeri"]).toList())),
        dateValueMapWithPercentage: Map.fromIterables(
            i.map((e) => e["Tarih"]).toList(), valueListWithPercentage),
        dateValueMapWithPercandPurcAmount: Map.fromIterables(
            i.map((e) => e["Tarih"]).toList(), valueListWithPercAndPurcAmount),
        spots: spots,
      );

      return items.add(item);
    });

    return items;
  }
}
