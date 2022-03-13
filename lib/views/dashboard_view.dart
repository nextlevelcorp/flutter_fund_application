import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'dart:collection';
import 'package:intl/intl.dart';
import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../main.dart';
import '../services/fetch_fund_values.dart';
import '../widgets/my_bottom_nav_bar.dart';
import '../widgets/admob.dart';

double roundDouble(double value, int places) {
  double mod = pow(10.0, places);
  return ((value * mod).round().toDouble() / mod);
}

curveFunc(AsyncSnapshot snapshot) {
  double totalAmount = snapshot.data
      .map((e) => e.purchaseAmount)
      .fold(0, (prev, amount) => prev + amount);

  Map data = {};

  snapshot.data.forEach((e) => data[e] = e.dateValueMapWithPercandPurcAmount);

  Map finalData = SplayTreeMap();

  final List<FlSpot> dashboardSpots = [];

  for (final key in data.keys) {
    for (final date in data[key].keys) {
      final initialValue = finalData[date];

      if (initialValue == null) {
        finalData[date] = (data[key][date]);
      } else {
        finalData[date] = (initialValue + data[key][date]);
      }
    }
  }

  finalData.updateAll((key, value) => value / totalAmount);

  finalData.forEach((key, value) => dashboardSpots.add(FlSpot(
      DateTime.parse(key).millisecondsSinceEpoch.toDouble(),
      roundDouble(value.toDouble(), 2))));

  //debugPrint(finalData.values.toString(), wrapWidth: 1024);
  //print(dashboardSpots);
  return (dashboardSpots);
}

class DashBoardView extends StatefulWidget {
  const DashBoardView({Key key}) : super(key: key);

  @override
  State<DashBoardView> createState() => _DashBoardViewState();
}

class _DashBoardViewState extends State<DashBoardView> {
  Card getColor(number) {
    if (number > 0) {
      return const Card(
        color: Colors.lightGreenAccent,
        elevation: 20,
        child: Icon(
          Icons.trending_up,
        ),
      );
    } else if (number < 0) {
      return const Card(
        color: Colors.red,
        elevation: 20,
        child: Icon(
          Icons.trending_down,
        ),
      );
    } else {
      return const Card(
        color: Colors.yellowAccent,
        elevation: 20,
        child: Icon(
          Icons.trending_flat,
        ),
      );
    }
  }

  Future _portfolioFuture;
  getPortfolio() async {
    return await Provider.of<FetchValues>(context, listen: false)
        .getFundValues();
  }

  @override
  void initState() {
    super.initState();

    _portfolioFuture = getPortfolio();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        return false;
      },
      child: Scaffold(
        persistentFooterButtons: const [AdMobBannerWidget()],
        bottomNavigationBar: const MyBottomNavBar(),
        resizeToAvoidBottomInset: false,
        body: Center(
          child: SingleChildScrollView(
            child: SafeArea(
              top: true,
              bottom: true,
              left: true,
              right: true,
              child: valueBox.values.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Image.asset(
                            'assets/empty_inbox.png',
                            width: 60.w,
                          ),
                          const Padding(
                            padding: EdgeInsets.all(16.0),
                            child: Center(
                              child: Text(
                                'Fon portföyünüz boş. ➕ tuşuna basarak fon ekleyiniz.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          )
                        ],
                      ),
                    )
                  : FutureBuilder(
                      future: _portfolioFuture,
                      // ignore: missing_return
                      builder: (BuildContext context, AsyncSnapshot snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          EasyLoading.show(status: 'Veriler alınıyor...');
                          return const SizedBox(
                            width: 0.0,
                            height: 0.0,
                          );
                        } else if (snapshot.connectionState ==
                            ConnectionState.done) {
                          if (snapshot.hasError) {
                            EasyLoading.showError('Bir hata oluştu.');
                            return const Text('Hata');
                          } else if (snapshot.hasData) {
                            EasyLoading.dismiss();
                            return ValueListenableBuilder(
                              valueListenable: valueBox.listenable(),
                              builder: (context, data, _) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Container(
                                      padding: const EdgeInsets.only(left: 8),
                                      width: double.infinity,
                                      child: const Text(
                                        'Pano',
                                        textAlign: TextAlign.start,
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      width: double.infinity,
                                      child: Text(
                                        'Toplam Fon adedi: ${snapshot.data.length}',
                                        textAlign: TextAlign.start,
                                        style:
                                            TextStyle(color: Colors.grey[700]),
                                      ),
                                    ),
                                    //SizedBox(height: 0.1.h),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: <Widget>[
                                        SizedBox(
                                          width: 45.w,
                                          height: 12.h,
                                          child: Card(
                                            elevation: 20,
                                            color: const Color.fromRGBO(
                                                241, 250, 238, 1),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceAround,
                                              children: <Widget>[
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: 20, left: 10),
                                                  child: Column(
                                                    children: <Widget>[
                                                      const Text(
                                                        'Toplam Yatırım',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                      Text(
                                                        '${snapshot.data.map((e) => e.purchaseAmount).fold(0, (prev, amount) => prev + amount)} ₺',
                                                        style: const TextStyle(
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 14.w,
                                                  height: 7.h,
                                                  child: const Card(
                                                    elevation: 20,
                                                    color: Color.fromRGBO(
                                                        250, 210, 225, 1),
                                                    child: Icon(
                                                      Icons.grading_sharp,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 45.w,
                                          height: 12.h,
                                          child: Card(
                                            elevation: 20,
                                            color: const Color.fromRGBO(
                                                241, 250, 238, 1),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.spaceAround,
                                              children: <Widget>[
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: 15, left: 10),
                                                  child: Column(
                                                    children: <Widget>[
                                                      const Text(
                                                        'Kazanç',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                      Text(
                                                        '${roundDouble(snapshot.data.map((e) => e.returnAmount).fold(0, (prev, amount) => prev + amount), 2)} ₺',
                                                        style: const TextStyle(
                                                          fontSize: 14,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                      Text(
                                                        '(${roundDouble((snapshot.data.map((e) => e.returnAmount).fold(0, (prev, amount) => prev + amount) / snapshot.data.map((e) => e.purchaseAmount).fold(0, (prev, amount) => prev + amount) * 100), 2)}) %',
                                                        style: const TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                SizedBox(
                                                  width: 14.w,
                                                  height: 7.h,
                                                  child: getColor(roundDouble(
                                                      snapshot.data
                                                          .map((e) =>
                                                              e.returnAmount)
                                                          .fold(
                                                              0,
                                                              (prev, amount) =>
                                                                  prev +
                                                                  amount),
                                                      2)),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(
                                      height: 1.5.h,
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      width: double.infinity,
                                      child: const Text(
                                        'Portföy % Getiri Gidişatı',
                                        textAlign: TextAlign.start,
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Divider(height: 0.5.h),
                                    Card(
                                      elevation: 20,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        margin: const EdgeInsets.all(6),
                                        width: 90.w,
                                        height: 47.h,
                                        child: curveFunc(snapshot).length < 2
                                            ? const Padding(
                                                padding: EdgeInsets.all(2.0),
                                                child: Center(
                                                  child: Text(
                                                      'Bugün alınan bir fonunuz olduğundan dolayı, grafik oluşturmak için henüz yeterli veri bulunmamaktadır.'),
                                                ),
                                              )
                                            : LineChart(
                                                LineChartData(
                                                  backgroundColor: Colors.white,
                                                  axisTitleData:
                                                      FlAxisTitleData(
                                                    show: true,
                                                    leftTitle: AxisTitle(
                                                      showTitle: true,
                                                      reservedSize: 5,
                                                      margin: 1,
                                                      titleText: 'Getiri (%)',
                                                    ),
                                                    bottomTitle: AxisTitle(
                                                      showTitle: true,
                                                      reservedSize: 5,
                                                      margin: 1,
                                                      titleText: 'Tarih',
                                                    ),
                                                  ),
                                                  borderData: FlBorderData(
                                                    show: true,
                                                  ),
                                                  gridData: FlGridData(
                                                    show: true,
                                                    getDrawingHorizontalLine:
                                                        (value) {
                                                      return FlLine(
                                                        color: const Color(
                                                            0xff37434d),
                                                        strokeWidth: 0.1,
                                                      );
                                                    },
                                                    getDrawingVerticalLine:
                                                        (value) {
                                                      return FlLine(
                                                        color: const Color(
                                                            0xff37434d),
                                                        strokeWidth: 0.1,
                                                      );
                                                    },
                                                  ),
                                                  titlesData: FlTitlesData(
                                                    rightTitles: SideTitles(
                                                      showTitles: false,
                                                    ),
                                                    topTitles: SideTitles(
                                                      showTitles: false,
                                                    ),
                                                    leftTitles: SideTitles(
                                                      //interval: 5,
                                                      showTitles: true,
                                                      reservedSize: 25,
                                                    ),
                                                    bottomTitles: SideTitles(
                                                      //interval: 1000,
                                                      showTitles: true,
                                                      reservedSize: 50,
                                                      rotateAngle: 45,
                                                      getTitles: (value) {
                                                        final DateTime date = DateTime
                                                            .fromMillisecondsSinceEpoch(
                                                                value.toInt());
                                                        return DateFormat(
                                                                'dd.MM.yy')
                                                            .format(date);
                                                      },
                                                    ),
                                                  ),
                                                  lineBarsData: [
                                                    LineChartBarData(
                                                      spots:
                                                          curveFunc(snapshot),
                                                      isCurved: false,
                                                      barWidth: 3,
                                                      isStrokeCapRound: true,
                                                      colors: _gradientColors,
                                                      colorStops: const [
                                                        0.25,
                                                        0.5,
                                                        0.75,
                                                      ],
                                                      gradientFrom:
                                                          const Offset(0.5, 0),
                                                      gradientTo:
                                                          const Offset(0.5, 1),
                                                      dotData: FlDotData(
                                                        show: false,
                                                      ),
                                                      belowBarData: BarAreaData(
                                                        show: true,
                                                        colors: _gradientColors
                                                            .map((color) => color
                                                                .withOpacity(
                                                                    0.3))
                                                            .toList(),
                                                        gradientColorStops: const [
                                                          0.25,
                                                          0.5,
                                                          0.75,
                                                        ],
                                                        gradientFrom:
                                                            const Offset(
                                                                0.5, 0),
                                                        gradientTo:
                                                            const Offset(
                                                                0.5, 1),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            );
                          } else {
                            EasyLoading.show(status: 'Veriler alınıyor...');
                            return const SizedBox(
                              width: 0.0,
                              height: 0.0,
                            );
                          }
                        } else {
                          return Text('State: ${snapshot.connectionState}');
                        }
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

final List<Color> _gradientColors = <Color>[
  const Color(0xFF6FFF7C),
  const Color(0xFF0087FF),
  const Color(0xFF5620FF),
  const Color(0xFFD32F2F),
];
