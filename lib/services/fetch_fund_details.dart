import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class FetchFundDetails extends ChangeNotifier {
  List<dynamic> getFundDatas;
  double getAmount;

  FetchFundDetails({
    this.getFundDatas,
    this.getAmount,
  });

// returns fund code according to name controller index
  Future<void> matchSelectedFund() async {
    var response = await http
        .get(Uri.parse('https://ws.spk.gov.tr/PortfolioValues/api/Funds/4'));

    if (response.statusCode == 200) {
      getFundDatas = json.decode(response.body);
    } /* else {
      throw Exception('Veri yüklenemedi');
    } */
    notifyListeners();
  }

// returns fund amount according to name controller index
  Future<void> getSelectedFundAmount({selectedCode, selectedDate}) async {
    var response = await http.get(Uri.parse(
        'https://ws.spk.gov.tr/PortfolioValues/api/PortfoyDegerleri/$selectedCode/4/$selectedDate/${DateFormat('MM-dd-yyyy').format(DateTime.now())}'));

    if (response.statusCode == 200) {
      var jsonData = json.decode(response.body);

      getAmount = jsonData[0]['BirimPayDegeri'];
    } /* else {
      throw Exception('Veri yüklenemedi');
    } */
    notifyListeners();
  }
}
