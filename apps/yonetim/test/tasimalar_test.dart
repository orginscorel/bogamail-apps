import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:yonetim/ekranlar/bolumler.dart';
import 'package:yonetim/ekranlar/kutu_detay.dart';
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
  setUp(() => tasimaYenilemeAraligi = const Duration(seconds: 1));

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
      await t.pumpWidget(testUygulamasi(const TasimalarEkrani()));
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

  testWidgets('Tüm taşımalar: durum çipleri sunucuya gider, Durdur ve Sürdür', (t) async {
    ekranBoyutu(t, const Size(1400, 900));
    kullaniciAyarla();
    final api = SahteApi({
      'GET /api/v1/migration-batches': {'items': <Object>[]},
      'GET /api/v1/migrations': (Object? _, Map<String, dynamic>? q) {
        final hepsi = [
          _is('j1', 'ali@ornek.test', 'running', biten: 10, toplu: null),
          _is('j2', 'ayse@ornek.test', 'paused', biten: 5, hata: 'Kaynak sunucu yanıt vermiyor', toplu: null),
          _is('j3', 'veli@ornek.test', 'failed', hata: _girisHatasi, toplu: null),
        ];
        // Eski sunucu gibi süzgeci yok sayar: uygulama yerelde de süzmeli.
        return {'items': hepsi, 'total': hepsi.length};
      },
      'POST /api/v1/migrations/j1/cancel': (Object? _, Map<String, dynamic>? _) => _is('j1', 'ali@ornek.test', 'running'),
      'POST /api/v1/migrations/j2/resume': (Object? _, Map<String, dynamic>? _) => _is('j2', 'ayse@ornek.test', 'queued'),
    });
    Uyg.api = api;
    await t.pumpWidget(testUygulamasi(const TasimalarEkrani(ilkSekme: 1)));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('ali@ornek.test'), findsOneWidget);
    expect(find.text('ayse@ornek.test'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('durum-failed')));
    await t.pump(const Duration(milliseconds: 300));
    final son = api.istekler.lastWhere((i) => i.$2 == '/api/v1/migrations');
    expect(son.$4?['status'], 'failed');
    expect(find.text('ali@ornek.test'), findsNothing);
    expect(find.text('veli@ornek.test'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('durum-')));
    await t.pump(const Duration(milliseconds: 300));
    expect(api.istekler.lastWhere((i) => i.$2 == '/api/v1/migrations').$4?.containsKey('status'), isFalse);

    // Satır menüsü: süren işte Durdur (onaylı), duraklatılmışta Sürdür.
    Future<void> menu(int sira, String eylem) async {
      await t.tap(find.byTooltip('İşlemler').at(sira));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text(eylem).last);
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
    }

    await menu(1, 'Sürdür');
    expect(api.istendi('POST', '/api/v1/migrations/j2/resume'), isTrue);
    await menu(0, 'Durdur');
    expect(api.istendi('POST', '/api/v1/migrations/j1/cancel'), isFalse, reason: 'önce onay istenir');
    await t.tap(find.widgetWithText(FilledButton, 'Durdur'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(api.istendi('POST', '/api/v1/migrations/j1/cancel'), isTrue);
    await menu(2, 'Şifreyi düzeltip yeniden başlat');
    expect(find.byKey(const ValueKey('tasima-sifre')), findsOneWidget);
    await t.tap(find.text('Vazgeç'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(seconds: 2));

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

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
