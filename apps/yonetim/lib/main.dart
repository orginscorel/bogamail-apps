import 'dart:io';

import 'package:boga_ortak/boga_ortak.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:window_manager/window_manager.dart';

import 'ekranlar/kabuk.dart';
import 'oturum.dart';
import 'veri/arkaplan.dart';
import 'veri/tercihler.dart';
import 'veri/vitrin.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  kimlikAyarla(Kimlik.yonetim);
  await initializeDateFormatting('tr_TR');
  Intl.defaultLocale = 'tr_TR';
  await temaYukle();
  if (vitrinAcik) {
    // Mağaza görseli: açık tema, Mac penceresi 1440×900 nokta (Retina'da 2880×1800), ekranın ortasında.
    temaKipi.value = ThemeMode.light;
    if (!Platform.isAndroid && !Platform.isIOS) {
      try {
        await windowManager.ensureInitialized();
        await windowManager.setSize(const Size(1440, 900));
        await windowManager.center();
      } catch (_) {}
    }
  }
  await Uyg.api.baslat();
  Uyg.api.oturumDustu = Uyg.oturumDustu;
  if (!vitrinAcik) await Arkaplan.uygulamaAcildi(args); // vitrin: tepsi / pencere kapatma kancaları kurulmaz
  runApp(const YonetimUygulamasi());
}

class YonetimUygulamasi extends StatelessWidget {
  const YonetimUygulamasi({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: temaKipi,
      builder: (_, kip, _) => MaterialApp(
        title: 'BogaMail Yönetim',
        debugShowCheckedModeBanner: false,
        navigatorKey: kokGezgin,
        scaffoldMessengerKey: kokMesaj,
        theme: temaKur(Brightness.light),
        darkTheme: temaKur(Brightness.dark),
        themeMode: kip,
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        // Vitrin: kök RepaintBoundary, masaüstünde ekranın PNG'sini uygulamanın kendisi yazar (vitrinYakala).
        builder: (c, child) => vitrinSarmal(c, DemoSeridi(acik: demoKipi, child: child ?? const SizedBox.shrink())),
        home: AcilisEkrani(alt: 'YÖNETİM', isaret: AcilisIsaret.yonetim, api: Uyg.api, hazirla: () async => await Uyg.yukle() ? const Kabuk() : Uyg.girisEkrani()),
      ),
    );
  }
}
