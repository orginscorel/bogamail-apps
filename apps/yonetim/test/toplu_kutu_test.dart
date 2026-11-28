import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:yonetim/ekranlar/posta_kutulari.dart';
import 'package:yonetim/ekranlar/toplu_kutu.dart';
import 'package:yonetim/ortak/secimler.dart';
import 'package:yonetim/oturum.dart';

import 'sahte_api.dart';

const _sifre1 = 'Pw-Gizli-12345';
const _sifre2 = 'Baska-Sifre-98';

Map<String, dynamic> _alan() => {'id': 'd1', 'name': 'x.com.tr', 'unicode_name': '', 'mode': 'hosting', 'organization_id': 'o1', 'organization_name': 'X A.Ş.'};

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  group('topluListeCoz', () {
    test('sahibin biçimi: sıra no + boşluklar, alan adı denetimi, küçük harf', () {
      final s = topluListeCoz('1    Ali@X.com.tr    $_sifre1\n\n2\tayse@x.com.tr\t$_sifre2\tAyşe Yılmaz\n', alanlar: ['x.com.tr']);
      expect(s, hasLength(2));
      expect((s[0].satir, s[0].yerel, s[0].sifre, s[0].ad, s[0].hata), (1, 'ali', _sifre1, '', null));
      expect((s[1].satir, s[1].yerel, s[1].ad, s[1].hata), (3, 'ayse', 'Ayşe Yılmaz', null));
      expect(s[0].toString(), isNot(contains(_sifre1)), reason: 'şifre metne dökülmez');
    });

    test('noktalı virgül, yalnız kullanıcı adı, başka alan ve eksik şifre', () {
      final s = topluListeCoz('veli;$_sifre1;Veli Kaya\nzeki@baska.com Sifre-1234567\nmehmet@x.com.tr', alanlar: ['x.com.tr']);
      expect((s[0].yerel, s[0].ad, s[0].hata), ('veli', 'Veli Kaya', null));
      expect(s[1].hata, 'Alan adı x.com.tr değil');
      expect(s[2].hata, 'Şifre yok');
      // Tek sütunlu "1 ali" satırında baştaki sayı kullanıcı adı sayılır (iki parçadan fazlası yoksa atılmaz).
      expect(topluListeCoz('12 $_sifre1').single.yerel, '12');
    });
  });

  for (final dar in [false, true]) {
    testWidgets('Toplu oluştur: denetle → oluştur → liste yenilenir (${dar ? 'telefon' : 'masaüstü'})', (t) async {
      ekranBoyutu(t, dar ? const Size(400, 860) : const Size(1400, 900));
      kullaniciAyarla();
      var kutuIstegi = 0;
      Object? sonGovde;
      final api = SahteApi({
        'GET /api/v1/mailboxes': (Object? _, Map<String, dynamic>? _) {
          kutuIstegi++;
          return {'items': <Object>[], 'total': 0};
        },
        'GET /api/v1/domains': {
          'items': [_alan()],
        },
        'POST /api/v1/mailboxes/bulk': (Object? g, Map<String, dynamic>? _) {
          sonGovde = g;
          final m = g as Map;
          final kalemler = (m['items'] as List).cast<Map>();
          final satirlar = [
            for (var i = 0; i < kalemler.length; i++)
              {
                'line': i + 1,
                'local_part': kalemler[i]['local_part'],
                'address': '${kalemler[i]['local_part']}@x.com.tr',
                'ok': true,
                if (m['dry_run'] != true) 'id': 'm$i',
              },
          ];
          if (m['dry_run'] == true) {
            return {
              'dry_run': true,
              'ready': kalemler.length,
              'failed': 0,
              'quota_bytes': 2 << 30,
              'storage_left_bytes': 40 << 30,
              'remaining': 8,
              'warning': 'Paketin posta kutusu sınırı yaklaşıyor.',
              'items': satirlar,
            };
          }
          return {'dry_run': false, 'created': kalemler.length, 'failed': 0, 'items': satirlar};
        },
      });
      Uyg.api = api;
      await t.pumpWidget(testUygulamasi(const PostaKutulariEkrani()));
      await t.pump(const Duration(milliseconds: 300));
      expect(kutuIstegi, 1);

      await t.tap(find.byKey(const ValueKey('toplu-olustur')));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Toplu posta kutusu oluştur'), findsOneWidget);

      // Alan adı seçilmeden denetlenemez.
      Finder dugme(String k) => find.byKey(ValueKey(k));
      bool etkin(String k) => t.widget<ButtonStyleButton>(dugme(k)).onPressed != null;
      await t.enterText(dugme('toplu-liste'), '1    ali@x.com.tr    $_sifre1\n2    zeki@baska.com    $_sifre2');
      await t.pump();
      expect(etkin('toplu-denetle'), isFalse);

      await t.tap(find.descendant(of: find.byType(TopluKutuPenceresi), matching: find.byType(SecimAlani)));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('x.com.tr').last);
      await t.pump(const Duration(milliseconds: 500));

      // Yerel hata: başka alan adı → satır gösterilir, denetim kapalı.
      expect(find.textContaining('Satır 2 (zeki): Alan adı x.com.tr değil'), findsOneWidget);
      expect(etkin('toplu-denetle'), isFalse);

      await t.enterText(dugme('toplu-liste'), '1    ali@x.com.tr    $_sifre1\n2    Ayse@x.com.tr    $_sifre2    Ayşe Yılmaz');
      await t.pump();
      expect(etkin('toplu-denetle'), isTrue);
      expect(etkin('toplu-olustur-dugmesi'), isFalse, reason: 'denetlenmeden oluşturulmaz');

      // Kota: 2 GB.
      await t.tap(dugme('toplu-kota'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('2 GB').last);
      await t.pump(const Duration(milliseconds: 400));

      await t.ensureVisible(dugme('toplu-denetle'));
      await t.tap(dugme('toplu-denetle'));
      await t.pump(const Duration(milliseconds: 300));
      expect(sonGovde, {
        'domain_id': 'd1',
        'dry_run': true,
        'quota_bytes': 2 << 30,
        'items': [
          {'local_part': 'ali', 'password': _sifre1, 'display_name': ''},
          {'local_part': 'ayse', 'password': _sifre2, 'display_name': 'Ayşe Yılmaz'},
        ],
      });
      expect(find.text('2 kutu oluşturulmaya hazır, 0 satırda sorun var'), findsOneWidget);
      expect(find.textContaining('Kutu başı 2'), findsOneWidget);
      expect(find.textContaining('paketin kalan depolaması 40'), findsOneWidget);
      expect(find.text('Paketin posta kutusu sınırı yaklaşıyor.'), findsOneWidget);
      expect(find.text('Hazır'), findsNWidgets(2));
      expect(find.text('2 kutuyu oluştur'), findsOneWidget);
      expect(etkin('toplu-olustur-dugmesi'), isTrue);

      await t.ensureVisible(dugme('toplu-olustur-dugmesi'));
      await t.tap(dugme('toplu-olustur-dugmesi'));
      await t.pump(const Duration(milliseconds: 300));
      expect((sonGovde as Map)['dry_run'], false);
      expect(find.text('2 kutu oluşturuldu, 0 satır oluşturulmadı'), findsOneWidget);
      expect(find.text('Oluşturuldu'), findsNWidgets(2));
      // Tamamı oluştu → şifreli liste temizlendi.
      expect(t.widget<TextField>(dugme('toplu-liste')).controller!.text, isEmpty);
      expect(find.textContaining(_sifre1), findsNothing);

      await t.tap(dugme('toplu-kapat'));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Toplu posta kutusu oluştur'), findsNothing);
      expect(kutuIstegi, 2, reason: 'oluşturulunca liste yenilenir');

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('Toplu oluştur yalnız mailboxes.manage ile görünür', (t) async {
    ekranBoyutu(t, const Size(1400, 900));
    kullaniciAyarla(rol: 'org_admin', izinler: ['mailboxes.view']);
    Uyg.api = SahteApi({
      'GET /api/v1/mailboxes': {'items': <Object>[], 'total': 0},
    });
    await t.pumpWidget(testUygulamasi(const PostaKutulariEkrani()));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('toplu-olustur')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
