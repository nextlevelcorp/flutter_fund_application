import 'package:flutter/material.dart';
import 'package:flutter_fund_application/views/about_view.dart';
import 'package:flutter_fund_application/views/dashboard_view.dart';
import 'package:flutter_fund_application/views/form_view.dart';
import 'package:flutter_fund_application/views/past_savings_view.dart';
import 'package:flutter_fund_application/views/portfolio_view.dart';
import 'package:sizer/sizer.dart';

Icon icon1 = const Icon(Icons.space_dashboard);
Icon icon2 = const Icon(Icons.library_books_outlined);
Icon icon4 = const Icon(Icons.archive_outlined);
Icon icon5 = const Icon(Icons.menu_outlined);

changeIcon(int index) {
  if (index == 1) {
    icon1 = const Icon(Icons.space_dashboard);
    icon2 = const Icon(Icons.library_books_outlined);
    icon4 = const Icon(Icons.archive_outlined);
    icon5 = const Icon(Icons.menu_outlined);
  } else if (index == 2) {
    icon1 = const Icon(Icons.space_dashboard_outlined);
    icon2 = const Icon(Icons.library_books);
    icon4 = const Icon(Icons.archive_outlined);
    icon5 = const Icon(Icons.menu_outlined);
  } else if (index == 4) {
    icon1 = const Icon(Icons.space_dashboard_outlined);
    icon2 = const Icon(Icons.library_books_outlined);
    icon4 = const Icon(Icons.archive);
    icon5 = const Icon(Icons.menu_outlined);
  } else if (index == 5) {
    icon1 = const Icon(Icons.space_dashboard_outlined);
    icon2 = const Icon(Icons.library_books_outlined);
    icon4 = const Icon(Icons.archive_outlined);
    icon5 = const Icon(Icons.menu);
  }
}

class MyBottomNavBar extends StatefulWidget {
  const MyBottomNavBar({Key key}) : super(key: key);

  @override
  State<MyBottomNavBar> createState() => _MyBottomNavBarState();
}

class _MyBottomNavBarState extends State<MyBottomNavBar> {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 8.h,
      padding: const EdgeInsets.only(top: 5, bottom: 5),
      color: const Color.fromRGBO(241, 250, 238, 1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          IconButton(
            icon: icon1,
            onPressed: () {
              //Navigator.pushReplacementNamed(context, '/dashboard');
              Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation1, animation2) =>
                      const DashBoardView(),
                  transitionDuration: Duration.zero,
                ),
              );

              setState(() {
                changeIcon(1);
              });
            },
          ),
          IconButton(
            icon: icon2,
            onPressed: () {
              Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation1, animation2) =>
                      const PortfolioView(),
                  transitionDuration: Duration.zero,
                ),
              );

              setState(() {
                changeIcon(2);
              });
            },
          ),
          const FormView(),
          IconButton(
            icon: icon4,
            onPressed: () {
              Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation1, animation2) =>
                      const PastSavingsView(),
                  transitionDuration: Duration.zero,
                ),
              );

              setState(() {
                changeIcon(4);
              });
            },
          ),
          IconButton(
            icon: icon5,
            onPressed: () {
              Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation1, animation2) =>
                      const AboutView(),
                  transitionDuration: Duration.zero,
                ),
              );

              setState(() {
                changeIcon(5);
              });
            },
          ),
        ],
      ),
    );
  }
}
