import 'package:flutter/material.dart';
import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';

import '../main.dart';
import '../services/fetch_fund_values.dart';
import '../models/old_item.dart';
import '../widgets/my_bottom_nav_bar.dart';
import '../widgets/admob.dart';

double roundDouble(double value, int places) {
  double mod = pow(10.0, places);
  return ((value * mod).round().toDouble() / mod);
}

class PortfolioView extends StatefulWidget {
  const PortfolioView({Key key}) : super(key: key);

  @override
  State<PortfolioView> createState() => _PortfolioViewState();
}

class _PortfolioViewState extends State<PortfolioView> {
  bool _customTileExpanded = false;

  Color getColor(number) {
    if (number > 0) {
      return Colors.green;
    } else if (number < 0) {
      return Colors.red;
    } else {
      return Colors.yellow[700];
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
        body: SafeArea(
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
                    if (snapshot.connectionState == ConnectionState.waiting) {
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
                        return Column(
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.only(left: 8, top: 8),
                              width: double.infinity,
                              child: const Text(
                                'Fon Portföyü',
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
                                style: TextStyle(color: Colors.grey[700]),
                              ),
                            ),
                            Expanded(
                              child: ValueListenableBuilder(
                                valueListenable: valueBox.listenable(),
                                builder: (context, data, _) {
                                  return ListView.builder(
                                    scrollDirection: Axis.vertical,
                                    reverse: false,
                                    physics: const BouncingScrollPhysics(),
                                    shrinkWrap: true,
                                    itemCount: snapshot.data.length,
                                    itemBuilder: (context, index) {
                                      return Slidable(
                                        key: Key(snapshot.data[index].key),
                                        enabled: _customTileExpanded == false,
                                        endActionPane: ActionPane(
                                          motion: const ScrollMotion(),
                                          children: [
                                            SlidableAction(
                                              onPressed: (_) {
                                                OldItem oldItem = OldItem(
                                                  key: snapshot.data[index].key,
                                                  code:
                                                      snapshot.data[index].code,
                                                  name:
                                                      snapshot.data[index].name,
                                                  purchaseAmount: snapshot
                                                      .data[index]
                                                      .purchaseAmount,
                                                  percentageReturn: snapshot
                                                      .data[index]
                                                      .percentageReturn,
                                                  returnAmount: snapshot
                                                      .data[index].returnAmount,
                                                  purchaseDate: snapshot
                                                      .data[index].purchaseDate,
                                                  sellDate: DateFormat(
                                                          'dd.MM.yyyy')
                                                      .format(DateTime.now())
                                                      .toString(),
                                                );

                                                oldItemBox.add(oldItem);

                                                valueBox.deleteAt(valueBox
                                                    .values
                                                    .cast()
                                                    .toList()
                                                    .indexWhere((v) =>
                                                        v.key ==
                                                        snapshot
                                                            .data[index].key));

                                                setState(() {
                                                  _portfolioFuture =
                                                      getPortfolio();
                                                });

                                                Future.delayed(
                                                    const Duration(seconds: 4));

                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(SnackBar(
                                                  behavior:
                                                      SnackBarBehavior.floating,
                                                  backgroundColor: Colors.blue,
                                                  content: Row(
                                                    children: <Widget>[
                                                      const Icon(
                                                        Icons.archive_sharp,
                                                        color: Colors.white,
                                                      ),
                                                      SizedBox(
                                                        width: 1.h,
                                                      ),
                                                      const Text(
                                                        'Fon geçmiş birikimler sekmesine eklendi.',
                                                        style: TextStyle(
                                                            color:
                                                                Colors.white),
                                                      )
                                                    ],
                                                  ),
                                                  duration: const Duration(
                                                      milliseconds: 2500),
                                                ));
                                              },
                                              backgroundColor: Colors.teal,
                                              foregroundColor: Colors.white,
                                              icon: Icons.archive,
                                              label: 'Arşivle',
                                            ),
                                            SlidableAction(
                                              onPressed: (_) {
                                                valueBox.deleteAt(valueBox
                                                    .values
                                                    .cast()
                                                    .toList()
                                                    .indexWhere((v) =>
                                                        v.key ==
                                                        snapshot
                                                            .data[index].key));

                                                setState(() {
                                                  _portfolioFuture =
                                                      getPortfolio();
                                                });

                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(SnackBar(
                                                  behavior:
                                                      SnackBarBehavior.floating,
                                                  backgroundColor: Colors.red,
                                                  content: Row(
                                                    children: <Widget>[
                                                      const Icon(
                                                        Icons.delete_forever,
                                                        color: Colors.white,
                                                      ),
                                                      SizedBox(
                                                        width: 1.h,
                                                      ),
                                                      const Text(
                                                        'Fon portföyünüzden çıkarıldı.',
                                                        style: TextStyle(
                                                            color:
                                                                Colors.white),
                                                      )
                                                    ],
                                                  ),
                                                  duration: const Duration(
                                                      milliseconds: 2500),
                                                ));
                                              },
                                              backgroundColor: Colors.red,
                                              foregroundColor: Colors.white,
                                              icon: Icons.delete,
                                              label: 'Sil',
                                            ),
                                          ],
                                        ),
                                        child: Card(
                                          elevation: 5,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                          child: ExpansionTile(
                                            collapsedTextColor: Colors.black,
                                            textColor: Colors.black,
                                            onExpansionChanged:
                                                (bool expanded) {
                                              setState(() =>
                                                  _customTileExpanded =
                                                      expanded);
                                            },
                                            leading: Padding(
                                              padding:
                                                  const EdgeInsets.all(0.0),
                                              child: Container(
                                                height: 5.h,
                                                width: 10.w,
                                                margin: const EdgeInsets.all(0),
                                                padding:
                                                    const EdgeInsets.all(0),
                                                decoration: const BoxDecoration(
                                                    color: Colors.lime),
                                                child: Center(
                                                  child: Text(
                                                    snapshot.data[index].code,
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            trailing: Icon(
                                              _customTileExpanded
                                                  ? Icons.arrow_drop_down
                                                  : Icons.arrow_drop_down,
                                            ),
                                            title: Container(
                                              padding: const EdgeInsets.only(
                                                  bottom: 10),
                                              child: Text(
                                                snapshot.data[index].name,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            subtitle: Column(
                                              children: <Widget>[
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 2),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text(
                                                        'Alış tarihi : ${snapshot.data[index].purchaseDate}',
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                      Text(
                                                        'Getiri : ${roundDouble(snapshot.data[index].percentageReturn, 2).toString()} %',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: getColor(snapshot
                                                              .data[index]
                                                              .percentageReturn
                                                              .toDouble()),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 2),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: <Widget>[
                                                      Text(
                                                        'Yatırım : ${snapshot.data[index].purchaseAmount.toString()} ₺',
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                      Text(
                                                        'Getiri : ${roundDouble(snapshot.data[index].returnAmount, 2).toString()} ₺',
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: getColor(
                                                              snapshot
                                                                  .data[index]
                                                                  .returnAmount
                                                                  .toDouble()),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            children: [
                                              const Divider(),
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(12),
                                                width: double.infinity,
                                                height: 25.h,
                                                child: snapshot.data[index]
                                                            .spots.length <
                                                        2
                                                    ? const Padding(
                                                        padding:
                                                            EdgeInsets.all(2.0),
                                                        child: Center(
                                                          child: Text(
                                                              'Fon bugün alındığından dolayı, grafik oluşturmak için henüz yeterli veri bulunmamaktadır.'),
                                                        ),
                                                      )
                                                    : LineChart(
                                                        LineChartData(
                                                          axisTitleData:
                                                              FlAxisTitleData(
                                                            show: true,
                                                            leftTitle:
                                                                AxisTitle(
                                                              showTitle: true,
                                                              reservedSize: 5,
                                                              margin: 1,
                                                              titleText:
                                                                  'Getiri (%)',
                                                              textStyle:
                                                                  const TextStyle(
                                                                color: Colors
                                                                    .black,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                fontSize: 10,
                                                              ),
                                                            ),
                                                            bottomTitle:
                                                                AxisTitle(
                                                              showTitle: true,
                                                              reservedSize: 5,
                                                              margin: 1,
                                                              titleText:
                                                                  'Tarih',
                                                              textStyle:
                                                                  const TextStyle(
                                                                color: Colors
                                                                    .black,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                fontSize: 10,
                                                              ),
                                                            ),
                                                          ),
                                                          borderData:
                                                              FlBorderData(
                                                            show: true,
                                                          ),
                                                          gridData: FlGridData(
                                                            show: true,
                                                            drawVerticalLine:
                                                                true,
                                                            drawHorizontalLine:
                                                                true,
                                                          ),
                                                          titlesData:
                                                              FlTitlesData(
                                                            rightTitles:
                                                                SideTitles(
                                                              showTitles: false,
                                                            ),
                                                            topTitles:
                                                                SideTitles(
                                                              showTitles: false,
                                                            ),
                                                            leftTitles:
                                                                SideTitles(
                                                              //interval: 10,
                                                              showTitles: true,
                                                              reservedSize: 20,
                                                              getTextStyles: (context,
                                                                      value) =>
                                                                  const TextStyle(
                                                                color: Color(
                                                                    0xff68737d),
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                fontSize: 10,
                                                              ),
                                                            ),
                                                            bottomTitles:
                                                                SideTitles(
                                                              //interval: 1000,
                                                              showTitles: true,
                                                              reservedSize: 40,
                                                              getTextStyles: (context,
                                                                      value) =>
                                                                  const TextStyle(
                                                                color: Color(
                                                                    0xff68737d),
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                fontSize: 10,
                                                              ),
                                                              rotateAngle: 45,
                                                              getTitles:
                                                                  (value) {
                                                                final DateTime
                                                                    date =
                                                                    DateTime.fromMillisecondsSinceEpoch(
                                                                        value
                                                                            .toInt());
                                                                return DateFormat(
                                                                        'dd.MM.yy')
                                                                    .format(
                                                                        date);
                                                              },
                                                            ),
                                                          ),
                                                          lineBarsData: [
                                                            LineChartBarData(
                                                              spots: snapshot
                                                                  .data[index]
                                                                  .spots,
                                                              barWidth: 1,
                                                              isStrokeCapRound:
                                                                  true,
                                                              colors:
                                                                  _gradientColors,
                                                              colorStops: const [
                                                                0.25,
                                                                0.5,
                                                                0.75
                                                              ],
                                                              gradientFrom:
                                                                  const Offset(
                                                                      0.5, 0),
                                                              gradientTo:
                                                                  const Offset(
                                                                      0.5, 1),
                                                              dotData: FlDotData(
                                                                  show: false),
                                                              belowBarData:
                                                                  BarAreaData(
                                                                show: true,
                                                                colors: _gradientColors
                                                                    .map((color) =>
                                                                        color.withOpacity(
                                                                            0.3))
                                                                    .toList(),
                                                                gradientColorStops: const [
                                                                  0.25,
                                                                  0.5,
                                                                  0.75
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
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                          ],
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
    );
  }

  final List<Color> _gradientColors = <Color>[
    const Color(0xFF6FFF7C),
    const Color(0xFF0087FF),
    const Color(0xFF5620FF),
    const Color(0xFFD32F2F),
  ];
}
