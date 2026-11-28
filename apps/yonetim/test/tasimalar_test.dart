import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:yonetim/ekranlar/bolumler.dart';
import 'package:yonetim/ekranlar/kutu_detay.dart';
import 'package:yonetim/ekranlar/tasima_toplu_yeniden.dart';
import 'package:yonetim/ekranlar/tasimalar.dart';
import 'package:yonetim/oturum.dart';
import 'package:yonetim/veri/modeller.dart';

import 'sahte_api.dart';

const _sifre = 'Yeni-Kaynak-Sifre-1';
const _girisHatasi = 'Kaynak sunucuda oturum açılamadı: kullanıcı adı veya şifre hatalı (ya da hesapta IMAP kapalı).';

Map<String, dynamic> _is(String id, String adres, String durum, {int toplam = 100, int biten = 0, String? hata, String? toplu = 'b1', String org = 'o1'}) => {
  'id': id,
  'mailbox_id': 'mb-$id',
  'mailbox_address': adres,
  'organization_id': org,
  'organization_name': 'Örnek Denetim A.Ş.',
  'batch_id': toplu,
  'source_host': 'mail.eski-sunucu.test',
  'source_port': 993,
  'source_security': 'tls',
  'source_username': adres,
  'status': durum,
  'cancel_requested': false,
  'messages_total': toplam,
  'messages_done': biten,
  'messages_skipped': 0,
  'messages_failed': 0,
  'messages_too_large': 0,
  'bytes_done': biten * 20000,
  'last_error': hata,
  'created_by': 'panel:yonetici@ornek.test',
  'created_at': '2026-11-27T09:00:00Z',
  'started_at': null,
  'finished_at': null,
  'updated_at': '2026-11-27T09:05:00Z',
  'folders': [],
};

Map<String, dynamic> _toplu(Map<String, int> durumlar) => {
  'id': 'b1',
  'organization_id': 'o1',
  'organization_name': 'Örnek Denetim A.Ş.',
  'source_host': 'mail.eski-sunucu.test',
  'source_port': 993,
  'source_security': 'tls',
  'rows_total': 4,
  'rows_created': 3,
  'rows_rejected': 1,
  'created_by': 'panel:yonetici@ornek.test',
  'created_at': '2026-11-27T09:00:00Z',
  'status_counts': durumlar,
  'messages_total': 300,
  'messages_done': 150,
};

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));
  setUp(() {
    tasimaCanliAralik = const Duration(seconds: 1);
    tasimaSakinAralik = const Duration(seconds: 10);
  });

  group('modeller', () {
    test('toplu durum ve giriş hatası', () {
      expect(TopluTasima.coz(_toplu({'running': 1, 'completed': 2})).genelDurum.$1, 'Sürüyor');
      expect(TopluTasima.coz(_toplu({'completed': 2, 'failed': 1})).genelDurum.$1, 'Hatalarla tamamlandı');
      expect(TopluTasima.coz(_toplu({'completed': 3})).genelDurum.$1, 'Tamamlandı');
      expect(TopluTasima.coz(_toplu({'running': 1, 'failed': 2})).durumOzeti, '1 sürüyor · 2 başarısız');
      final f = TasimaIsi.coz(_is('j', 'a@x.test', 'failed', hata: _girisHatasi));
      expect(f.girisHatasi, isTrue);
      expect(f.surdurulebilir, isFalse);
      expect(TasimaIsi.coz(_is('j', 'a@x.test', 'failed', hata: 'Klasör açılamadı')).girisHatasi, isFalse);
      expect(TasimaIsi.coz(_is('j', 'a@x.test', 'paused')).surdurulebilir, isTrue);
      expect(TasimaIsi.coz(_is('j', 'a@x.test', 'running', biten: 25)).oran, .25);
    });

    test('yeniden başlatma ve Durdur/Sürdür kuralları', () {
      final zaman = TasimaIsi.coz(_is('j', 'a@x.test', 'failed', hata: 'Kaynak sunucuya bağlanılamadı: zaman aşımı'));
      expect((zaman.yenidenBaslatilabilir, zaman.yenidenEtiketi), (true, 'Yeniden başlat'));
      final giris = TasimaIsi.coz(_is('j', 'a@x.test', 'failed', hata: _girisHatasi));
      expect(giris.yenidenEtiketi, 'Şifreyi düzeltip yeniden başlat');
      expect(TasimaIsi.coz(_is('j', 'a@x.test', 'cancelled')).yenidenBaslatilabilir, isTrue);
      expect(TasimaIsi.coz(_is('j', 'a@x.test', 'completed')).yenidenBaslatilabilir, isFalse);
      final durak = TasimaIsi.coz(_is('j', 'a@x.test', 'paused'));
      expect((durak.durdurulabilir, durak.surdurulebilir), (true, true));
      final suren = TasimaIsi.coz(_is('j', 'a@x.test', 'running'));
      expect((suren.durdurulabilir, suren.surdurulebilir), (true, false));
      expect(TasimaIsi.coz(_is('j', 'a@x.test', 'queued')).durdurulabilir, isTrue);
    });

    test('CSV tırnaklama', () {
      expect(csvAlani('a"b,c;d'), '"a""b,c;d"');
      expect(
        tasimaCsv([('ali@x.test', 'ali', 'p,1;"q"'), ('veli@x.test', 'v', 'düz')]),
        'mailbox_address,source_username,source_password\n"ali@x.test","ali","p,1;""q"""\n"veli@x.test","v","düz"',
      );
    });

    test('Taşımalar bölümü posta kutularını gören rollere görünür', () {
      kullaniciAyarla(rol: 'org_admin', izinler: ['mailboxes.view']);
      expect(Bolum.gorunenler, containsAllInOrder([Bolum.kutular, Bolum.tasimalar]));
    });
  });

  for (final dar in [false, true]) {
    testWidgets('toplu taşıma ayrıntısı: ilerleme, canlı yenileme, şifreyi düzeltip yeniden başlat (${dar ? 'telefon' : 'masaüstü'})', (t) async {
      ekranBoyutu(t, dar ? const Size(400, 860) : const Size(1400, 900));
      kullaniciAyarla();
      var topluIstek = 0;
      var surenVar = true;
      Object? baslatma;
      final api = SahteApi({
        'GET /api/v1/migration-batches': {
          'items': [
            _toplu({'running': 1, 'completed': 1, 'failed': 1}),
          ],
        },
        'GET /api/v1/migrations': {'items': <Object>[], 'total': 0},
        'GET /api/v1/migration-batches/b1': (Object? _, Map<String, dynamic>? _) {
          topluIstek++;
          return {
            'batch': _toplu(surenVar ? {'running': 1, 'completed': 1, 'failed': 1} : {'completed': 2, 'failed': 1}),
            'jobs': [
              _is('j1', 'ali@ornek.test', surenVar ? 'running' : 'completed', biten: surenVar ? 40 : 100),
              _is('j2', 'ayse@ornek.test', 'completed', biten: 100),
              _is('j3', 'veli@ornek.test', 'failed', toplam: 0, hata: _girisHatasi),
            ],
          };
        },
        'POST /api/v1/mailboxes/mb-j3/migrations': (Object? g, Map<String, dynamic>? _) {
          baslatma = g;
          return _is('j4', 'veli@ornek.test', 'queued');
        },
      });
      Uyg.api = api;
      await t.pumpWidget(testUygulamasi(const TasimalarEkrani(ilkSekme: 1)));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Örnek Denetim A.Ş.'), findsWidgets);
      expect(find.text('Sürüyor'), findsWidgets);

      await t.tap(find.text(dar ? 'Örnek Denetim A.Ş.' : 'mail.eski-sunucu.test').first);
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      expect(topluIstek, 1);
      expect(find.text('ali@ornek.test'), findsOneWidget);
      expect(find.textContaining('40 / 100 ileti'), findsOneWidget);
      expect(find.text(_girisHatasi), findsOneWidget);
      expect(find.byKey(const ValueKey('durdur-j1')), findsOneWidget, reason: 'süren iş durdurulabilir');
      expect(find.byKey(const ValueKey('surdur-j1')), findsNothing);
      expect(find.byKey(const ValueKey('yeniden-j3')), findsOneWidget);

      // Süren iş varken 1 sn'de bir yenilenir; bitince durur.
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 50));
      expect(topluIstek, 2);
      surenVar = false;
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 50));
      expect(topluIstek, 3);
      expect(find.byKey(const ValueKey('durdur-j1')), findsNothing);
      await t.pump(const Duration(seconds: 3));
      expect(topluIstek, 3, reason: 'etkin iş kalmayınca yenileme durur');

      // Şifreyi düzeltip yeniden başlat: kaynak bilgileri dolu, şifre gizli.
      await t.ensureVisible(find.byKey(const ValueKey('yeniden-j3')));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(const ValueKey('yeniden-j3')));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Şifreyi düzeltip yeniden başlat'), findsWidgets);
      expect(find.widgetWithText(TextField, 'mail.eski-sunucu.test'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'veli@ornek.test'), findsOneWidget);
      final sifreAlani = find.byKey(const ValueKey('tasima-sifre'));
      expect(t.widget<TextField>(sifreAlani).obscureText, isTrue);
      await t.enterText(sifreAlani, _sifre);
      await t.tap(find.text('Yeniden başlat'));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      expect(baslatma, {'host': 'mail.eski-sunucu.test', 'port': 993, 'security': 'tls', 'username': 'veli@ornek.test', 'password': _sifre});
      expect(topluIstek, 4, reason: 'yeniden başlatınca liste yenilenir');

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  for (final dar in [false, true]) {
    testWidgets('Kutular: son işler, sayaçlar süzer, canlı yenileme ve hız, Durdur/Sürdür (${dar ? 'telefon' : 'masaüstü'})', (t) async {
      ekranBoyutu(t, dar ? const Size(400, 860) : const Size(1400, 900));
      kullaniciAyarla();
      final saatBasi = DateTime(2026, 11, 28, 10, 0, 0);
      var istek = 0;
      var suruyor = true;
      tasimaSaati = () => saatBasi.add(Duration(seconds: 2 * istek));
      addTearDown(() => tasimaSaati = DateTime.now);
      final api = SahteApi({
        'GET /api/v1/migration-batches': {'items': <Object>[]},
        'GET /api/v1/migrations': (Object? _, Map<String, dynamic>? q) {
          istek++;
          final hepsi = [
            {
              ..._is('j1', 'ali@ornek.test', suruyor ? 'running' : 'completed', toplam: 1000, biten: suruyor ? 20 * istek : 1000),
              'bytes_done': suruyor ? (2 << 20) * istek : 50 << 20,
            },
            _is('j2', 'ayse@ornek.test', 'paused', biten: 5, hata: 'Kaynak sunucu yanıt vermiyor'),
            _is('j3', 'veli@ornek.test', 'failed', hata: _girisHatasi),
          ];
          final sayilar = <String, int>{};
          for (final j in hepsi) {
            sayilar.update(j['status'] as String, (n) => n + 1, ifAbsent: () => 1);
          }
          final durum = q?['status'] as String?;
          final l = durum == null ? hepsi : hepsi.where((j) => durum.split(',').contains(j['status'])).toList();
          return {'items': l, 'total': l.length, 'counts': sayilar};
        },
        'POST /api/v1/migrations/j1/cancel': (Object? _, Map<String, dynamic>? _) => _is('j1', 'ali@ornek.test', 'running'),
        'POST /api/v1/migrations/j2/resume': (Object? _, Map<String, dynamic>? _) => _is('j2', 'ayse@ornek.test', 'queued'),
      });
      Uyg.api = api;
      await t.pumpWidget(testUygulamasi(const TasimalarEkrani()));
      await t.pump(const Duration(milliseconds: 300));
      final ilk = api.istekler.firstWhere((i) => i.$2 == '/api/v1/migrations');
      expect((ilk.$4?['latest'], ilk.$4?['page_size']), ('1', '100'));
      expect(find.text('Kutular'), findsOneWidget);
      expect(find.text('Toplu yüklemeler'), findsOneWidget);
      expect(find.text('Sürüyor 1'), findsOneWidget);
      expect(find.text('Duraklatıldı 1'), findsOneWidget);
      expect(find.text('Başarısız 1'), findsOneWidget);
      expect(find.text('Tümü 3'), findsOneWidget);
      expect(find.textContaining('Son güncelleme 10:00:02'), findsOneWidget);
      expect(find.text(_girisHatasi), findsOneWidget);
      expect(istek, 1);

      // Süren iş var: 1 sn'de bir (testte) yenilenir; ikinci ölçümle hız ve kalan süre görünür.
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 50));
      expect(istek, 2);
      expect(find.textContaining('Son güncelleme 10:00:04'), findsOneWidget);
      expect(find.textContaining('1,0 MB/sn'), findsOneWidget);
      expect(find.textContaining('~2 dk kaldı'), findsOneWidget);
      expect(find.textContaining('40 / 1.000 ileti'), findsOneWidget);

      // Sayaç süzer (sunucuya status gider, sayaçlar süzgeçten bağımsız).
      await t.tap(find.byKey(const ValueKey('sayac-failed')));
      await t.pump(const Duration(milliseconds: 200));
      expect(api.istekler.last.$4?['status'], 'failed');
      expect(find.text('ali@ornek.test'), findsNothing);
      expect(find.text('veli@ornek.test'), findsOneWidget);
      expect(find.text('Sürüyor 1'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('sayac-failed')));
      await t.pump(const Duration(milliseconds: 200));
      expect(api.istekler.last.$4?.containsKey('status'), isFalse, reason: 'ikinci dokunuş süzgeci kaldırır');

      // Bitince sakin aralığa (testte 10 sn) geçer.
      suruyor = false;
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(milliseconds: 50));
      final sonra = istek;
      expect(find.text('Sürüyor 0'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(istek, sonra, reason: 'süren iş yokken 3 sn içinde yenilenmez');
      await t.pump(const Duration(seconds: 8));
      await t.pump(const Duration(milliseconds: 50));
      expect(istek, sonra + 1);

      // Eylemler: duraklatılmışta Sürdür, başarısızda Şifreyi düzelt.
      if (dar) {
        expect(find.byKey(const ValueKey('surdur-j2')), findsOneWidget);
        expect(find.byKey(const ValueKey('yeniden-j3')), findsOneWidget);
        await t.ensureVisible(find.byKey(const ValueKey('surdur-j2')));
        await t.pump(const Duration(milliseconds: 100));
        await t.tap(find.byKey(const ValueKey('surdur-j2')));
      } else {
        // Tamamlanan işin menüsü yok: ilk menü duraklatılmış işin.
        await t.tap(find.byTooltip('İşlemler').first);
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('Sürdür').last);
      }
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      expect(api.istendi('POST', '/api/v1/migrations/j2/resume'), isTrue);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 15));
    });
  }

  testWidgets('Durdur onay ister (Kutular, süren iş)', (t) async {
    ekranBoyutu(t, const Size(1400, 900));
    kullaniciAyarla();
    final api = SahteApi({
      'GET /api/v1/migration-batches': {'items': <Object>[]},
      'GET /api/v1/migrations': {
        'items': [_is('j1', 'ali@ornek.test', 'running', biten: 10)],
        'total': 1,
        'counts': {'running': 1},
      },
      'POST /api/v1/migrations/j1/cancel': (Object? _, Map<String, dynamic>? _) => _is('j1', 'ali@ornek.test', 'running'),
    });
    Uyg.api = api;
    await t.pumpWidget(testUygulamasi(const TasimalarEkrani()));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byTooltip('İşlemler').first);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Durdur').last);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(api.istendi('POST', '/api/v1/migrations/j1/cancel'), isFalse, reason: 'önce onay istenir');
    await t.tap(find.widgetWithText(FilledButton, 'Durdur'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(api.istendi('POST', '/api/v1/migrations/j1/cancel'), isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 15));
  });

  testWidgets('Toplu yüklemeler geçmiş sekmesi Kutular\'a yönlendirir', (t) async {
    ekranBoyutu(t, const Size(1400, 900));
    kullaniciAyarla();
    Uyg.api = SahteApi({
      'GET /api/v1/migration-batches': {
        'items': [
          _toplu({'completed': 3}),
        ],
      },
      'GET /api/v1/migrations': {'items': <Object>[], 'total': 0, 'counts': <String, int>{}},
    });
    await t.pumpWidget(testUygulamasi(const TasimalarEkrani(ilkSekme: 1)));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Kutular sekmesine bakın'), findsOneWidget);
    expect(find.text('mail.eski-sunucu.test'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 15));
  });

  for (final dar in [false, true]) {
    testWidgets('Başarısızları yeniden başlat: aynı şifre, denetle, başlat, şifreler silinir (${dar ? 'telefon' : 'masaüstü'})', (t) async {
      ekranBoyutu(t, dar ? const Size(400, 860) : const Size(1400, 900));
      kullaniciAyarla();
      final govdeler = <Map>[];
      var topluIstek = 0;
      const ozelSifre = 'Ortak,"Sifre";9';
      final api = SahteApi({
        'GET /api/v1/migration-batches/b1': (Object? _, Map<String, dynamic>? _) {
          topluIstek++;
          return {
            'batch': _toplu({'completed': 1, 'failed': 2}),
            'jobs': [
              _is('j1', 'ali@ornek.test', 'completed', biten: 100),
              _is('j2', 'ayse@ornek.test', 'failed', toplam: 0, hata: _girisHatasi),
              _is('j3', 'veli@ornek.test', 'failed', biten: 30, hata: 'Kaynak sunucuya bağlanılamadı: zaman aşımı'),
            ],
          };
        },
        'POST /api/v1/migrations/bulk': (Object? g, Map<String, dynamic>? _) {
          final m = g as Map;
          govdeler.add(m);
          final deneme = m['dry_run'] == true;
          return {
            'dry_run': deneme,
            'valid': 2,
            'rejected': 0,
            'capacity': 25,
            'rows': [
              {'line': 2, 'mailbox_address': 'ayse@ornek.test', 'status': deneme ? 'ok' : 'created'},
              {'line': 3, 'mailbox_address': 'veli@ornek.test', 'status': deneme ? 'ok' : 'created'},
            ],
            if (!deneme) ...{'created': 2, 'batch_id': 'b2'},
          };
        },
      });
      Uyg.api = api;
      await t.pumpWidget(testUygulamasi(const Scaffold(body: TopluTasimaAyrinti(id: 'b1'))));
      await t.pump(const Duration(milliseconds: 300));

      // Tek iş: giriş hatasında "Şifreyi düzeltip…", zaman aşımında "Yeniden başlat" + atlama ipucu.
      expect(find.descendant(of: find.byKey(const ValueKey('yeniden-j2')), matching: find.text('Şifreyi düzeltip yeniden başlat')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('yeniden-j3')), matching: find.text('Yeniden başlat')), findsOneWidget);
      await t.ensureVisible(find.byKey(const ValueKey('yeniden-j3')));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(const ValueKey('yeniden-j3')));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('tasima-atlama-ipucu')), findsOneWidget);
      expect(find.widgetWithText(TextField, 'veli@ornek.test'), findsOneWidget);
      await t.tap(find.text('Vazgeç'));
      await t.pump(const Duration(milliseconds: 400));

      await t.ensureVisible(find.byKey(const ValueKey('basarisizlari-yeniden')));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.byKey(const ValueKey('basarisizlari-yeniden')));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Başarısızları yeniden başlat'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'mail.eski-sunucu.test'), findsOneWidget);
      expect(find.byKey(const ValueKey('sifre-j2')), findsOneWidget);
      expect(find.byKey(const ValueKey('sifre-j3')), findsOneWidget);
      expect(find.byKey(const ValueKey('dahil-j1')), findsNothing, reason: 'yalnızca başarısızlar');
      bool etkin(String k) => t.widget<ButtonStyleButton>(find.byKey(ValueKey(k))).onPressed != null;
      expect(etkin('yeniden-denetle'), isFalse, reason: 'şifre girilmeden denetlenmez');

      await t.tap(find.byKey(const ValueKey('ayni-sifre')));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('sifre-j2')), findsNothing);
      final ortak = find.byKey(const ValueKey('ortak-sifre'));
      expect(t.widget<TextField>(ortak).obscureText, isTrue);
      await t.enterText(ortak, ozelSifre);
      await t.pump();
      expect(etkin('yeniden-denetle'), isTrue);
      expect(etkin('yeniden-baslat'), isFalse);

      await t.ensureVisible(find.byKey(const ValueKey('yeniden-denetle')));
      await t.tap(find.byKey(const ValueKey('yeniden-denetle')));
      await t.pump(const Duration(milliseconds: 300));
      expect(govdeler.single, {
        'organization_id': 'o1',
        'host': 'mail.eski-sunucu.test',
        'port': 993,
        'security': 'tls',
        'csv': tasimaCsv([('ayse@ornek.test', 'ayse@ornek.test', ozelSifre), ('veli@ornek.test', 'veli@ornek.test', ozelSifre)]),
        'dry_run': true,
      });
      expect((govdeler.single['csv'] as String).split('\n')[1], '"ayse@ornek.test","ayse@ornek.test","Ortak,""Sifre"";9"');
      expect(find.text('Hazır'), findsNWidgets(2));
      expect(find.text('2 taşımayı başlat'), findsOneWidget);

      await t.ensureVisible(find.byKey(const ValueKey('yeniden-baslat')));
      await t.tap(find.byKey(const ValueKey('yeniden-baslat')));
      await t.pump(const Duration(milliseconds: 300));
      expect(govdeler.last['dry_run'], false);
      expect(find.text('Başlatıldı'), findsNWidgets(2));
      expect(find.text('2 taşıma başlatıldı, 0 satır başlatılmadı'), findsOneWidget);
      expect(t.widget<TextField>(ortak).controller!.text, isEmpty, reason: 'şifreler silinir');
      expect(etkin('yeniden-baslat'), isFalse);

      final once = topluIstek;
      await t.tap(find.byKey(const ValueKey('yeniden-kapat')));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      expect(topluIstek, once + 1, reason: 'kapatınca toplu taşıma yenilenir');

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('kutu ayrıntısı taşımaya bağlanır', (t) async {
    ekranBoyutu(t, const Size(1400, 900));
    kullaniciAyarla();
    final kutu = {
      'id': 'mb-j3',
      'address': 'veli@ornek.test',
      'display_name': 'Veli',
      'domain_id': 'd1',
      'domain_name': 'ornek.test',
      'organization_id': 'o1',
      'organization_name': 'Örnek Denetim A.Ş.',
      'quota_bytes': 1 << 30,
      'used_bytes': 0,
      'status': 'active',
      'created_at': '2026-11-01T10:00:00Z',
    };
    final api = SahteApi({
      'GET /api/v1/mailboxes/mb-j3': kutu,
      'GET /api/v1/migrations': {
        'items': [_is('j3', 'veli@ornek.test', 'failed', hata: _girisHatasi)],
        'total': 1,
      },
      'GET /api/v1/migrations/j3': _is('j3', 'veli@ornek.test', 'failed', hata: _girisHatasi),
    });
    Uyg.api = api;
    await t.pumpWidget(
      testUygulamasi(
        Scaffold(
          body: KutuDetay(kutu: PostaKutusu.coz(kutu), degisti: (_) {}),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Tüm taşımalar'), findsOneWidget);
    expect(find.text('Başarısız'), findsOneWidget);
    expect(find.byKey(const ValueKey('yeniden-j3')), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('kutu-tasima-j3')));
    await t.tap(find.text(_girisHatasi));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(api.istendi('GET', '/api/v1/migrations/j3'), isTrue);
    expect(find.text('KAYNAK'), findsOneWidget);
    expect(find.text('Toplu taşımayı aç'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
