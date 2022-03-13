import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../widgets/my_bottom_nav_bar.dart';
import '../widgets/admob.dart';

class AboutView extends StatelessWidget {
  const AboutView({Key key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        return false;
      },
      child: Scaffold(
        persistentFooterButtons: const [AdMobBannerWidget()],
        bottomNavigationBar: const MyBottomNavBar(),
        body: SingleChildScrollView(
          child: SafeArea(
            top: true,
            bottom: true,
            left: true,
            right: true,
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Uygulama Hakkında :',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 1.h),
                  const Text(
                    '''‘Fon Sepetim’ uygulaması, portföyünüze aktardığınız tüm fonlarınızı tek bir sistem üzerinden canlı olarak takip etme imkanı sağlayan elektronik bir platformdur.
                    \nFon portföyüm sekmesinde, portföyünüze fon ekleyebilir ve eklenen her bir fonun gidişatını birbirinden bağımsız olarak, alış tarihine göre gerçek ve yüzde getiri verilerini ve aynı zamanda yüzde getiri gidişatı verilerini grafiksel bazda takip edebilirsiniz.
                    \nPano sekmesinde ise fon portöyünüzün konsolide edilmiş verilerini görebilirsiniz. Toplam yatırım, toplam getiri ve portföyünüzün yüzde getiri gidişatı verilerini takip edebilirsiniz.
                    \nGeçmiş birikimlerim sekmesi ise canlı olarak takip edilmeyen fonların arşivlenmesi için oluşturulmuş olup, sattığınız fonların satılan tarih itibari ile verilerini kayıt edebilir ve geçmiş birikimlerinizi bu alanda arşivleyebilirsiniz.''',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.normal,
                      letterSpacing: 1.0,
                    ),
                    textAlign: TextAlign.justify,
                  ),
                  SizedBox(height: 5.h),
                  const Text(
                    'Yasal Uyarı ve Sorumluluk Reddi :',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 1.h),
                  const Text(
                    '''Uygulamaya eriştiğiniz ve uygulamayı kullanmaya başladığınız anda , aşağıdaki uyarı metnini kabul etmiş sayılırsınız. 
    \n- ‘Fon Sepetim’ uygulaması, SPK tarafından sunulan verileri kullanarak yatırımcıların fon takibi yapabilmelerini hedefleyen ve bunun için üyelik ve benzeri koşul istemeyen ücretsiz bir uygulamadır. Uygulama içerisindeki veriler uygulama sahibinin telefonunda tutulmakta olup, uygulama kullanıcının kişisel verilerini kayıt altına almaz, bunları işlemez veya satmaz. 
    \n - ‘Fon Sepetim’ uygulaması, uygulama içinde yer alan her türlü bilgi, veri ve haberlerin doğruluğu ve yeterliliğini hiçbir şekilde garanti etmez. Hata, eksik bilgi ve güncellenme gibi konularda ortaya çıkabilecek zararlardan sorumlu değildir. ‘Fon Sepetim’ uygulaması, her an hiçbir şekil ve surette ön ihbara ve/veya ihtara gerek kalmaksızın söz konusu bilgileri değiştirebilir ve/veya yayından kaldırabilir. Genel anlamda bilgi vermek amacıyla hazırlanmış olan işbu uygulama kapsamı bilgiler hiçbir şekil ve surette Fon Sepetim’ uygulamasının herhangi bir taahhüdünü tazammun etmediğinden, bu bilgilere istinaden her türlü özel ve/veya tüzel kişiler tarafından alınacak kararlar, varılacak sonuçlar ve oluşabilecek her türlü riskler bu kişilere ait olacaktır. Hiçbir şekil ve surette ve her ne nam altında olursa olsun, her türlü gerçek ve/veya tüzel kişinin gerek doğrudan gerek dolayısı ile ve bu sebeple uğrayabileceği her türlü doğrudan ve/veya dolayısıyla oluşacak zarar, maddi ve/veya manevi kâr mahrumiyeti, velhasıl her ne nam altında olursa olsun uğrayabileceği zararlardan hiçbir şekil ve surette ‘Fon Sepetim’ uygulaması sorumlu tutulamayacak ve hiçbir şekil ve surette her ne nam altında olursa olsun ‘Fon Sepetim’ uygulamasından talepte bulunulmayacaktır. 
    \n - ‘Fon Sepetim’ uygulamasında yer alabilecek herhangi bilgi, istatistiki şekil ve değeri içerik olarak yer vermekle, herhangi bir yatırım aracını tavsiye eder anlamına gelmediği gibi böyle bir tercih ve temsil amacı ve yetkisi de taşımamaktadır. 
    \n - ‘Fon Sepetim’ uygulaması verilerin doğruluğunu ve sürekliliğini garanti etmez. ‘Fon Sepetim’ uygulaması ile banka verileri arasında herhangi bir uyuşmazlık olduğunda banka verileriniz geçerlidir.''',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.normal,
                      letterSpacing: 1.0,
                    ),
                    textAlign: TextAlign.justify,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
