// Vitrin kipi: App Store / mağaza ekran görüntüleri için anonim, uydurma örnek veri.
// Yalnız `--dart-define=VITRIN=true` ile derlenen paketlerde etkindir; üretim derlemelerinde `vitrinAcik` sabiti false
// olduğundan bu sınıf hiç kurulmaz ve ağ davranışı değişmez. Ağa hiç çıkılmaz, gerçek müşteri verisi kullanılmaz;
// IP'ler belgeleme aralıklarındandır (203.0.113.x, 198.51.100.x), alan adları ve kişiler uydurmadır.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:boga_ortak/boga_ortak.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const vitrinAcik = bool.fromEnvironment('VITRIN');

/// Demo kipi (App Store incelemesi / tanıtım): giriş ekranındaki "Demo hesabıyla incele" düğmesi ya da aşağıdaki sabit
/// kimlik ile açılır; Uyg.api çalışma anında [VitrinApi] olur (örnek veri, ağ yok). Çıkışta kapanır, cihazda saklanmaz.
final demoKipi = ValueNotifier<bool>(false);
const demoKullanici = 'elif@ornek-firma.com';
const demoParola = 'Yonetim-Demo-2026';

/// Açılışta gösterilecek ekran. Sırayla: VITRIN_EKRAN ortam değişkeni (Mac), uygulama belgeler dizinindeki
/// `vitrin-ekran.txt` (simülatör: `simctl get_app_container … data`), NSUserDefaults `flutter.vitrin_ekran`
/// (simctl launch … -flutter.vitrin_ekran X), en son --dart-define=VITRIN_EKRAN.
/// Değerler: ozet | sunucular | tehdit | teslimat | teslim-teshisi | posta-kutulari | alarmlar
Future<String> vitrinEkranOku() async {
  if (!vitrinAcik) return '';
  final e = Platform.environment['VITRIN_EKRAN'] ?? '';
  if (e.isNotEmpty) return e;
  try {
    final d = await getApplicationDocumentsDirectory();
    final f = File('${d.path}/vitrin-ekran.txt');
    if (await f.exists()) {
      final v = (await f.readAsString()).trim();
      if (v.isNotEmpty) return v;
    }
  } catch (_) {}
  try {
    final v = (await SharedPreferences.getInstance()).getString('vitrin_ekran') ?? '';
    if (v.isNotEmpty) return v;
  } catch (_) {}
  return const String.fromEnvironment('VITRIN_EKRAN', defaultValue: 'ozet');
}

/// Kök yakalama sınırı (masaüstü). Pencere 1440×900'den küçükse içerik [vitrinSarmal] ile ölçeklenir ve
/// [vitrinIcAnahtar] 1440×900 mantıksal içeriği taşır.
final vitrinAnahtar = GlobalKey();
final vitrinIcAnahtar = GlobalKey();

bool get _masaustu => !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

/// MaterialApp.builder içinde: masaüstünde içerik 1440×900 mantıksal boyutta yerleşir; pencere küçükse
/// (CI ekranı 1024×768) sığacak kadar küçültülerek çizilir, kare iç sınırdan tam çözünürlükte alınır.
Widget vitrinSarmal(BuildContext ctx, Widget child) {
  if (!vitrinAcik) return child;
  if (!_masaustu) return RepaintBoundary(key: vitrinAnahtar, child: child);
  return RepaintBoundary(
    key: vitrinAnahtar,
    child: LayoutBuilder(
      builder: (c, k) {
        const tw = 1440.0, th = 900.0;
        final w = k.maxWidth, h = k.maxHeight;
        if (!w.isFinite || !h.isFinite) return child;
        final f = (w / tw) < (h / th) ? (w / tw) : (h / th);
        if (f >= 1) return RepaintBoundary(key: vitrinIcAnahtar, child: child);
        final mq = MediaQuery.of(c);
        return Transform.scale(
          scale: f,
          alignment: Alignment.topLeft,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: tw,
            maxWidth: tw,
            minHeight: th,
            maxHeight: th,
            child: SizedBox(
              width: tw,
              height: th,
              child: MediaQuery(
                data: mq.copyWith(
                  size: const Size(tw, th),
                  devicePixelRatio: mq.devicePixelRatio / f,
                  padding: EdgeInsets.zero,
                  viewPadding: EdgeInsets.zero,
                  viewInsets: EdgeInsets.zero,
                ),
                child: RepaintBoundary(key: vitrinIcAnahtar, child: child),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Ekran yerleşince uygulamayı PNG'ye yazar (genişlik 2880 px) ve masaüstünde çıkar.
Future<void> vitrinYakala(String ekran, {Duration bekle = const Duration(seconds: 7)}) async {
  if (!vitrinAcik || !_masaustu) return;
  await Future<void>.delayed(bekle);
  try {
    final ro = (vitrinIcAnahtar.currentContext ?? vitrinAnahtar.currentContext)?.findRenderObject();
    if (ro is! RenderRepaintBoundary) return;
    final oran = ro.size.width > 0 ? 2880 / ro.size.width : 2.0;
    final img = await ro.toImage(pixelRatio: oran);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    if (bd == null) return;
    final d = await getApplicationSupportDirectory();
    final f = File('${d.path}/vitrin-$ekran.png');
    await f.writeAsBytes(bd.buffer.asUint8List(), flush: true);
    debugPrint('vitrin: ${f.path}');
  } catch (e) {
    debugPrint('vitrin yakalama hatası: $e');
  }
  await Future<void>.delayed(const Duration(milliseconds: 500));
  exit(0);
}

/// Ağ yerine sabit yanıtlar döndüren istemci. Yollar `/api/v1/…` biçiminde gelir. Hiçbir istek hata fırlatmaz;
/// bilinmeyen uç noktalar boş ama geçerli bir yanıt alır (ekran boş durumunu gösterir, çökmez).
class VitrinApi extends BogaApi {
  VitrinApi() : super(uygulama: 'yonetim', csrfCerezi: 'bm_csrf') {
    sunucu = 'https://posta.bogahost.com';
  }

  @override
  Future<void> baslat() async {}
  @override
  Future<bool> oturumVar() async => true;
  @override
  Future<void> sunucuAyarla(String url) async => sunucu = url;
  @override
  Future<void> cerezleriTemizle() async {}
  @override
  Future<Uint8List> indir(String yol, {Map<String, dynamic>? q, void Function(int, int)? ilerleme}) async {
    ilerleme?.call(_png.length, _png.length);
    return Uint8List.fromList(_png);
  }

  @override
  Future<dynamic> get(String yol, {Map<String, dynamic>? q}) async => _yanit(yol, q ?? const {});
  @override
  Future<dynamic> post(String yol, [Object? govde]) async => _yanit(yol, const {}, govde);
  @override
  Future<dynamic> put(String yol, [Object? govde]) async => _yanit(yol, const {}, govde);
  @override
  Future<dynamic> patch(String yol, [Object? govde]) async => _yanit(yol, const {}, govde);
  @override
  Future<dynamic> delete(String yol, {Object? govde, Map<String, dynamic>? q}) async => _yanit(yol, q ?? const {}, govde);

  Future<dynamic> _yanit(String yol, Map<String, dynamic> q, [Object? govde]) async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final y = yol.replaceFirst(RegExp(r'^/api/v1/'), '').replaceAll(RegExp(r'/+$'), '');
    switch (y) {
      case 'auth/me':
        return {'user': _ben, 'context': _baglam};
      case 'auth/logout':
        return {'ok': true};
      case 'app/release':
        return {'available': false, 'min_build': 0};
      case 'stats/overview':
        return _ozet;
      case 'stats/traffic':
        return {'items': _trafik(int.tryParse('${q['hours'] ?? 24}') ?? 24)};
      case 'alerts/active':
        return {'items': _etkinAlarmlar()};
      case 'alerts/history':
        final d = '${q['status'] ?? ''}';
        final l = _alarmGecmisi().where((o) => d.isEmpty || o['status'] == d).toList();
        final sinir = int.tryParse('${q['limit'] ?? 0}') ?? 0;
        return {'items': sinir > 0 ? l.take(sinir).toList() : l};
      case 'alerts/kinds':
        return {'items': _alarmTurleri, 'outbound_mode': 'direct', 'external_email': true};
      case 'alerts/rules':
        return {'items': _alarmKurallari()};
      case 'alerts/channels':
        return {'items': _alarmKanallari()};
      case 'alerts/evaluate':
        return {'notifications': 0};
      case 'health':
        return {'components': _saglik, 'checked_at': _once(dk: 1)};
      case 'system':
        return {'nodes': _dugumler(), 'note': ''};
      case 'outbound/engine':
        return _motor;
      case 'audit-logs':
        final kayitlar = _islemler();
        final boy = int.tryParse('${q['page_size'] ?? 25}') ?? 25;
        return {'items': kayitlar.take(boy).toList(), 'total': 1284, 'page': 1, 'page_size': boy};
      case 'quarantine':
        return {
          'items': const [],
          'total': 0,
          'summary': const {'held': 3, 'virus_7d': 2, 'blocked_7d': 5},
        };
      case 'settings':
        return _platformAyarlari;
      case 'activesync/settings':
        return _easAyarlari;
      case 'settings/limits':
        return _boyutLimitleri;
      case 'mailboxes':
        return _sayfa(_kutuFiltre(q), q);
      case 'domains':
        return _sayfa(_alanlar(), q);
      case 'organizations':
        return _sayfa(_musteriler(), q);
      case 'threat/summary':
        return _tehditOzeti;
      case 'threat/detections':
        return _sayfa(_tespitler(), q);
      case 'attachment-reports':
        return _sayfa(_ekRaporlari(), q);
      case 'clicks':
        return _sayfa(_tiklamalar(), q);
      case 'threat/settings':
        return {'settings': const {}};
      case 'monitor/issues':
        return _izleme();
      case 'monitor/settings':
        return {'enabled': true, 'interval_minutes': 30, 'smtp_timeout_seconds': 10, 'dbl_zones': const <String>[]};
      case 'monitor/run':
        return {'ok': true, 'started': true};
      case 'deliverability/bounces':
        return _geriDonmeler('${q['range'] ?? '7d'}');
    }
    final kutu = RegExp(r'^mailboxes/([^/]+)$').firstMatch(y);
    if (kutu != null) {
      final k = _kutular().where((m) => m['id'] == kutu.group(1)).firstOrNull;
      if (k != null) return {...k, if (govde is Map && govde['status'] != null) 'status': govde['status']};
    }
    final alan = RegExp(r'^domains/([^/]+)$').firstMatch(y);
    if (alan != null) {
      final a = _alanlar().where((m) => m['id'] == alan.group(1)).firstOrNull;
      if (a != null) return a;
    }
    final org = RegExp(r'^organizations/([^/]+)$').firstMatch(y);
    if (org != null) {
      final o = _musteriler().where((m) => m['id'] == org.group(1)).firstOrNull;
      if (o != null) return o;
    }
    if (RegExp(r'^monitor/domains/[^/]+/history$').hasMatch(y)) return {'items': const []};
    if (RegExp(r'^monitor/domains/[^/]+/run$').hasMatch(y)) return {'ok': true};
    // Bilinmeyen uç nokta: boş ama geçerli.
    return {'ok': true, 'items': const [], 'data': const [], 'total': 0};
  }

  /// Sayfalı liste yanıtı ({items, total, page, page_size}); yerelde sayfalar.
  Map<String, dynamic> _sayfa(List<Map<String, dynamic>> l, Map<String, dynamic> q) {
    final sayfa = math.max(1, int.tryParse('${q['page'] ?? 1}') ?? 1);
    final boy = math.max(1, int.tryParse('${q['page_size'] ?? 25}') ?? 25);
    final a = ((sayfa - 1) * boy).clamp(0, l.length), z = (sayfa * boy).clamp(0, l.length);
    return {'items': l.sublist(a, z), 'total': l.length, 'page': sayfa, 'page_size': boy};
  }

  List<Map<String, dynamic>> _kutuFiltre(Map<String, dynamic> q) {
    final ara = '${q['q'] ?? ''}'.toLowerCase();
    final durum = '${q['status'] ?? ''}';
    final alan = '${q['domain_id'] ?? ''}';
    final org = '${q['organization_id'] ?? ''}';
    return _kutular()
        .where(
          (k) =>
              (ara.isEmpty || '${k['address']}'.contains(ara) || '${k['display_name']}'.toLowerCase().contains(ara)) &&
              (durum.isEmpty || k['status'] == durum) &&
              (alan.isEmpty || k['domain_id'] == alan) &&
              (org.isEmpty || k['organization_id'] == org),
        )
        .toList();
  }
}

// ---- Zaman yardımcıları: veriler ekran görüntüsü alınan ana göre "az önce / 2 saat önce" görünür ----------------

/// Şu andan [gun] gün, [saat] saat, [dk] dakika öncesi (ISO 8601, UTC).
String _once({int gun = 0, int saat = 0, int dk = 0}) => DateTime.now().toUtc().subtract(Duration(days: gun, hours: saat, minutes: dk)).toIso8601String();

// ---- Sabit veriler (tamamı uydurma) --------------------------------------------------------------------------------

/// 1×1 saydam PNG (indir() için geçerli bayt).
const _png = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, //
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, //
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

const _gib = 1024 * 1024 * 1024;
const _tib = 1024 * _gib;

const _ben = <String, dynamic>{
  'id': 'u-1',
  'email': 'elif@ornek-firma.com',
  'display_name': 'Elif Kaya',
  'role': 'super_admin',
  'permissions': null,
  'organization_id': null,
  'reseller_id': null,
  'impersonation': null,
  'mfa_enabled': true,
};

const _baglam = <String, dynamic>{'organization': null, 'reseller': null, 'features': <String, dynamic>{}};

/// GET /stats/overview
const _ozet = <String, dynamic>{
  'organizations': 12,
  'domains': 23,
  'domains_pending': 1,
  'gateway_domains': 3,
  'mailboxes': 196,
  'active_mailboxes': 184,
  'allocated_bytes': 2748779069440, // 2,5 TB
  'used_bytes': 1209462790553, // 1,1 TB
  'messages_received_today': 8426,
  'rejected_messages': 1193,
  'delivered_today': 6310,
  'failed_today': 14,
  'queue_depth': 7,
  'messages_sent_today': 3148,
  'gateway_relayed_today': 412,
  'spam_blocked': 1021,
  'delivery_success_rate': 99.4,
  'unavailable': <String, dynamic>{},
};

/// GET /stats/traffic?hours=N → saatlik dilimler. Gün içi eğrisi: 08-18 yoğun, gece sakin; son 24 saat öncekinden
/// biraz yüksek (özetteki değişim okları yeşil görünür).
List<Map<String, dynamic>> _trafik(int saat) {
  final simdi = DateTime.now().toUtc();
  final bas = DateTime.utc(simdi.year, simdi.month, simdi.day, simdi.hour).subtract(Duration(hours: saat - 1));
  return [for (var i = 0; i < saat; i++) _dilim(bas.add(Duration(hours: i)), i, saat)];
}

Map<String, dynamic> _dilim(DateTime t, int i, int n) {
  final yerel = t.toLocal().hour;
  final gunduz = yerel >= 8 && yerel <= 18 ? 1.0 : (yerel >= 6 && yerel <= 22 ? .55 : .25);
  final dalga = 1 + .18 * math.sin(i * 1.7) + .1 * math.cos(i * .9);
  final son = i >= n ~/ 2 ? 1.08 : 1.0;
  final kabul = (520 * gunduz * dalga * son).round();
  final ret = (kabul * .14 * (1 + .3 * math.sin(i * 2.3))).round();
  return {
    'hour': t.toIso8601String(),
    'accepted': kabul,
    'rejected': ret,
    'delivered': (kabul * .74).round(),
    'failed': (kabul * .0018).round(),
    'deferred': (kabul * .011).round(),
  };
}

/// GET /alerts/active → items (EtkinAlarm.coz)
List<Map<String, dynamic>> _etkinAlarmlar() => [
  {
    'rule_id': 'r-2',
    'name': 'Disk kullanımı',
    'kind': 'disk_usage',
    'severity': 'warning',
    'subject': 'mx2.ornek-posta.net',
    'label': 'mx2.ornek-posta.net · ileti deposu',
    'value': 86.4,
    'threshold': 85,
    'detail': 'İleti deposu %86 dolu; 30 günlük büyüme hızıyla 6 hafta içinde dolar.',
    'since': _once(saat: 3, dk: 12),
  },
  {
    'rule_id': 'r-4',
    'name': 'Geri dönme oranı',
    'kind': 'bounce_rate',
    'severity': 'warning',
    'subject': 'musteri-a.com',
    'label': 'musteri-a.com',
    'value': 4.2,
    'threshold': 3,
    'detail': 'Son 1 saatte 212 gönderimin 9\'u kalıcı hata aldı (çoğu bilinmeyen alıcı).',
    'since': _once(dk: 41),
  },
];

/// GET /alerts/history → items (AlarmOlayi.coz)
List<Map<String, dynamic>> _alarmGecmisi() => [
  {
    'id': 9123,
    'at': _once(dk: 41),
    'organization_name': 'Müşteri A Lojistik',
    'rule_name': 'Geri dönme oranı',
    'kind': 'bounce_rate',
    'severity': 'warning',
    'status': 'firing',
    'label': 'musteri-a.com',
    'value': 4.2,
    'threshold': 3,
    'detail': 'Son 1 saatte 212 gönderimin 9\'u kalıcı hata aldı.',
    'deliveries': [
      {'channel': 'Operasyon e-postası', 'ok': true, 'error': ''},
      {'channel': 'Nöbet webhook', 'ok': true, 'error': ''},
    ],
  },
  {
    'id': 9118,
    'at': _once(saat: 3, dk: 12),
    'organization_name': '',
    'rule_name': 'Disk kullanımı',
    'kind': 'disk_usage',
    'severity': 'warning',
    'status': 'firing',
    'label': 'mx2.ornek-posta.net · ileti deposu',
    'value': 86.4,
    'threshold': 85,
    'detail': 'İleti deposu %86 dolu.',
    'deliveries': [
      {'channel': 'Operasyon e-postası', 'ok': true, 'error': ''},
    ],
  },
  {
    'id': 9104,
    'at': _once(saat: 7, dk: 25),
    'organization_name': '',
    'rule_name': 'Başarısız girişler',
    'kind': 'auth_failures',
    'severity': 'critical',
    'status': 'resolved',
    'label': '198.51.100.44',
    'value': 12,
    'threshold': 50,
    'detail': 'Kaba kuvvet denemesi 24 saat yasakla kesildi; deneme sayısı eşiğin altına indi.',
    'deliveries': [
      {'channel': 'Operasyon e-postası', 'ok': true, 'error': ''},
      {'channel': 'Nöbet webhook', 'ok': true, 'error': ''},
    ],
  },
  {
    'id': 9097,
    'at': _once(saat: 9, dk: 2),
    'organization_name': '',
    'rule_name': 'Başarısız girişler',
    'kind': 'auth_failures',
    'severity': 'critical',
    'status': 'firing',
    'label': '198.51.100.44',
    'value': 318,
    'threshold': 50,
    'detail': 'Tek IP\'den 1 saatte 318 başarısız IMAP girişi.',
    'deliveries': [
      {'channel': 'Operasyon e-postası', 'ok': true, 'error': ''},
      {'channel': 'Nöbet webhook', 'ok': false, 'error': 'HTTP 502 (yeniden denenecek)'},
    ],
  },
  {
    'id': 9080,
    'at': _once(gun: 1, saat: 2),
    'organization_name': 'Müşteri B Danışmanlık',
    'rule_name': 'Sertifika kalan gün',
    'kind': 'cert_days',
    'severity': 'warning',
    'status': 'resolved',
    'label': 'posta.musteri-b.com.tr',
    'value': 89,
    'threshold': 14,
    'detail': 'Sertifika yenilendi; 89 gün geçerli.',
    'deliveries': [
      {'channel': 'Operasyon e-postası', 'ok': true, 'error': ''},
    ],
  },
  {
    'id': 9061,
    'at': _once(gun: 2, saat: 5),
    'organization_name': '',
    'rule_name': 'Kuyruk derinliği',
    'kind': 'queue_depth',
    'severity': 'warning',
    'status': 'test',
    'label': 'Test bildirimi',
    'value': 0,
    'threshold': 100,
    'detail': 'Kanal testi (Nöbet webhook).',
    'deliveries': [
      {'channel': 'Nöbet webhook', 'ok': true, 'error': ''},
    ],
  },
];

/// GET /alerts/kinds → items (AlarmTuru.coz)
const _alarmTurleri = [
  {
    'key': 'queue_depth',
    'label': 'Kuyruk derinliği',
    'unit': 'ileti',
    'default_threshold': 100,
    'below': false,
    'hint': 'Teslim bekleyen ileti sayısı eşiği aşarsa.',
  },
  {'key': 'bounce_rate', 'label': 'Geri dönme oranı', 'unit': '%', 'default_threshold': 5, 'below': false, 'hint': 'Son 1 saatteki kalıcı hata oranı.'},
  {'key': 'disk_usage', 'label': 'Disk kullanımı', 'unit': '%', 'default_threshold': 85, 'below': false, 'hint': 'İleti deposu ya da spool doluluğu.'},
  {
    'key': 'cert_days',
    'label': 'Sertifika kalan gün',
    'unit': 'gün',
    'default_threshold': 14,
    'below': true,
    'hint': 'TLS sertifikası bitimine kalan gün eşiğin altına inerse.',
  },
  {
    'key': 'auth_failures',
    'label': 'Başarısız girişler',
    'unit': 'deneme/saat',
    'default_threshold': 50,
    'below': false,
    'hint': 'Tek IP\'den saatlik başarısız giriş.',
  },
  {'key': 'spam_ratio', 'label': 'Spam oranı', 'unit': '%', 'default_threshold': 30, 'below': false, 'hint': 'Gelen postada spam payı.'},
];

/// GET /alerts/rules → items (AlarmKurali.coz)
List<Map<String, dynamic>> _alarmKurallari() => [
  {
    'id': 'r-1',
    'organization_id': null,
    'organization_name': '',
    'kind': 'queue_depth',
    'name': 'Kuyruk derinliği',
    'threshold': 100,
    'severity': 'critical',
    'cooldown_minutes': 30,
    'notify_resolved': true,
    'channel_ids': ['k-1', 'k-2'],
    'enabled': true,
    'updated_at': _once(gun: 40),
    'firing': 0,
    'firing_since': null,
  },
  {
    'id': 'r-2',
    'organization_id': null,
    'organization_name': '',
    'kind': 'disk_usage',
    'name': 'Disk kullanımı',
    'threshold': 85,
    'severity': 'warning',
    'cooldown_minutes': 240,
    'notify_resolved': true,
    'channel_ids': ['k-1'],
    'enabled': true,
    'updated_at': _once(gun: 40),
    'firing': 1,
    'firing_since': _once(saat: 3, dk: 12),
  },
  {
    'id': 'r-3',
    'organization_id': null,
    'organization_name': '',
    'kind': 'auth_failures',
    'name': 'Başarısız girişler',
    'threshold': 50,
    'severity': 'critical',
    'cooldown_minutes': 60,
    'notify_resolved': true,
    'channel_ids': ['k-1', 'k-2'],
    'enabled': true,
    'updated_at': _once(gun: 12),
    'firing': 0,
    'firing_since': null,
  },
  {
    'id': 'r-4',
    'organization_id': 'o-2',
    'organization_name': 'Müşteri A Lojistik',
    'kind': 'bounce_rate',
    'name': 'Geri dönme oranı',
    'threshold': 3,
    'severity': 'warning',
    'cooldown_minutes': 60,
    'notify_resolved': true,
    'channel_ids': ['k-1', 'k-2'],
    'enabled': true,
    'updated_at': _once(gun: 5),
    'firing': 1,
    'firing_since': _once(dk: 41),
  },
  {
    'id': 'r-5',
    'organization_id': null,
    'organization_name': '',
    'kind': 'cert_days',
    'name': 'Sertifika kalan gün',
    'threshold': 14,
    'severity': 'warning',
    'cooldown_minutes': 1440,
    'notify_resolved': true,
    'channel_ids': ['k-1'],
    'enabled': true,
    'updated_at': _once(gun: 40),
    'firing': 0,
    'firing_since': null,
  },
  {
    'id': 'r-6',
    'organization_id': null,
    'organization_name': '',
    'kind': 'spam_ratio',
    'name': 'Spam oranı',
    'threshold': 30,
    'severity': 'warning',
    'cooldown_minutes': 120,
    'notify_resolved': false,
    'channel_ids': ['k-3'],
    'enabled': false,
    'updated_at': _once(gun: 3),
    'firing': 0,
    'firing_since': null,
  },
];

/// GET /alerts/channels → items (AlarmKanali.coz)
List<Map<String, dynamic>> _alarmKanallari() => [
  {
    'id': 'k-1',
    'organization_id': null,
    'organization_name': '',
    'kind': 'email',
    'name': 'Operasyon e-postası',
    'config': {
      'addresses': ['operasyon@ornek-firma.com', 'nobet@ornek-firma.com'],
    },
    'enabled': true,
    'last_status': 'ok',
    'last_error': '',
    'last_at': _once(dk: 41),
  },
  {
    'id': 'k-2',
    'organization_id': null,
    'organization_name': '',
    'kind': 'webhook',
    'name': 'Nöbet webhook',
    'config': {'url': 'https://nobet.ornek-firma.com/hooks/bogamail'},
    'enabled': true,
    'last_status': 'ok',
    'last_error': '',
    'last_at': _once(dk: 41),
  },
  {
    'id': 'k-3',
    'organization_id': null,
    'organization_name': '',
    'kind': 'panel',
    'name': 'Panel bildirimi',
    'config': <String, dynamic>{},
    'enabled': true,
    'last_status': '',
    'last_error': '',
    'last_at': null,
  },
];

/// GET /health → components
const _saglik = [
  {'name': 'api', 'status': 'ok', 'latency_ms': 3.2, 'detail': null},
  {'name': 'postgresql', 'status': 'ok', 'latency_ms': 1.8, 'detail': null},
  {'name': 'redis', 'status': 'ok', 'latency_ms': 0.6, 'detail': null},
  {'name': 'smtp-inbound', 'status': 'ok', 'latency_ms': 11.4, 'detail': null},
  {'name': 'smtp-submission', 'status': 'ok', 'latency_ms': 9.7, 'detail': null},
  {'name': 'outbound', 'status': 'ok', 'latency_ms': null, 'detail': '14 bağlantı etkin'},
  {'name': 'imap', 'status': 'ok', 'latency_ms': 6.1, 'detail': null},
  {'name': 'pop3', 'status': 'disabled', 'latency_ms': null, 'detail': 'kapalı'},
  {'name': 'antivirus', 'status': 'ok', 'latency_ms': 12.4, 'detail': null},
  {'name': 'delivery-queue', 'status': 'ok', 'latency_ms': null, 'detail': '7 ileti'},
];

/// GET /system → nodes (Dugum.coz; özet ilk düğümü gösterir). 4 sunucu: 3 sağlıklı, mx2 disk uyarısı.
List<Map<String, dynamic>> _dugumler() => [
  _dugum(
    ad: 'mx1.ornek-posta.net',
    rol: 'primary',
    ip: '203.0.113.10',
    cpu: 8,
    yuk: [0.84, 0.91, 0.77],
    bellekToplam: 32 * _gib,
    bellekBos: 19 * _gib,
    rss: 412 * 1024 * 1024,
    goroutine: 1842,
    kuyruk: 7,
    depoToplam: 2 * _tib,
    depoKullanilan: (1.1 * _tib).round(),
    spoolToplam: 200 * _gib,
    spoolKullanilan: 18 * _gib,
    surecSn: 1123456,
    sunucuSn: 4523456,
    pop3: false,
  ),
  _dugum(
    ad: 'mx2.ornek-posta.net',
    rol: 'secondary',
    ip: '203.0.113.11',
    cpu: 8,
    yuk: [1.62, 1.48, 1.31],
    bellekToplam: 32 * _gib,
    bellekBos: 11 * _gib,
    rss: 538 * 1024 * 1024,
    goroutine: 2210,
    kuyruk: 3,
    depoToplam: 2 * _tib,
    depoKullanilan: (1.728 * _tib).round(), // %86 → disk uyarısı
    spoolToplam: 200 * _gib,
    spoolKullanilan: 41 * _gib,
    surecSn: 648000,
    sunucuSn: 4523100,
    pop3: false,
  ),
  _dugum(
    ad: 'relay1.ornek-posta.net',
    rol: 'outbound',
    ip: '198.51.100.20',
    cpu: 4,
    yuk: [0.42, 0.39, 0.35],
    bellekToplam: 16 * _gib,
    bellekBos: 11 * _gib,
    rss: 196 * 1024 * 1024,
    goroutine: 964,
    kuyruk: 0,
    depoToplam: 500 * _gib,
    depoKullanilan: 96 * _gib,
    spoolToplam: 100 * _gib,
    spoolKullanilan: 7 * _gib,
    surecSn: 2217600,
    sunucuSn: 7862400,
    pop3: false,
    dinleyiciler: const [
      {'name': 'submission :587', 'addr': '198.51.100.20:587', 'status': 'ok', 'detail': null},
      {'name': 'smtps :465', 'addr': '198.51.100.20:465', 'status': 'ok', 'detail': null},
      {'name': 'https :443', 'addr': '198.51.100.20:443', 'status': 'ok', 'detail': null},
      {'name': 'metrics :9100', 'addr': '127.0.0.1:9100', 'status': 'ok', 'detail': null},
    ],
  ),
  _dugum(
    ad: 'gw1.ornek-posta.net',
    rol: 'gateway',
    ip: '198.51.100.21',
    cpu: 4,
    yuk: [0.21, 0.24, 0.19],
    bellekToplam: 16 * _gib,
    bellekBos: 12 * _gib,
    rss: 142 * 1024 * 1024,
    goroutine: 611,
    kuyruk: 0,
    depoToplam: 250 * _gib,
    depoKullanilan: 31 * _gib,
    spoolToplam: 100 * _gib,
    spoolKullanilan: 4 * _gib,
    surecSn: 2217000,
    sunucuSn: 7862000,
    pop3: false,
    dinleyiciler: const [
      {'name': 'smtp :25', 'addr': '198.51.100.21:25', 'status': 'ok', 'detail': null},
      {'name': 'https :443', 'addr': '198.51.100.21:443', 'status': 'ok', 'detail': null},
      {'name': 'metrics :9100', 'addr': '127.0.0.1:9100', 'status': 'ok', 'detail': null},
    ],
  ),
];

Map<String, dynamic> _dugum({
  required String ad,
  required String rol,
  required String ip,
  required int cpu,
  required List<double> yuk,
  required int bellekToplam,
  required int bellekBos,
  required int rss,
  required int goroutine,
  required int kuyruk,
  required int depoToplam,
  required int depoKullanilan,
  required int spoolToplam,
  required int spoolKullanilan,
  required int surecSn,
  required int sunucuSn,
  required bool pop3,
  List<Map<String, dynamic>>? dinleyiciler,
}) => {
  'hostname': ad,
  'role': rol,
  'version': '1.9.2',
  'go_version': 'go1.25.3',
  'os': 'linux/amd64',
  'cpus': cpu,
  'process_uptime': surecSn,
  'host_uptime': sunucuSn,
  'load_avg': yuk,
  'mem_total': bellekToplam,
  'mem_available': bellekBos,
  'process_rss': rss,
  'goroutines': goroutine,
  'queue_depth': kuyruk,
  'db_pool': {'acquired': 6, 'total': 20, 'max': 50},
  'disks': {
    'store': {'path': '/var/lib/bogamail/store', 'total_bytes': depoToplam, 'used_bytes': depoKullanilan, 'free_bytes': depoToplam - depoKullanilan},
    'spool': {'path': '/var/spool/bogamail', 'total_bytes': spoolToplam, 'used_bytes': spoolKullanilan, 'free_bytes': spoolToplam - spoolKullanilan},
  },
  'listeners':
      dinleyiciler ??
      [
        {'name': 'smtp :25', 'addr': '$ip:25', 'status': 'ok', 'detail': null},
        {'name': 'submission :587', 'addr': '$ip:587', 'status': 'ok', 'detail': null},
        {'name': 'smtps :465', 'addr': '$ip:465', 'status': 'ok', 'detail': null},
        {'name': 'imaps :993', 'addr': '$ip:993', 'status': 'ok', 'detail': null},
        {'name': 'pop3s :995', 'addr': '$ip:995', 'status': pop3 ? 'ok' : 'off', 'detail': pop3 ? null : 'kapalı'},
        {'name': 'https :443', 'addr': '$ip:443', 'status': 'ok', 'detail': null},
      ],
};

/// GET /outbound/engine
const _motor = <String, dynamic>{
  'available': true,
  'engine': {
    'mode': 'direct',
    'bulk_paused': false,
    'pause_reason': null,
    'delivered_10m': 418,
    'deferred_10m': 6,
    'failed_10m': 1,
    'running_connections': 14,
    'max_connections': 64,
    'queued': {'normal': 7, 'bulk': 0, 'held': 2},
  },
  'brakes': <Map<String, dynamic>>[],
};

/// GET /audit-logs → items (DenetimKaydi.coz)
List<Map<String, dynamic>> _islemler() => [
  {
    'id': 48211,
    'at': _once(dk: 12),
    'actor_email': 'elif@ornek-firma.com',
    'action': 'mailbox.create',
    'target_type': 'mailbox',
    'target_id': 'm-6',
    'organization_name': 'Müşteri A Lojistik',
    'ip': '198.51.100.7',
    'details': {'address': 'can.ozturk@musteri-a.com', 'quota_bytes': 25 * _gib},
    'impersonator_email': null,
  },
  {
    'id': 48204,
    'at': _once(dk: 48),
    'actor_email': 'elif@ornek-firma.com',
    'action': 'domain.verify',
    'target_type': 'domain',
    'target_id': 'd-3',
    'organization_name': 'Müşteri B Danışmanlık',
    'ip': '198.51.100.7',
    'details': {'domain': 'musteri-b.com.tr'},
    'impersonator_email': null,
  },
  {
    'id': 48190,
    'at': _once(saat: 2, dk: 5),
    'actor_email': 'murat@ornek-firma.com',
    'action': 'mailbox.password_reset',
    'target_type': 'mailbox',
    'target_id': 'm-4',
    'organization_name': 'Örnek Firma A.Ş.',
    'ip': '198.51.100.9',
    'details': {'address': 'zeynep.arslan@ornek-firma.com'},
    'impersonator_email': null,
  },
  {
    'id': 48177,
    'at': _once(saat: 3, dk: 30),
    'actor_email': 'murat@ornek-firma.com',
    'action': 'queue.retry',
    'target_type': 'queue',
    'target_id': 'Q7F3K2M9',
    'organization_name': null,
    'ip': '198.51.100.9',
    'details': <String, dynamic>{},
    'impersonator_email': null,
  },
  {
    'id': 48160,
    'at': _once(saat: 5, dk: 14),
    'actor_email': 'elif@ornek-firma.com',
    'action': 'domain.dkim_generate',
    'target_type': 'domain',
    'target_id': 'd-1',
    'organization_name': 'Örnek Firma A.Ş.',
    'ip': '198.51.100.7',
    'details': {'domain': 'ornek-firma.com', 'selector': 'bm2026'},
    'impersonator_email': null,
  },
  {
    'id': 48151,
    'at': _once(saat: 6, dk: 2),
    'actor_email': 'elif@ornek-firma.com',
    'action': 'auth.login',
    'target_type': 'user',
    'target_id': 'u-1',
    'organization_name': null,
    'ip': '198.51.100.7',
    'details': {'email': 'elif@ornek-firma.com'},
    'impersonator_email': null,
  },
];

/// GET /organizations → items (Organizasyon.coz)
List<Map<String, dynamic>> _musteriler() => [
  {
    'id': 'o-1',
    'name': 'Örnek Firma A.Ş.',
    'status': 'active',
    'reseller_name': null,
    'plan_name': 'Kurumsal',
    'max_domains': 10,
    'max_mailboxes': 250,
    'total_quota_bytes': 1 * _tib,
    'domain_count': 3,
    'mailbox_count': 84,
    'allocated_bytes': 620 * _gib,
    'used_bytes': 318 * _gib,
    'created_at': _once(gun: 412),
    'profile': <String, dynamic>{},
    'internal': false,
  },
  {
    'id': 'o-2',
    'name': 'Müşteri A Lojistik',
    'status': 'active',
    'reseller_name': 'Bayi Bilişim',
    'plan_name': 'İş',
    'max_domains': 5,
    'max_mailboxes': 100,
    'total_quota_bytes': 500 * _gib,
    'domain_count': 2,
    'mailbox_count': 61,
    'allocated_bytes': 410 * _gib,
    'used_bytes': 206 * _gib,
    'created_at': _once(gun: 230),
    'profile': <String, dynamic>{},
    'internal': false,
  },
  {
    'id': 'o-3',
    'name': 'Müşteri B Danışmanlık',
    'status': 'active',
    'reseller_name': null,
    'plan_name': 'Başlangıç',
    'max_domains': 2,
    'max_mailboxes': 25,
    'total_quota_bytes': 100 * _gib,
    'domain_count': 1,
    'mailbox_count': 9,
    'allocated_bytes': 90 * _gib,
    'used_bytes': 27 * _gib,
    'created_at': _once(gun: 61),
    'profile': <String, dynamic>{},
    'internal': false,
  },
];

/// GET /domains → items (AlanAdi.coz)
List<Map<String, dynamic>> _alanlar() => [
  _alan('d-1', 'ornek-firma.com', 'o-1', 'Örnek Firma A.Ş.', 'hosting', 'active', 71, gun: 410),
  _alan('d-2', 'musteri-a.com', 'o-2', 'Müşteri A Lojistik', 'hosting', 'active', 58, gun: 228),
  _alan('d-3', 'musteri-b.com.tr', 'o-3', 'Müşteri B Danışmanlık', 'hosting', 'active', 9, gun: 60),
  _alan('d-4', 'bulten.ornek-firma.com', 'o-1', 'Örnek Firma A.Ş.', 'hosting', 'active', 2, gun: 120),
  _alan('d-5', 'gateway-musteri.net', 'o-2', 'Müşteri A Lojistik', 'gateway', 'active', 0, gun: 90, gatewayHost: 'mail.gateway-musteri.net'),
  _alan('d-6', 'musteri-c.com', 'o-1', 'Örnek Firma A.Ş.', 'hosting', 'pending', 0, gun: 1, dogrulandi: false),
];

Map<String, dynamic> _alan(
  String id,
  String ad,
  String orgId,
  String orgAdi,
  String mod,
  String durum,
  int kutu, {
  required int gun,
  String? gatewayHost,
  bool dogrulandi = true,
}) => {
  'id': id,
  'name': ad,
  'unicode_name': ad,
  'mode': mod,
  'status': durum,
  'organization_id': orgId,
  'organization_name': orgAdi,
  'verification_txt': 'bogamail-verify=4f9c1e2a7b',
  'verified_at': dogrulandi ? _once(gun: gun) : null,
  'mailbox_count': kutu,
  'created_at': _once(gun: gun + 1),
  'dns_check': dogrulandi ? 'ok' : 'unchecked',
  'dns_checked_at': dogrulandi ? _once(dk: 18) : null,
  'gateway_host': gatewayHost ?? '',
  'gateway_port': gatewayHost == null ? 0 : 25,
  'dkim': dogrulandi
      ? {
          'selector': 'bm2026',
          'record_name': 'bm2026._domainkey.$ad',
          'record': 'v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8A…',
          'created_at': _once(gun: gun),
        }
      : null,
};

/// GET /mailboxes → items (PostaKutusu.coz). 10 kutu, biri askıda, biri kotaya yakın.
List<Map<String, dynamic>> _kutular() => [
  _kutu('m-1', 'elif.kaya@ornek-firma.com', 'Elif Kaya', 'd-1', 'o-1', 'Örnek Firma A.Ş.', 50 * _gib, (23.6 * _gib).round(), sonGirisDk: 4, gun: 410),
  _kutu('m-2', 'ayse.demir@ornek-firma.com', 'Ayşe Demir', 'd-1', 'o-1', 'Örnek Firma A.Ş.', 10 * _gib, (9.4 * _gib).round(), sonGirisDk: 37, gun: 388),
  _kutu('m-3', 'mehmet.yildiz@ornek-firma.com', 'Mehmet Yıldız', 'd-1', 'o-1', 'Örnek Firma A.Ş.', 25 * _gib, (11.2 * _gib).round(), sonGirisDk: 125, gun: 371),
  _kutu('m-4', 'zeynep.arslan@ornek-firma.com', 'Zeynep Arslan', 'd-1', 'o-1', 'Örnek Firma A.Ş.', 25 * _gib, (6.8 * _gib).round(), sonGirisDk: 1560, gun: 300),
  _kutu('m-5', 'info@ornek-firma.com', 'Bilgi', 'd-1', 'o-1', 'Örnek Firma A.Ş.', 50 * _gib, (31.9 * _gib).round(), sonGirisDk: 12, gun: 410, sinir: 500),
  _kutu('m-6', 'can.ozturk@musteri-a.com', 'Can Öztürk', 'd-2', 'o-2', 'Müşteri A Lojistik', 25 * _gib, (0.3 * _gib).round(), sonGirisDk: null, gun: 0),
  _kutu('m-7', 'elif.sahin@musteri-a.com', 'Elif Şahin', 'd-2', 'o-2', 'Müşteri A Lojistik', 10 * _gib, (4.1 * _gib).round(), sonGirisDk: 52, gun: 220),
  _kutu(
    'm-8',
    'destek@musteri-a.com',
    'Destek Ekibi',
    'd-2',
    'o-2',
    'Müşteri A Lojistik',
    50 * _gib,
    (17.5 * _gib).round(),
    sonGirisDk: 2,
    gun: 226,
    sinir: 1000,
  ),
  _kutu(
    'm-9',
    'burak.celik@musteri-a.com',
    'Burak Çelik',
    'd-2',
    'o-2',
    'Müşteri A Lojistik',
    10 * _gib,
    (2.2 * _gib).round(),
    sonGirisDk: 43200,
    gun: 200,
    durum: 'suspended',
  ),
  _kutu(
    'm-10',
    'derya.aksoy@musteri-b.com.tr',
    'Derya Aksoy',
    'd-3',
    'o-3',
    'Müşteri B Danışmanlık',
    10 * _gib,
    (1.7 * _gib).round(),
    sonGirisDk: 310,
    gun: 58,
  ),
];

Map<String, dynamic> _kutu(
  String id,
  String adres,
  String ad,
  String alanId,
  String orgId,
  String orgAdi,
  int kota,
  int kullanilan, {
  required int? sonGirisDk,
  required int gun,
  int sinir = 200,
  String durum = 'active',
}) => {
  'id': id,
  'address': adres,
  'address_unicode': adres,
  'display_name': ad,
  'domain_id': alanId,
  'domain_name': adres.split('@').last,
  'domain_unicode': adres.split('@').last,
  'organization_id': orgId,
  'organization_name': orgAdi,
  'quota_bytes': kota,
  'used_bytes': kullanilan,
  'send_limit_per_hour': sinir,
  'status': durum,
  'last_login_at': sonGirisDk == null ? null : _once(dk: sonGirisDk),
  'created_at': _once(gun: gun, saat: 3),
};

/// GET /threat/summary → {week, today} tür bazında sayılar.
const _tehditOzeti = <String, dynamic>{
  'week': {'dmarc': 142, 'spoof': 38, 'impersonation': 11, 'lookalike': 7, 'link': 64, 'reputation': 221, 'qr': 3, 'sandbox': 19},
  'today': {'dmarc': 23, 'spoof': 6, 'impersonation': 2, 'lookalike': 1, 'link': 9, 'reputation': 31, 'qr': 0, 'sandbox': 4},
};

/// GET /threat/detections → items (Tespit)
List<Map<String, dynamic>> _tespitler() => [
  {
    'id': 7731,
    'at': _once(dk: 6),
    'queue_id': 'Q8K2P1ZX',
    'organization_id': 'o-1',
    'organization_name': 'Örnek Firma A.Ş.',
    'kind': 'impersonation',
    'rule': 'vip_display_name',
    'score': 6.5,
    'action': 'junk',
    'detail': 'Görünen ad "Elif Kaya" korunan kişiyle eşleşiyor, gönderen alanı dış (odeme-bildirim.example).',
    'banner': 'Bu ileti yöneticinizin adını kullanıyor ama kurum dışından geldi.',
    'mail_from': 'bounce@odeme-bildirim.example',
    'header_from': 'Elif Kaya <elif.kaya@odeme-bildirim.example>',
    'remote_ip': '203.0.113.77',
  },
  {
    'id': 7730,
    'at': _once(dk: 19),
    'queue_id': 'Q8K2P0RM',
    'organization_id': 'o-2',
    'organization_name': 'Müşteri A Lojistik',
    'kind': 'lookalike',
    'rule': 'homoglyph_domain',
    'score': 7.0,
    'action': 'reject',
    'detail': 'Gönderen alanı "must3ri-a.com" korunan alan adı musteri-a.com\'a benziyor (1 karakter farkı).',
    'banner': '',
    'mail_from': 'muhasebe@must3ri-a.com',
    'header_from': 'Muhasebe <muhasebe@must3ri-a.com>',
    'remote_ip': '203.0.113.154',
  },
  {
    'id': 7728,
    'at': _once(dk: 34),
    'queue_id': 'Q8K2NX4A',
    'organization_id': 'o-1',
    'organization_name': 'Örnek Firma A.Ş.',
    'kind': 'dmarc',
    'rule': 'dmarc_fail_reject',
    'score': 8.0,
    'action': 'reject',
    'detail': 'SPF ve DKIM başarısız; gönderen alanının DMARC politikası p=reject.',
    'banner': '',
    'mail_from': 'noreply@kargo-takip.example',
    'header_from': 'Kargo Takip <noreply@kargo-takip.example>',
    'remote_ip': '198.51.100.203',
  },
  {
    'id': 7725,
    'at': _once(saat: 1, dk: 2),
    'queue_id': 'Q8K2MV7B',
    'organization_id': 'o-3',
    'organization_name': 'Müşteri B Danışmanlık',
    'kind': 'link',
    'rule': 'url_shortener_redirect',
    'score': 4.5,
    'action': 'junk',
    'detail': 'Kısaltılmış bağlantı 3 yönlendirmeden sonra yeni kayıtlı (4 günlük) bir alan adına gidiyor.',
    'banner': 'Bu iletideki bağlantılar şüpheli; tıklamadan önce doğrulayın.',
    'mail_from': 'kampanya@firsat-bulten.example',
    'header_from': 'Fırsat Bülteni <kampanya@firsat-bulten.example>',
    'remote_ip': '203.0.113.42',
  },
  {
    'id': 7721,
    'at': _once(saat: 1, dk: 48),
    'queue_id': 'Q8K2LQ9C',
    'organization_id': 'o-1',
    'organization_name': 'Örnek Firma A.Ş.',
    'kind': 'spoof',
    'rule': 'envelope_header_mismatch',
    'score': 5.5,
    'action': 'junk',
    'detail': 'From başlığı kendi alan adımız (ornek-firma.com) ama ileti dış bir sunucudan geldi ve kimlik doğrulaması yok.',
    'banner': 'Bu ileti kurumunuz adına ama dışarıdan gönderildi.',
    'mail_from': 'x9@mail-relay.example',
    'header_from': 'IT Destek <it@ornek-firma.com>',
    'remote_ip': '198.51.100.88',
  },
  {
    'id': 7716,
    'at': _once(saat: 2, dk: 31),
    'queue_id': 'Q8K2K3TD',
    'organization_id': 'o-2',
    'organization_name': 'Müşteri A Lojistik',
    'kind': 'reputation',
    'rule': 'asn_bad_ratio',
    'score': 3.5,
    'action': 'junk',
    'detail': 'Gönderen ASN\'nin son 7 günde spam oranı %71.',
    'banner': '',
    'mail_from': 'info@toplu-posta.example',
    'header_from': 'info@toplu-posta.example',
    'remote_ip': '203.0.113.201',
  },
  {
    'id': 7709,
    'at': _once(saat: 3, dk: 15),
    'queue_id': 'Q8K2J8WE',
    'organization_id': 'o-1',
    'organization_name': 'Örnek Firma A.Ş.',
    'kind': 'sandbox',
    'rule': 'office_macro_autoopen',
    'score': 9.0,
    'action': 'reject',
    'detail': 'Ek "Fatura_2026-11.xlsm" AutoOpen makrosu ve dış şablon bağlantısı içeriyor.',
    'banner': '',
    'mail_from': 'fatura@tedarikci-portal.example',
    'header_from': 'Tedarikçi Portal <fatura@tedarikci-portal.example>',
    'remote_ip': '198.51.100.140',
  },
  {
    'id': 7702,
    'at': _once(saat: 4, dk: 2),
    'queue_id': 'Q8K2H1NF',
    'organization_id': 'o-3',
    'organization_name': 'Müşteri B Danışmanlık',
    'kind': 'qr',
    'rule': 'qr_phishing_url',
    'score': 6.0,
    'action': 'junk',
    'detail': 'Gömülü QR kod, oturum açma sayfasını taklit eden bir adrese gidiyor.',
    'banner': 'İletideki QR kodu taratmayın.',
    'mail_from': 'guvenlik@hesap-dogrulama.example',
    'header_from': 'Hesap Güvenliği <guvenlik@hesap-dogrulama.example>',
    'remote_ip': '203.0.113.99',
  },
];

/// GET /attachment-reports → items (EkRaporu)
List<Map<String, dynamic>> _ekRaporlari() => [
  {
    'id': 512,
    'at': _once(saat: 3, dk: 15),
    'queue_id': 'Q8K2J8WE',
    'organization_name': 'Örnek Firma A.Ş.',
    'filename': 'Fatura_2026-11.xlsm',
    'content_type': 'application/vnd.ms-excel.sheet.macroEnabled.12',
    'size_bytes': 184320,
    'sha256': '9f2c6a1e4b7d8c3f5a0e2d1b6c9f8a7e3d2c1b0a9f8e7d6c5b4a3f2e1d0c9b8a',
    'declared_type': 'xlsm',
    'detected_type': 'xlsm',
    'score': 9.0,
    'verdict': 'malicious',
    'findings': [
      {'rule': 'office_macro_autoopen', 'score': 6.0, 'detail': 'AutoOpen makrosu bulundu.'},
      {'rule': 'office_remote_template', 'score': 3.0, 'detail': 'Dış şablon bağlantısı (http).'},
    ],
    'qr_urls': <String>[],
    'action': 'rejected',
  },
  {
    'id': 509,
    'at': _once(saat: 6, dk: 40),
    'queue_id': 'Q8K2F2LA',
    'organization_name': 'Müşteri A Lojistik',
    'filename': 'Sozlesme.pdf',
    'content_type': 'application/pdf',
    'size_bytes': 921600,
    'sha256': '1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d5e6f708192a3b4c5d6e7f809',
    'declared_type': 'pdf',
    'detected_type': 'pdf',
    'score': 3.5,
    'verdict': 'suspicious',
    'findings': [
      {'rule': 'pdf_openaction_js', 'score': 3.5, 'detail': 'Açılışta çalışan JavaScript eylemi.'},
    ],
    'qr_urls': <String>[],
    'action': 'quarantined',
  },
  {
    'id': 503,
    'at': _once(gun: 1, saat: 1),
    'queue_id': 'Q8K1ZZ0Q',
    'organization_name': 'Müşteri B Danışmanlık',
    'filename': 'odeme.html',
    'content_type': 'text/html',
    'size_bytes': 48210,
    'sha256': 'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789',
    'declared_type': 'html',
    'detected_type': 'html',
    'score': 5.0,
    'verdict': 'suspicious',
    'findings': [
      {'rule': 'html_smuggling_blob', 'score': 5.0, 'detail': 'Base64 gömülü ikili ve indirme tetikleyici.'},
    ],
    'qr_urls': <String>[],
    'action': 'quarantined',
  },
];

/// GET /clicks → items (Tiklama)
List<Map<String, dynamic>> _tiklamalar() => [
  {
    'id': 3301,
    'at': _once(dk: 27),
    'organization_name': 'Müşteri B Danışmanlık',
    'address': 'derya.aksoy@musteri-b.com.tr',
    'host': 'kisa-link.example',
    'url_masked': 'https://kisa-link.example/x7****',
    'verdict': 'suspicious',
    'reasons': ['yeni alan adı', 'yönlendirme zinciri'],
    'proceeded': false,
  },
  {
    'id': 3298,
    'at': _once(saat: 2, dk: 10),
    'organization_name': 'Örnek Firma A.Ş.',
    'address': 'mehmet.yildiz@ornek-firma.com',
    'host': 'hesap-dogrulama.example',
    'url_masked': 'https://hesap-dogrulama.example/login?u=****',
    'verdict': 'blocked',
    'reasons': ['oltalama listesi'],
    'proceeded': false,
  },
  {
    'id': 3290,
    'at': _once(saat: 5, dk: 3),
    'organization_name': 'Örnek Firma A.Ş.',
    'address': 'ayse.demir@ornek-firma.com',
    'host': 'docs.ornek-firma.com',
    'url_masked': 'https://docs.ornek-firma.com/paylasim/****',
    'verdict': 'clean',
    'reasons': <String>[],
    'proceeded': true,
  },
];

/// GET /monitor/issues → {domains, platform, settings, last_run}
Map<String, dynamic> _izleme() => {
  'settings': {'enabled': true, 'interval_minutes': 30, 'dbl_enabled': false},
  'last_run': {'started_at': _once(dk: 18), 'finished_at': _once(dk: 16)},
  'platform': [
    _denetim('tls', 'Platform TLS sertifikası', 'ok', 'mail.ornek-posta.net · 71 gün geçerli', dk: 18),
    _denetim('rbl', 'Gönderim IP kara liste', 'ok', '203.0.113.10, 203.0.113.11, 198.51.100.20 hiçbir listede değil', dk: 18),
    _denetim('port25', 'Giden 25 numaralı port', 'ok', 'Dış SMTP bağlantısı 180 ms\'de kuruldu', dk: 18),
  ],
  'domains': [
    _izlemeAlani('d-2', 'musteri-a.com', 'hosting', 'Müşteri A Lojistik', 'fail', 2, [
      _denetim('mx', 'MX kayıtları', 'ok', 'mx1.ornek-posta.net (10), mx2.ornek-posta.net (20)', dk: 18),
      _denetim(
        'spf',
        'SPF',
        'fail',
        'Alan adında 2 SPF (v=spf1) TXT kaydı var.',
        dk: 18,
        degisimDk: 2880,
        neden: 'Birden çok SPF kaydı RFC 7208\'e göre kalıcı hata (permerror) sayılır; alıcılar SPF\'yi başarısız kabul eder.',
        cozum: 'Eski sağlayıcıdan kalan "v=spf1 include:eski-posta.example ~all" kaydını silin; yalnızca "v=spf1 include:_spf.ornek-posta.net -all" kalsın.',
      ),
      _denetim(
        'dkim',
        'DKIM',
        'warn',
        'Seçici bm2026 için TXT kaydı bulunamadı.',
        dk: 18,
        degisimDk: 2880,
        neden: 'DKIM imzası doğrulanamıyor; DMARC yalnızca SPF\'ye dayanıyor.',
        cozum: 'bm2026._domainkey.musteri-a.com için panelde gösterilen TXT kaydını DNS\'e ekleyin.',
      ),
      _denetim('dmarc', 'DMARC', 'ok', 'v=DMARC1; p=quarantine; rua=mailto:dmarc@musteri-a.com', dk: 18),
      _denetim('dbl', 'Alan adı kara listesi', 'ok', 'Listede değil', dk: 18),
    ]),
    _izlemeAlani('d-3', 'musteri-b.com.tr', 'hosting', 'Müşteri B Danışmanlık', 'warn', 1, [
      _denetim('mx', 'MX kayıtları', 'ok', 'mx1.ornek-posta.net (10), mx2.ornek-posta.net (20)', dk: 18),
      _denetim('spf', 'SPF', 'ok', 'v=spf1 include:_spf.ornek-posta.net -all', dk: 18),
      _denetim('dkim', 'DKIM', 'ok', 'Seçici bm2026 yayında (2048 bit)', dk: 18),
      _denetim(
        'dmarc',
        'DMARC',
        'warn',
        'v=DMARC1; p=none',
        dk: 18,
        degisimDk: 86400,
        neden: 'p=none yalnızca raporlar; alan adınız adına gönderilen sahte postalar engellenmez.',
        cozum: 'Raporlar temizse politikayı p=quarantine, ardından p=reject yapın.',
      ),
      _denetim('dbl', 'Alan adı kara listesi', 'ok', 'Listede değil', dk: 18),
    ]),
    _izlemeAlani('d-5', 'gateway-musteri.net', 'gateway', 'Müşteri A Lojistik', 'warn', 1, [
      _denetim('mx', 'MX kayıtları', 'ok', 'gw1.ornek-posta.net (10)', dk: 18),
      _denetim(
        'gateway',
        'Gateway hedefi',
        'warn',
        'mail.gateway-musteri.net:25 · STARTTLS tamam · sertifika 9 gün sonra bitiyor',
        dk: 18,
        degisimDk: 300,
        neden: 'Hedef sunucunun TLS sertifikası yakında sona erecek; süresi dolunca iletiler ertelenir.',
        cozum: 'Müşterinin posta sunucusundaki sertifikayı yenileyin.',
      ),
      _denetim('spf', 'SPF', 'ok', 'v=spf1 include:_spf.ornek-posta.net -all', dk: 18),
      _denetim('dmarc', 'DMARC', 'ok', 'v=DMARC1; p=reject', dk: 18),
    ]),
    _izlemeAlani('d-1', 'ornek-firma.com', 'hosting', 'Örnek Firma A.Ş.', 'ok', 0, _temizDenetimler()),
    _izlemeAlani('d-4', 'bulten.ornek-firma.com', 'hosting', 'Örnek Firma A.Ş.', 'ok', 0, _temizDenetimler()),
    _izlemeAlani('d-6', 'musteri-c.com', 'hosting', 'Örnek Firma A.Ş.', 'ok', 0, _temizDenetimler()),
  ],
};

List<Map<String, dynamic>> _temizDenetimler() => [
  _denetim('mx', 'MX kayıtları', 'ok', 'mx1.ornek-posta.net (10), mx2.ornek-posta.net (20)', dk: 18),
  _denetim('spf', 'SPF', 'ok', 'v=spf1 include:_spf.ornek-posta.net -all', dk: 18),
  _denetim('dkim', 'DKIM', 'ok', 'Seçici bm2026 yayında (2048 bit)', dk: 18),
  _denetim('dmarc', 'DMARC', 'ok', 'v=DMARC1; p=reject; rua=mailto:dmarc@ornek-posta.net', dk: 18),
  _denetim('dbl', 'Alan adı kara listesi', 'ok', 'Listede değil', dk: 18),
];

Map<String, dynamic> _izlemeAlani(String id, String ad, String kip, String musteri, String enKotu, int sorun, List<Map<String, dynamic>> denetimler) => {
  'id': id,
  'name': ad,
  'mode': kip,
  'status': 'active',
  'organization_name': musteri,
  'worst': enKotu,
  'problems': sorun,
  'checked_at': _once(dk: 18),
  'checks': denetimler,
};

Map<String, dynamic> _denetim(
  String id,
  String etiket,
  String durum,
  String ayrinti, {
  required int dk,
  int? degisimDk,
  String neden = '',
  String cozum = '',
}) => {
  'id': id,
  'label': etiket,
  'status': durum,
  'detail': ayrinti,
  'cause': neden,
  'fix': cozum,
  'checked_at': _once(dk: dk),
  'changed_at': _once(dk: degisimDk ?? dk),
};

/// GET /deliverability/bounces?range= → geri dönme analizi.
Map<String, dynamic> _geriDonmeler(String donem) {
  final kat = donem == '24h' ? .18 : (donem == '30d' ? 4.1 : 1.0);
  int n(int v) => math.max(0, (v * kat).round());
  final siniflar = [
    {
      'key': 'unknown_user',
      'label': 'Bilinmeyen alıcı',
      'count': n(142),
      'hard': n(142),
      'soft': 0,
      'domains': 38,
      'top_domain': 'gmail.com',
      'owner': 'sender',
      'explain': 'Alıcı adresi uzak sunucuda yok: yazım hatası ya da kapatılmış hesap.',
      'fix': 'Listeyi temizleyin; aynı adrese tekrar göndermeyin (bastırma listesine düşer).',
    },
    {
      'key': 'mailbox_full',
      'label': 'Posta kutusu dolu',
      'count': n(37),
      'hard': 0,
      'soft': n(37),
      'domains': 21,
      'top_domain': 'hotmail.com',
      'owner': 'recipient',
      'explain': 'Alıcının kotası dolu; sunucu geçici olarak kabul etmiyor.',
      'fix': 'Kuyruk otomatik yeniden dener; 3 gün sonra kalıcı hataya döner.',
    },
    {
      'key': 'blocked_spam',
      'label': 'Spam olarak engellendi',
      'count': n(21),
      'hard': n(16),
      'soft': n(5),
      'domains': 6,
      'top_domain': 'outlook.com',
      'owner': 'admin',
      'explain': 'Uzak sunucu içeriği ya da gönderen IP itibarını spam saydı.',
      'fix': 'İtibar sayfasında IP durumunu kontrol edin; toplu gönderimlerde List-Unsubscribe kullanın.',
    },
    {
      'key': 'greylist',
      'label': 'Greylisting',
      'count': n(64),
      'hard': 0,
      'soft': n(64),
      'domains': 29,
      'top_domain': 'yandex.com',
      'owner': 'none',
      'explain': 'İlk denemede geçici ret; ikinci denemede kabul edilir.',
      'fix': 'İşlem gerekmez.',
    },
    {
      'key': 'dns',
      'label': 'DNS hatası',
      'count': n(9),
      'hard': n(6),
      'soft': n(3),
      'domains': 7,
      'top_domain': null,
      'owner': 'recipient',
      'explain': 'Alıcı alan adının MX kaydı çözülemedi.',
      'fix': 'Alan adı yazımını kontrol edin.',
    },
    {
      'key': 'tls',
      'label': 'TLS',
      'count': n(4),
      'hard': 0,
      'soft': n(4),
      'domains': 2,
      'top_domain': null,
      'owner': 'recipient',
      'explain': 'Uzak sunucuyla TLS el sıkışması başarısız (eski protokol).',
      'fix': 'Kuyruk şifresiz yeniden dener (MTA-STS zorunlu değilse).',
    },
    {
      'key': 'policy_dmarc',
      'label': 'DMARC politikası',
      'count': n(3),
      'hard': n(3),
      'soft': 0,
      'domains': 2,
      'top_domain': 'gmail.com',
      'owner': 'admin',
      'explain': 'Gönderen alan adının DMARC doğrulaması başarısız.',
      'fix': 'Teslimat Sorunları\'nda SPF/DKIM denetimlerini düzeltin.',
    },
  ];
  var toplam = 0, kalici = 0, gecici = 0;
  for (final c in siniflar) {
    toplam += c['count'] as int;
    kalici += c['hard'] as int;
    gecici += c['soft'] as int;
  }
  final dilimSayisi = donem == '30d' ? 30 : (donem == '24h' ? 24 : 28);
  final adim = donem == '30d' ? const Duration(days: 1) : (donem == '24h' ? const Duration(hours: 1) : const Duration(hours: 6));
  final simdi = DateTime.now().toUtc();
  final egilim = <Map<String, dynamic>>[];
  for (var i = dilimSayisi - 1; i >= 0; i--) {
    final t = simdi.subtract(adim * i);
    final k = 1 + .35 * math.sin(i * 1.3) + .2 * math.cos(i * .7);
    final sayilar = {
      'unknown_user': math.max(0, (siniflar[0]['count'] as int) * k / dilimSayisi).round(),
      'mailbox_full': math.max(0, (siniflar[1]['count'] as int) * k / dilimSayisi).round(),
      'greylist': math.max(0, (siniflar[3]['count'] as int) * (2 - k) / dilimSayisi).round(),
      'blocked_spam': i % 4 == 0 ? math.max(1, (siniflar[2]['count'] as int) ~/ (dilimSayisi / 3)) : 0,
    };
    egilim.add({'at': t.toIso8601String(), 'total': sayilar.values.fold(0, (a, b) => a + b), 'counts': sayilar});
  }
  return {
    'range': donem,
    'total': toplam,
    'hard': kalici,
    'soft': gecici,
    'categories': siniflar,
    'trend': egilim,
    'domains': [
      {
        'domain': 'gmail.com',
        'provider': 'Google',
        'total': n(96),
        'hard': n(71),
        'counts': {'unknown_user': n(68), 'greylist': n(22), 'policy_dmarc': n(3), 'blocked_spam': n(3)},
      },
      {
        'domain': 'hotmail.com',
        'provider': 'Microsoft',
        'total': n(44),
        'hard': n(19),
        'counts': {'mailbox_full': n(21), 'unknown_user': n(19), 'blocked_spam': n(4)},
      },
      {
        'domain': 'outlook.com',
        'provider': 'Microsoft',
        'total': n(31),
        'hard': n(17),
        'counts': {'blocked_spam': n(12), 'unknown_user': n(15), 'greylist': n(4)},
      },
      {
        'domain': 'yandex.com',
        'provider': 'Yandex',
        'total': n(27),
        'hard': n(6),
        'counts': {'greylist': n(21), 'unknown_user': n(6)},
      },
      {
        'domain': 'musteri-x.example',
        'provider': null,
        'total': n(18),
        'hard': n(12),
        'counts': {'unknown_user': n(12), 'tls': n(4), 'dns': n(2)},
      },
      {
        'domain': 'yahoo.com',
        'provider': 'Yahoo',
        'total': n(14),
        'hard': n(9),
        'counts': {'unknown_user': n(9), 'mailbox_full': n(5)},
      },
    ],
    'responses': [
      {'count': n(61), 'category': 'unknown_user', 'code': '550 5.1.1', 'text': 'The email account that you tried to reach does not exist. (a***@gmail.com)'},
      {'count': n(43), 'category': 'greylist', 'code': '451 4.7.1', 'text': 'Greylisted, please try again in 300 seconds'},
      {
        'count': n(29),
        'category': 'mailbox_full',
        'code': '452 4.2.2',
        'text': 'The recipient\'s mailbox is full and can\'t accept messages now. (m***@hotmail.com)',
      },
      {'count': n(16), 'category': 'unknown_user', 'code': '550 5.5.0', 'text': 'Requested action not taken: mailbox unavailable (k***@outlook.com)'},
      {'count': n(12), 'category': 'blocked_spam', 'code': '550 5.7.1', 'text': 'Message rejected due to content restrictions'},
      {'count': n(4), 'category': 'tls', 'code': '454 4.7.0', 'text': 'TLS handshake failed: protocol version'},
      {
        'count': n(3),
        'category': 'policy_dmarc',
        'code': '550 5.7.26',
        'text': 'Unauthenticated email from ornek-firma.com is not accepted due to domain\'s DMARC policy',
      },
    ],
  };
}

/// Platform Ayarları (demo): GET /settings, /activesync/settings, /settings/limits — üçü farklı gövde döner (aynı gövde
/// kartların ValueKey'lerini çakıştırıyordu).
const _platformAyarlari = {
  'can_edit': true,
  'spam': {'enabled': true, 'junk_threshold': 5.0, 'reject_threshold': 15.0},
  'system': {
    'smtp_hostname': 'mx1.ornek-posta.net',
    'smtp_addr': '0.0.0.0:25',
    'submission_addr': '0.0.0.0:587',
    'public_ips': ['203.0.113.10', '203.0.113.11'],
    'outbound_mode': 'direct',
    'max_message_bytes': 52428800,
    'event_retention_days': 90,
    'cookie_secure': true,
  },
};
const _easAyarlari = {
  'enabled': true,
  'max_devices': 5,
  'url': 'https://posta.ornek-firma.com/Microsoft-Server-ActiveSync',
  'path': '/Microsoft-Server-ActiveSync',
  'license_note': '',
  'can_edit': true,
};
const _boyutLimitleri = {
  'limits': {'max_message_bytes': 52428800, 'max_attachment_bytes': 26214400, 'max_signature_bytes': 262144, 'max_avatar_bytes': 524288},
  'bounds': {
    'max_message_bytes': [1048576, 157286400],
    'max_attachment_bytes': [1048576, 104857600],
    'max_signature_bytes': [10240, 2097152],
    'max_avatar_bytes': [10240, 4194304],
  },
  'smtp_hard_max_bytes': 157286400,
};
