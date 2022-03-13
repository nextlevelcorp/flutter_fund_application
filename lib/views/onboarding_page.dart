import 'package:flutter/material.dart';
import 'package:flutter_fund_application/views/dashboard_view.dart';
import 'package:introduction_screen/introduction_screen.dart';
import 'package:sizer/sizer.dart';

import '../widgets/button_widget.dart';

class OnBoardingPage extends StatelessWidget {
  const OnBoardingPage({Key key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: IntroductionScreen(
        pages: [
          PageViewModel(
            title: 'Yalın Fon Takibi',
            body:
                'Fonlarının her birinin getiri ve gidişatını kolaylıkla takip et.',
            image: Image.asset('assets/image_1.png', width: 90.w),
            decoration: getPageDecoration(),
          ),
          PageViewModel(
            title: 'Pano Görünümü',
            body:
                'Fon sepetinin toplam getiri ve gidişatını grafik üzerinden görüntüle.',
            image: Image.asset(
              'assets/image_2.png',
              width: 70.w,
            ),
            decoration: getPageDecoration(),
          ),
          PageViewModel(
            title: 'Geçmiş Birikimlerini Arşivle ',
            body:
                'Fon sepetinden çıkarmış olduğun fonlarını satılan tarihteki getirisi ile birlikte arşivle. ',
            image: Image.asset('assets/image_4.png', width: 90.w),
            decoration: getPageDecoration(),
            footer: ButtonWidget(
              text: 'Başla',
              onClicked: () => goToHome(context),
            ),
          ),
        ],
        done: const Text(
          'Sonraki',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        onDone: () => goToHome(context),
        showSkipButton: true,
        skip: const Text('Atla'),
        onSkip: () => goToHome(context),
        next: const Icon(Icons.arrow_forward),
        dotsDecorator: getDotDecoration(),
        //onChange: (index) => print('Page $index selected'),
        globalBackgroundColor: Theme.of(context).secondaryHeaderColor,
        skipFlex: 0,
        nextFlex: 0,
        // isProgressTap: false,
        // isProgress: false,
        // showNextButton: false,
        // freeze: true,
        // animationDuration: 1000,
      ),
    );
  }

  void goToHome(context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const DashBoardView()),
    );
  }

  buildImage(String path) {
    Center(
      child: Image.asset(
        path,
        width: 350,
      ),
    );
  }
}

DotsDecorator getDotDecoration() {
  return DotsDecorator(
    color: const Color(0xFFBDBDBD),
    //activeColor: Colors.orange,
    size: const Size(10, 10),
    activeSize: const Size(22, 10),
    activeShape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
    ),
  );
}

PageDecoration getPageDecoration() {
  return PageDecoration(
    titleTextStyle: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
    bodyTextStyle: const TextStyle(fontSize: 16),
    descriptionPadding: const EdgeInsets.all(10).copyWith(bottom: 0),
    imagePadding: const EdgeInsets.all(10),
    pageColor: Colors.white,
  );
}
