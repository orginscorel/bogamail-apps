// İlet / yeni ileti: Kime alanına ad yazınca çıkan kişi önerisine dokunmak alıcıyı ekler (telefon boyutu, ağ yok).

import 'package:boga_ortak/boga_ortak.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:posta/ekranlar/yazma.dart';
import 'package:posta/ortak/adres_alani.dart';
import 'package:posta/veri/durum.dart';
import 'package:posta/veri/modeller.dart';
import 'package:posta/veri/yazma_hazirla.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sahte_sunucu.dart';

void main() {
  final s = YolSunucusu();
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
    SharedPreferences.setMockInitialValues({});
    s.kur();
  });
  setUp(() {
    s.istekler.clear();
    s.yollar
      ..clear()
      ..['GET /api/v1/mail/contacts/suggest'] = (
        200,
        {
          'items': [
            {'name': 'Kadir Yılmaz', 'email': 'kadir@ornek.com', 'source': 'contact'},
          ],
        },
      )
      ..['GET /api/v1/mail/folders'] = (200, {'items': []})
      ..['GET /api/v1/mail/labels'] = (200, {'items': []});
  });
  tearDown(PostaDurum.ben.sifirla);

  for (final (bicimli, platform, kind) in [
    (true, TargetPlatform.iOS, PointerDeviceKind.touch),
    (false, TargetPlatform.android, PointerDeviceKind.touch),
    (true, TargetPlatform.macOS, PointerDeviceKind.mouse),
    (true, TargetPlatform.iOS, PointerDeviceKind.mouse), // iPad + trackpad/fare
  ]) {
    testWidgets('ilet (biçimli: $bicimli, ${platform.name}, ${kind.name}): "kadir" yazıp öneriye dokununca alıcı eklenir', (t) async {
      debugDefaultTargetPlatformOverride = platform;
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      PostaDurum.ben.ayarlar = PostaAyarlari.json({
        'settings': {'display_name': 'Ayşe', 'compose_html': bicimli},
      });
      await t.pumpWidget(
        MaterialApp(
          theme: temaKur(Brightness.light),
          scaffoldMessengerKey: kokMesaj,
          home: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => YazmaEkrani(
                baslangic: YazmaBaslangic(
                  tur: YazmaTuru.ilet,
                  konu: 'İlt: Teklif',
                  alintiHtml: '<div>---------- İletilen ileti ----------</div><div>Merhaba</div>',
                  alintiMetin: 'Merhaba',
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump();
      final alan = find.descendant(of: find.byType(AdresAlani), matching: find.byType(TextField)).first;
      await t.tap(alan);
      await t.enterText(alan, 'kadir');
      await t.pump(const Duration(milliseconds: 300));
      await t.pump();
      expect(find.text('Kadir Yılmaz'), findsOneWidget);
      await t.tap(find.text('Kadir Yılmaz'), kind: kind);
      await t.pump();
      expect(find.byType(InputChip), findsOneWidget);
      expect(find.text('Geçersiz e-posta adresi'), findsNothing);
      await t.pump(const Duration(seconds: 5));
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
