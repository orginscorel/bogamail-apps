import 'dart:io';
import 'package:boga_ortak/boga_ortak.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'ekranlar/kabuk.dart';
import 'oturum.dart';
import 'veri/arkaplan.dart';
import 'veri/tercihler.dart';
import 'veri/vitrin.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  kimlikAyarla(Kimlik.posta);
  await initializeDateFormatting('tr_TR');
  Intl.defaultLocale = 'tr_TR';
  await Tercihler.yukle();
  // Arka plan: Windows tepsisi / "--arkaplan" ile gizli başlama, Android hizmet iletişimi.
  await Arkaplan.uygulamaAcildi(args);
  await Uyg.api.baslat();
  Uyg.api.oturumDustu = Uyg.oturumDustu;
  if (vitrinAcik) {
    temaKipi.value = ThemeMode.light;
    if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
      try {
        await windowManager.ensureInitialized();
        await windowManager.setSize(const Size(1440, 900));
        await windowManager.center();
      } catch (_) {}
    }
  }
  runApp(const PostaUygulamasi());
}

class PostaUygulamasi extends StatelessWidget {
  const PostaUygulamasi({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: temaKipi,
      builder: (_, kip, _) => MaterialApp(
        title: 'BogaMail',
        debugShowCheckedModeBanner: false,
        navigatorKey: kokGezgin,
        scaffoldMessengerKey: kokMesaj,
        theme: temaKur(Brightness.light),
        darkTheme: temaKur(Brightness.dark),
        themeMode: kip,
        builder: (c, child) => vitrinSarmal(c, DemoSeridi(acik: demoKipi, child: child ?? const SizedBox.shrink())),
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        home: AcilisEkrani(alt: 'POSTA', isaret: AcilisIsaret.posta, api: Uyg.api, hazirla: () async => await Uyg.yukle() ? const Kabuk() : Uyg.girisEkrani()),
      ),
    );
  }
}
