import 'package:flutter/material.dart';
import 'package:flutter_fund_application/views/portfolio_view.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:substring_highlight/substring_highlight.dart';

import '../main.dart';
import '../services/fetch_fund_details.dart';
import '../models/value.dart';
import '../services/fetch_fund_values.dart';

class FormView extends StatefulWidget {
  const FormView({Key key}) : super(key: key);

  @override
  State<FormView> createState() => _FormViewState();
}

class _FormViewState extends State<FormView> {
  // fetch all fund values for autocomplete textfield
  bool isLoading = false;

  List<String> autoCompleteData;

  Future fetchAutoCompleteData() async {
    setState(() {
      isLoading = true;
    });

    var response = await http
        .get(Uri.parse('https://ws.spk.gov.tr/PortfolioValues/api/Funds/4'));

    if (response.statusCode == 200) {
      final List getFundDatas = json.decode(response.body);

// lists all fund names
      List<String> getAllFundNames =
          getFundDatas.map((e) => e['Adi'].toString()).toList().cast<String>();

      setState(() {
        isLoading = false;
        autoCompleteData = getAllFundNames;
      });
    } /* else {
      throw Exception('Veri yüklenemedi');
    } */
  }

  // _formKey is a GlobalKey to control the state of the Form
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // _nameController is an object of class TextEditingController that gives us access to the input string typed in the "Fon İsmi" input field.
  TextEditingController _nameController = TextEditingController();

  // _dateController is an object of class TextEditingController that gives us access to the input string typed in the "Alış Tarihi" input field.
  final TextEditingController _dateController = TextEditingController();

  // _amountController is an object of class TextEditingController that gives us access to the input string typed in the "Alınan Miktar" input field.
  final TextEditingController _amountController = TextEditingController();

  // date picker function
  String selectedDate;
  String showedDate;

  Future<void> _datePicker() async {
    await showDatePicker(
      locale: const Locale("tr", "TR"),
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2016, 1, 1),
      lastDate: DateTime.now(),
    ).then((pickedDate) {
      if (pickedDate == null) {
        return;
      }
      selectedDate = DateFormat('MM-dd-yyyy').format(pickedDate);
      showedDate = DateFormat('dd.MM.yyyy').format(pickedDate);

      setState(() {
        _dateController.text = showedDate;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.add_sharp),
      // onPressed -> open modal bottom sheet to fill form
      onPressed: () async {
        await fetchAutoCompleteData();
        showModalBottomSheet(
          useRootNavigator: true,
          backgroundColor: Colors.white,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(15.0)),
          ),
          context: context,
          builder: (context) {
            return SingleChildScrollView(
              // form inside the modal bottom sheet to control all those TextFormFields below in a single place
              child: Container(
                // keyboard management
                padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom),
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : Form(
                        key: _formKey,
                        child: Column(
                          children: <Widget>[
                            const Padding(
                              padding: EdgeInsets.all(5),
                            ),

                            // fund name
                            Container(
                              padding: const EdgeInsets.only(
                                  left: 20, top: 20, bottom: 5),
                              width: double.infinity,
                              child: const Text(
                                'Fon İsmi',
                                textAlign: TextAlign.left,
                              ),
                            ),

                            // fund name field with autocomplete
                            SizedBox(
                              width: 340,
                              child: Autocomplete(
                                optionsBuilder:
                                    (TextEditingValue textEditingValue) {
                                  if (textEditingValue.text.isEmpty) {
                                    return const Iterable<String>.empty();
                                  } else {
                                    return autoCompleteData.where((word) => word
                                        .toUpperCase()
                                        .contains(textEditingValue.text
                                            .toUpperCase()));
                                  }
                                },
                                onSelected: (selectedString) {
                                  selectedString = _nameController;
                                },
                                optionsViewBuilder: (context,
                                    Function(String) onSelected, options) {
                                  return Material(
                                    elevation: 4,
                                    color: Colors.white,
                                    child: ListView.separated(
                                        padding:
                                            const EdgeInsets.only(right: 16),
                                        itemBuilder: (context, index) {
                                          final option =
                                              options.elementAt(index);
                                          return ListTile(
                                            title: SubstringHighlight(
                                              text: option.toString(),
                                              term: _nameController.text,
                                              textStyleHighlight:
                                                  const TextStyle(
                                                color: Colors.red,
                                                fontWeight: FontWeight.w700,
                                              ),
                                              textStyle: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.black),
                                            ),
                                            onTap: () {
                                              onSelected(option.toString());
                                            },
                                          );
                                        },
                                        separatorBuilder: (context, index) =>
                                            const Divider(),
                                        itemCount: options.length),
                                  );
                                },
                                fieldViewBuilder: (
                                  context,
                                  controller,
                                  focusNode,
                                  onEditingComplete,
                                ) {
                                  _nameController = controller;

                                  return TextFormField(
                                    controller: controller,
                                    focusNode: focusNode,
                                    onEditingComplete: onEditingComplete,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        height: 1.2,
                                        color: Colors.black),
                                    cursorColor: Colors.black,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    decoration: InputDecoration(
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          Icons.clear,
                                          color: Colors.red[700],
                                        ),
                                        onPressed: () {
                                          controller.clear();
                                        },
                                      ),
                                      hintStyle:
                                          TextStyle(color: Colors.grey[600]),
                                      hintText: "Seçtiğiniz fon",
                                      filled: true,
                                      fillColor: Colors.blueGrey[50],
                                      border: OutlineInputBorder(
                                        borderSide: BorderSide.none,
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                    ),
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Bu alan boş bırakılamaz';
                                      } else if (!autoCompleteData
                                          .contains(value)) {
                                        return "Seçtiğiniz fon listede bulunmamaktadır";
                                      } else {
                                        return null;
                                      }
                                    },
                                  );
                                },
                              ),
                            ),

                            // fund buy date
                            Container(
                              padding: const EdgeInsets.only(
                                  left: 20, top: 20, bottom: 5),
                              width: double.infinity,
                              child: const Text(
                                'Alış Tarihi',
                                textAlign: TextAlign.left,
                              ),
                            ),

                            // fund buy date field
                            SizedBox(
                              width: 340,
                              child: TextFormField(
                                controller: _dateController,
                                readOnly: true,
                                onTap: _datePicker,
                                style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.2,
                                    color: Colors.black),
                                cursorColor: Colors.black,
                                maxLines: 1,
                                textCapitalization: TextCapitalization.none,
                                keyboardType: TextInputType.datetime,
                                decoration: InputDecoration(
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      Icons.clear,
                                      color: Colors.red[700],
                                    ),
                                    onPressed: () {
                                      _dateController.clear();
                                    },
                                  ),
                                  hintStyle: TextStyle(color: Colors.grey[600]),
                                  hintText: "gün / ay / yıl",
                                  filled: true,
                                  fillColor: Colors.blueGrey[50],
                                  border: OutlineInputBorder(
                                    borderSide: BorderSide.none,
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Bu alan boş bırakılamaz';
                                  } else {
                                    return null;
                                  }
                                },
                              ),
                            ),

                            // fund buy amount
                            Container(
                              padding: const EdgeInsets.only(
                                  left: 20, top: 20, bottom: 5),
                              width: double.infinity,
                              child: const Text(
                                'Alınan Miktar',
                                textAlign: TextAlign.left,
                              ),
                            ),

                            // fund buy amount field
                            SizedBox(
                              width: 340,
                              child: TextFormField(
                                controller: _amountController,
                                style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.2,
                                    color: Colors.black),
                                cursorColor: Colors.black,
                                maxLines: 1,
                                textCapitalization: TextCapitalization.none,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: InputDecoration(
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      Icons.clear,
                                      color: Colors.red[700],
                                    ),
                                    onPressed: () {
                                      _amountController.clear();
                                    },
                                  ),
                                  hintStyle: TextStyle(color: Colors.grey[600]),
                                  hintText: "₺......",
                                  filled: true,
                                  fillColor: Colors.blueGrey[50],
                                  border: OutlineInputBorder(
                                    borderSide: BorderSide.none,
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Bu alan boş bırakılamaz';
                                  } else if (value.contains(',')) {
                                    return 'Lütfen virgül yerine nokta kullanınız';
                                  } else {
                                    return null;
                                  }
                                },
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: <Widget>[
                                // vazgeç butonu
                                TextButton(
                                  style: ElevatedButton.styleFrom(
                                    fixedSize: const Size(120, 20),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    primary: Colors
                                        .white, // background (button) color
                                    onPrimary: Colors
                                        .grey[600], // foreground (text) color
                                  ),
                                  onPressed: () {
                                    _nameController.clear();
                                    _dateController.clear();
                                    _amountController.clear();
                                    Navigator.pop(context, 'Vazgeç');
                                  },
                                  child: const Text('Vazgeç'),
                                ),

                                // ekle butonu
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    fixedSize: const Size(120, 20),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    primary: Colors
                                        .blue, // background (button) color
                                    onPrimary:
                                        Colors.white, // foreground (text) color
                                  ),
                                  onPressed: () async {
                                    if (_formKey.currentState.validate()) {
                                      await _showSelectedFundDialog();
                                    }
                                  },
                                  child: const Text('Ekle'),
                                )
                              ],
                            )
                          ],
                        ),
                      ),
              ),
            );
          },
        );
      },
    );
  }

// alert dialog showing details of selected fund

  Future<void> _showSelectedFundDialog() async {
//variables for get selected fund details

    try {
      await Provider.of<FetchFundDetails>(context, listen: false)
          .matchSelectedFund();

      String selectedCode =
          await Provider.of<FetchFundDetails>(context, listen: false)
                  .getFundDatas[
              Provider.of<FetchFundDetails>(context, listen: false)
                  .getFundDatas
                  .indexWhere((e) => e["Adi"] == _nameController.text)]['Kodu'];

      await Provider.of<FetchFundDetails>(context, listen: false)
          .getSelectedFundAmount(
              selectedCode: selectedCode, selectedDate: selectedDate);

      double getAmount =
          Provider.of<FetchFundDetails>(context, listen: false).getAmount;
//dialog window
      return showDialog<void>(
        context: context,
        barrierDismissible: false, // user must tap button!
        builder: (BuildContext context) {
          return AlertDialog(
            contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            actionsPadding: const EdgeInsets.all(0),
            elevation: 20,
            titleTextStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: Colors.black,
            ),
            contentTextStyle: const TextStyle(
              fontSize: 12,
              height: 1.2,
              color: Colors.black,
            ),
            actionsAlignment: MainAxisAlignment.spaceEvenly,
            title: const Text('Fon Detayı'),
            content: SingleChildScrollView(
              child: ListBody(
                children: <Widget>[
                  Text('Fon Kodu: $selectedCode'),
                  const Divider(height: 5),
                  Text('Fon İsmi: ${_nameController.text}'),
                  const Divider(height: 5),
                  Text('Alış Tarihi: ${_dateController.text}'),
                  const Divider(height: 5),
                  Text('Alış Miktarı: ₺${_amountController.text}'),
                  const Divider(height: 5),
                  Text('Birim Fiyatı: ₺$getAmount'),
                  const Divider(height: 5),
                ],
              ),
            ),
            actions: <Widget>[
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  fixedSize: const Size(120, 20),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  primary: Colors.grey[200], // background (button) color
                  onPrimary: Colors.grey[800], // foreground (text) color
                ),
                child: const Text('Geri al'),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),

              //onPressed add fund details
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  fixedSize: const Size(120, 20),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  primary: Colors.blue, // background (button) color
                  onPrimary: Colors.white, // foreground (text) color
                ),
                child: const Text('Kaydet'),
                onPressed: () {
                  //add selected fund code and date to values list for futurebuilder

                  Value value = Value(
                    key: UniqueKey().toString(),
                    name: selectedCode,
                    date: selectedDate,
                    purchaseAmount: double.parse(_amountController.text),
                  );

                  valueBox.add(value);

                  // function for futurebuilder
                  Provider.of<FetchValues>(context, listen: false)
                      .getFundValues();

                  Navigator.pop(context, 'Kaydet');
                  _nameController.clear();
                  _dateController.clear();
                  _amountController.clear();
                  Navigator.pop(context);
                  Navigator.pushReplacement(
                    context,
                    PageRouteBuilder(
                      pageBuilder: (context, animation1, animation2) =>
                          const PortfolioView(),
                      transitionDuration: Duration.zero,
                    ),
                  );

                  Future.delayed(const Duration(seconds: 4));

                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: Colors.green,
                    content: Row(
                      children: const [
                        Icon(
                          Icons.check,
                          color: Colors.white,
                        ),
                        SizedBox(
                          width: 5,
                        ),
                        Text(
                          'Seçilen fon portföyünüze eklendi.',
                          style: TextStyle(color: Colors.white),
                        )
                      ],
                    ),
                    duration: const Duration(milliseconds: 2500),
                  ));
                },
              ),
            ],
          );
        },
      );
    } on FormatException {
      _errorDialog();
    }
  }

  void _errorDialog() {
    // flutter defined function
    showDialog(
      context: context,
      builder: (BuildContext context) {
        // return object of type Dialog
        return AlertDialog(
          title: const Center(
            child: Icon(
              Icons.error,
              size: 40,
              color: Colors.red,
            ),
          ),
          content: const Text(
            "Fonun seçilen tarihte verisi bulunmamaktadır.",
            style: TextStyle(
              fontSize: 14,
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text("Geri"),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }
}
