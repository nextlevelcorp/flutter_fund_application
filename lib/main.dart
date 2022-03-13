import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';

import './views/dashboard_view.dart';
import './views/portfolio_view.dart';
import './views/past_savings_view.dart';
import './views/about_view.dart';
import './views/onboarding_page.dart';
import './services/fetch_fund_details.dart';
import './models/old_item.dart';
import './models/value.dart';
import 'services/fetch_fund_values.dart';

//const int maxFailedLoadAttempts = 3;

const String valueBoxName = 'value';
const String oldItemBoxName = 'oldItem';

Box<Value> valueBox;
Box<OldItem> oldItemBox;

int initScreen;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SharedPreferences prefs = await SharedPreferences.getInstance();
  initScreen = prefs.getInt("initScreen");
  await prefs.setInt("initScreen", 1);
  //print('initScreen $initScreen');

  FlutterNativeSplash.removeAfter(initialization);
  // runApp will run, but not be shown until initialization completes:

  MobileAds.instance.initialize();

  final document = await getApplicationDocumentsDirectory();

  Hive.init(document.path);

  Hive.registerAdapter(ValueAdapter());
  Hive.registerAdapter(OldItemAdapter());

  await Hive.openBox<Value>(valueBoxName);
  await Hive.openBox<OldItem>(oldItemBoxName);

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(
    MultiProvider(
      providers: <ChangeNotifierProvider>[
        ChangeNotifierProvider<FetchFundDetails>(
          create: (context) => FetchFundDetails(),
        ),
        ChangeNotifierProvider<FetchValues>(
          create: (context) => FetchValues(),
        ),
      ],
      child: const MyApp(),
    ),
  );
  configLoading();
}

void configLoading() {
  EasyLoading.instance
    ..displayDuration = const Duration(milliseconds: 2000)
    ..indicatorType = EasyLoadingIndicatorType.fadingCircle
    ..maskType = EasyLoadingMaskType.custom
    ..loadingStyle = EasyLoadingStyle.dark
    ..indicatorSize = 45.0
    ..radius = 10.0
    ..progressColor = Colors.yellow
    ..backgroundColor = Colors.green
    ..indicatorColor = Colors.yellow
    ..textColor = Colors.yellow
    ..maskColor = Colors.black.withOpacity(0.5)
    ..userInteractions = false
    ..dismissOnTap = false;
  //..customAnimation = CustomAnimation();
}

Future initialization(BuildContext context) async {
  // load resources
  //await Future.delayed(const Duration(seconds: 3));
}

class MyApp extends StatefulWidget {
  const MyApp({Key key}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Timer _timer;
  //InterstitialAd _interstitialAd;

  // void _createInterstitialAd() {
  //   InterstitialAd.load(
  //     adUnitId: AdHelper.interstitialAdUnitId,
  //     request: const AdRequest(),
  //     adLoadCallback: InterstitialAdLoadCallback(
  //       onAdLoaded: (InterstitialAd ad) {
  //         _interstitialAd = ad;
  //         _interstitialLoadAttempts = 0;
  //       },
  //       onAdFailedToLoad: (LoadAdError error) {
  //         _interstitialLoadAttempts += 1;
  //         _interstitialAd = null;
  //         if (_interstitialLoadAttempts >= maxFailedLoadAttempts) {
  //           _createInterstitialAd();
  //         }
  //       },
  //     ),
  //   );
  // }

  // void _showInterstitialAd() {
  //   if (_interstitialAd != null) {
  //     _interstitialAd.fullScreenContentCallback = FullScreenContentCallback(
  //       onAdDismissedFullScreenContent: (InterstitialAd ad) {
  //         ad.dispose();
  //         _createInterstitialAd();
  //       },
  //       onAdFailedToShowFullScreenContent: (InterstitialAd ad, AdError error) {
  //         ad.dispose();
  //         _createInterstitialAd();
  //       },
  //     );
  //     _interstitialAd.show();
  //   }
  // }

  @override
  void initState() {
    super.initState();

    //_createInterstitialAd();

    valueBox = Hive.box<Value>(valueBoxName);
    oldItemBox = Hive.box<OldItem>(oldItemBoxName);

    EasyLoading.addStatusCallback((status) {
      //print('EasyLoading Status $status');
      if (status == EasyLoadingStatus.dismiss) {
        _timer?.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Sizer(
      builder: (context, orientation, deviceType) {
        return MaterialApp(
          builder: EasyLoading.init(),
          debugShowCheckedModeBanner: false,
          //localization settings
          localizationsDelegates: const [GlobalMaterialLocalizations.delegate],
          supportedLocales: const [
            Locale('en', 'US'),
            Locale('tr', 'TR'),
          ],
          //theme settings
          theme: ThemeData(
            primaryColor: const Color.fromRGBO(41, 53, 89, 1),
            secondaryHeaderColor: const Color.fromRGBO(234, 241, 255, 1),
            scaffoldBackgroundColor: Colors.white,
            canvasColor: const Color.fromRGBO(255, 199, 0, 1),
            fontFamily: GoogleFonts.poppins().fontFamily,
            textTheme: const TextTheme(
              headline3: TextStyle(fontSize: 48.0, fontWeight: FontWeight.bold),
              headline6:
                  TextStyle(fontSize: 24.0, fontWeight: FontWeight.normal),
              button: TextStyle(fontSize: 14.0, fontWeight: FontWeight.bold),
              subtitle1:
                  TextStyle(fontSize: 32.0, fontWeight: FontWeight.normal),
              bodyText1: TextStyle(fontSize: 16.0, fontWeight: FontWeight.bold),
              bodyText2: TextStyle(fontSize: 12.0, fontWeight: FontWeight.bold),
            ),
            buttonBarTheme: const ButtonBarThemeData(
              alignment: MainAxisAlignment.center,
            ),
          ),
          home: const DashBoardView(),
          initialRoute:
              initScreen == 0 || initScreen == null ? '/first' : '/dashboard',

          routes: {
            '/dashboard': (context) => const DashBoardView(),
            '/portfolio': (context) => const PortfolioView(),
            '/pastSavings': (context) => const PastSavingsView(),
            '/about': (context) => const AboutView(),
            '/first': (context) => const OnBoardingPage(),
          },
        );
      },
    );
  }
}
