import 'package:flutter/material.dart';

class NavigationModel extends ChangeNotifier {
  int selectedIndex = 1;

  onItemTapped(int index) {
    selectedIndex = index;
    notifyListeners();
  }
}
