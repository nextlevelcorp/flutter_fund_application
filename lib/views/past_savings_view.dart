import 'package:flutter/material.dart';
import 'dart:math';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:sizer/sizer.dart';

import '../main.dart';
import '../widgets/my_bottom_nav_bar.dart';
import '../widgets/admob.dart';

double roundDouble(double value, int places) {
  double mod = pow(10.0, places);
  return ((value * mod).round().toDouble() / mod);
}

class PastSavingsView extends StatefulWidget {
  const PastSavingsView({Key key}) : super(key: key);

  @override
  State<PastSavingsView> createState() => _PastSavingsViewState();
}

class _PastSavingsViewState extends State<PastSavingsView> {
  Color getColor(number) {
    if (number > 0) {
      return Colors.green;
    } else if (number < 0) {
      return Colors.red;
    } else {
      return Colors.yellow[700];
    }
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
          child: oldItemBox.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/empty_inbox.png',
                        width: 60.w,
                      ),
                      const Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Center(
                          child: Text(
                            'Arşivinizde henüz fon bulunmamaktadır.',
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
              : Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.only(left: 8, top: 8),
                      width: double.infinity,
                      child: const Text(
                        'Geçmiş Birikimlerim',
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
                        'Arşivdeki Fon adedi: ${oldItemBox.length}',
                        textAlign: TextAlign.start,
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        Container(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            'Toplam Yatırım: ${roundDouble(oldItemBox.values.map((e) => e.purchaseAmount).fold(0, (prev, amount) => prev + amount), 2)} ₺',
                            textAlign: TextAlign.start,
                            style: TextStyle(color: Colors.grey[700]),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            'Toplam Getiri: ${roundDouble(oldItemBox.values.map((e) => e.returnAmount).fold(0, (prev, amount) => prev + amount), 2)} ₺',
                            textAlign: TextAlign.start,
                            style: TextStyle(color: Colors.grey[700]),
                          ),
                        ),
                      ],
                    ),
                    Flexible(
                      child: ListView.builder(
                        scrollDirection: Axis.vertical,
                        reverse: true,
                        shrinkWrap: true,
                        itemCount: oldItemBox.length,
                        itemBuilder: (context, index) {
                          return Slidable(
                            key: Key(
                                oldItemBox.values.cast().toList()[index].key),
                            endActionPane: ActionPane(
                              motion: const ScrollMotion(),
                              children: [
                                SlidableAction(
                                  onPressed: (_) {
                                    oldItemBox.deleteAt(oldItemBox.values
                                        .cast()
                                        .toList()
                                        .indexWhere((i) =>
                                            i.key ==
                                            oldItemBox.values
                                                .cast()
                                                .toList()[index]
                                                .key));

                                    setState(() {});
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(SnackBar(
                                      behavior: SnackBarBehavior.floating,
                                      backgroundColor: Colors.red,
                                      content: Row(
                                        children: [
                                          const Icon(
                                            Icons.delete_forever,
                                            color: Colors.white,
                                          ),
                                          SizedBox(
                                            width: 1.h,
                                          ),
                                          const Text(
                                            'Fon arşivinizden silindi.',
                                            style:
                                                TextStyle(color: Colors.white),
                                          )
                                        ],
                                      ),
                                      duration:
                                          const Duration(milliseconds: 2500),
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
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: ListTile(
                                textColor: Colors.black,
                                leading: Padding(
                                  padding: const EdgeInsets.all(0.0),
                                  child: Container(
                                    height: 5.h,
                                    width: 10.w,
                                    margin: const EdgeInsets.all(0),
                                    padding: const EdgeInsets.all(0),
                                    decoration: const BoxDecoration(
                                      color: Color.fromRGBO(255, 241, 230, 1),
                                    ),
                                    child: Center(
                                      child: Text(
                                        oldItemBox.values
                                            .cast()
                                            .toList()[index]
                                            .code,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                ),
                                title: Container(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Text(
                                    oldItemBox.values
                                        .cast()
                                        .toList()[index]
                                        .name,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                subtitle: Column(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Alış tarihi : ${oldItemBox.values.cast().toList()[index].purchaseDate}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                            ),
                                          ),
                                          Text(
                                            'Getiri : ${roundDouble(oldItemBox.values.cast().toList()[index].percentageReturn, 2).toString()} %',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: getColor(oldItemBox.values
                                                  .cast()
                                                  .toList()[index]
                                                  .percentageReturn
                                                  .toDouble()),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Yatırım : ${oldItemBox.values.cast().toList()[index].purchaseAmount.toString()} ₺',
                                            style: const TextStyle(
                                              fontSize: 11,
                                            ),
                                          ),
                                          Text(
                                            'Getiri : ${roundDouble(oldItemBox.values.cast().toList()[index].returnAmount, 2).toString()} ₺',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: getColor(oldItemBox.values
                                                  .cast()
                                                  .toList()[index]
                                                  .returnAmount
                                                  .toDouble()),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      'Satış tarihi : ${oldItemBox.values.cast().toList()[index].sellDate}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.blueGrey,
                                      ),
                                    ),
                                  ],
                                ),
                                trailing: SizedBox(
                                  height: 1.h,
                                  width: 1.w,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
