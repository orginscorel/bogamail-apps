// Vitrin kipi: mağaza ekran görüntüleri için ağa çıkmayan, anonim örnek verili istemci.
// Derleme: --dart-define=VITRIN=true ; açılış ekranı: VITRIN_EKRAN ortam değişkeni, Documents/vitrin-ekran.txt
// ya da --dart-define=VITRIN_EKRAN. Ekranlar: gelen · okuma · yazma · takvim · gorevler · sohbet · birlesik.
import 'dart:io';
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
const demoParola = 'BogaMail-Demo-2026';

/// Kök yakalama sınırı (masaüstü). Pencere 1440×900'den küçükse içerik [vitrinSarmal] ile ölçeklenir ve
/// [vitrinIcAnahtar] 1440×900 mantıksal içeriği taşır.
final vitrinAnahtar = GlobalKey();
final vitrinIcAnahtar = GlobalKey();

Future<String> vitrinEkranOku() async {
  final env = Platform.environment['VITRIN_EKRAN'];
  if (env != null && env.isNotEmpty) return env;
  try {
    final d = await getApplicationDocumentsDirectory();
    final f = File('${d.path}/vitrin-ekran.txt');
    if (await f.exists()) {
      final s = (await f.readAsString()).trim();
      if (s.isNotEmpty) return s;
    }
  } catch (_) {}
  try {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('vitrin_ekran');
    if (s != null && s.isNotEmpty) return s;
  } catch (_) {}
  return const String.fromEnvironment('VITRIN_EKRAN', defaultValue: 'gelen');
}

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

// 1×1 saydam PNG (ek indirme vb.)
final Uint8List _bosPng = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0x0D, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 0x1F, 0x15, 0xC4, 0x89, //
  0,
  0,
  0,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0,
  1,
  0,
  0,
  5,
  0,
  1,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0,
  0,
  0,
  0,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82, //
]);

/// Ağ yerine sabit yanıtlar döndüren istemci. Tüm adlar, adresler ve içerik uydurmadır.
class VitrinApi extends BogaApi {
  VitrinApi() : super(uygulama: 'posta', csrfCerezi: 'bm_mail_csrf') {
    surum = '1.7.3';
  }

  @override
  Future<void> baslat() async {}
  @override
  Future<bool> oturumVar() async => true;
  @override
  Future<void> sunucuAyarla(String url) async {}
  @override
  Future<void> cerezleriTemizle() async {}
  @override
  Future<dynamic> get(String yol, {Map<String, dynamic>? q}) async => _yanit(yol, q ?? const {});
  @override
  Future<dynamic> post(String yol, [Object? govde]) async => _yanit(yol, const {}, yazma: true, govde: govde);
  @override
  Future<dynamic> put(String yol, [Object? govde]) async => _yanit(yol, const {}, yazma: true, govde: govde);
  @override
  Future<dynamic> patch(String yol, [Object? govde]) async => _yanit(yol, const {}, yazma: true, govde: govde);
  @override
  Future<dynamic> delete(String yol, {Object? govde, Map<String, dynamic>? q}) async => {'ok': true};
  @override
  Future<Uint8List> indir(String yol, {Map<String, dynamic>? q, void Function(int, int)? ilerleme}) async => _bosPng;

  // ---- örnek veri
  static final _now = DateTime.now();
  static String _t(Duration geri) => _now.subtract(geri).toUtc().toIso8601String();
  static String _ileri(Duration ileri) => _now.add(ileri).toUtc().toIso8601String();
  static DateTime _gunBas(int gunFarki) => DateTime(_now.year, _now.month, _now.day).add(Duration(days: gunFarki));
  static String _saat(int gunFarki, int saat, [int dk = 0]) => _gunBas(gunFarki).add(Duration(hours: saat, minutes: dk)).toUtc().toIso8601String();

  static const _ben = {'mailbox_id': 'mb-1', 'address': 'elif@ornek-firma.com', 'display_name': 'Elif Kaya'};
  static const _hesaplar = [
    {'id': 'mb-1', 'address': 'elif@ornek-firma.com', 'display_name': 'Elif Kaya', 'active': true, 'unread': 4, 'color': 'blue'},
    {'id': 'mb-2', 'address': 'destek@ornek-firma.com', 'display_name': 'Destek', 'active': false, 'unread': 7, 'color': 'green'},
  ];
  static const _klasorler = [
    {'id': 'f-inbox', 'name': 'INBOX', 'role': 'inbox', 'total': 1284, 'unseen': 4},
    {'id': 'f-snoozed', 'name': 'Snoozed', 'role': 'snoozed', 'total': 2, 'unseen': 0},
    {'id': 'f-drafts', 'name': 'Drafts', 'role': 'drafts', 'total': 3, 'unseen': 0},
    {'id': 'f-sent', 'name': 'Sent', 'role': 'sent', 'total': 912, 'unseen': 0},
    {'id': 'f-archive', 'name': 'Archive', 'role': 'archive', 'total': 3410, 'unseen': 0},
    {'id': 'f-templates', 'name': 'Templates', 'role': 'templates', 'total': 4, 'unseen': 0},
    {'id': 'f-junk', 'name': 'Junk', 'role': 'junk', 'total': 17, 'unseen': 0},
    {'id': 'f-trash', 'name': 'Trash', 'role': 'trash', 'total': 38, 'unseen': 0},
    {'id': 'f-projeler', 'name': 'Projeler', 'role': null, 'total': 126, 'unseen': 1},
    {'id': 'f-faturalar', 'name': 'Faturalar', 'role': null, 'total': 88, 'unseen': 0},
  ];
  static const _etiketler = [
    {'id': 'l-1', 'name': 'Müşteri', 'color': 'blue', 'total': 240, 'unseen': 2},
    {'id': 'l-2', 'name': 'Acil', 'color': 'red', 'total': 12, 'unseen': 1},
    {'id': 'l-3', 'name': 'Finans', 'color': 'green', 'total': 64, 'unseen': 0},
  ];

  static Map<String, dynamic> _ileti(
    String id,
    String kimden,
    String konu,
    String onizleme,
    Duration once, {
    bool okundu = true,
    bool yildiz = false,
    bool ek = false,
    bool onemli = false,
    List<String> etiket = const [],
    String klasor = 'f-inbox',
    String rol = 'inbox',
    bool yanit = false,
  }) => {
    'id': id,
    'folder_id': klasor,
    'folder_role': rol,
    'subject': konu,
    'from': kimden,
    'to': 'Elif Kaya <elif@ornek-firma.com>',
    'date': _t(once),
    'size': 24680,
    'seen': okundu,
    'flagged': yildiz,
    'important': onemli,
    'answered': yanit,
    'forwarded': false,
    'preview': onizleme,
    'has_attachments': ek,
    'labels': etiket,
    'snoozed_until': null,
    'followup': false,
  };

  static final _gelen = <Map<String, dynamic>>[
    _ileti(
      'm-1',
      'Ayşe Demir <ayse.demir@musteri-a.com>',
      'DNS kaydı güncellemesi hakkında',
      'Merhaba Elif Hanım, A kaydını yeni sunucuya yönlendirdik; yayılma süresini teyit eder misiniz? Ek olarak mevcut ayarları gönderiyorum.',
      const Duration(minutes: 12),
      okundu: false,
      ek: true,
      etiket: ['l-1', 'l-2'],
    ),
    _ileti(
      'm-2',
      'Mehmet Yıldız <mehmet@ornek.com.tr>',
      'Kasım ayı faturası ve dekont',
      'Ödeme dekontunu ekte iletiyorum, faturayı e-Arşiv olarak gönderebilir misiniz?',
      const Duration(minutes: 48),
      okundu: false,
      ek: true,
      etiket: ['l-3'],
    ),
    _ileti(
      'm-3',
      'Zeynep Arslan <zeynep.arslan@ornek-firma.com>',
      'Pazartesi sprint planlaması',
      'Ajandayı güncelledim: 10:00 planlama, 11:30 tasarım incelemesi. Takvim davetini kabul eder misiniz?',
      const Duration(hours: 2),
      okundu: false,
    ),
    _ileti(
      'm-4',
      'Bogahost Faturalama <faturalama@bogahost.com>',
      'Hizmet yenileme hatırlatması',
      'Cloud sunucunuzun yenileme tarihi yaklaşıyor. Otomatik ödeme açık olduğu için işlem yapmanız gerekmez.',
      const Duration(hours: 3, minutes: 20),
      onemli: true,
    ),
    _ileti(
      'm-5',
      'Can Öztürk <can@musteri-a.com>',
      'Re: Teklif revizyonu',
      'Revize teklif için teşekkürler, yönetim onayından sonra sipariş formunu ileteceğim.',
      const Duration(hours: 5),
      yildiz: true,
      yanit: true,
      etiket: ['l-1'],
    ),
    _ileti(
      'm-6',
      'Elif Şahin <elif.sahin@ornek-firma.com>',
      'Toplantı notları — 26 Kasım',
      'Notları ve aksiyon maddelerini paylaşıyorum. Görevleri Görevler bölümüne de ekledim.',
      const Duration(hours: 7),
      okundu: false,
      ek: true,
    ),
    _ileti(
      'm-7',
      'Muhasebe <muhasebe@ornek-firma.com>',
      'Masraf formları son gün',
      'Kasım masraf formlarını Cuma 17:00\'ye kadar iletmeyi unutmayın.',
      const Duration(days: 1, hours: 1),
    ),
    _ileti(
      'm-8',
      'GitHub <noreply@github.com>',
      '[ornek-firma/web] Pull request #482 birleştirildi',
      'Ödeme sayfası yeniden tasarımı ana dala alındı.',
      const Duration(days: 1, hours: 4),
    ),
    _ileti(
      'm-9',
      'Selin Koç <selin.koc@ornek-firma.com>',
      'Ofis etkinliği: Perşembe öğle yemeği',
      'Katılım için takvim davetine yanıt vermeniz yeterli.',
      const Duration(days: 1, hours: 9),
    ),
    _ileti(
      'm-10',
      'Murat Aydın <murat@musteri-b.net>',
      'SSL sertifikası yenilendi',
      'Sertifika yenilemesi tamamlandı; tarayıcı uyarısı kalmadı, teşekkürler.',
      const Duration(days: 2, hours: 2),
      yildiz: true,
    ),
    _ileti(
      'm-11',
      'Ayşe Demir <ayse.demir@musteri-a.com>',
      'Alan adı transferi',
      'Transfer kodunu aldık, işlemi sizin tarafınızdan başlatabilir misiniz?',
      const Duration(days: 2, hours: 6),
      etiket: ['l-1'],
    ),
    _ileti(
      'm-12',
      'Destek <destek@ornek-firma.com>',
      'Haftalık özet: 23 çözülen talep',
      'Bu hafta 23 talep çözüldü, ortalama ilk yanıt 14 dakika.',
      const Duration(days: 3),
    ),
  ];

  static const _govdeHtml = '''
<p>Merhaba Elif Hanım,</p>
<p>A kaydını yeni sunucuya (<b>185.0.0.10</b>) yönlendirdik. Değişikliğin yayılma süresini teyit eder misiniz? Müşteri panelinde süre 15-30 dakika olarak görünüyor ama bazı bölgelerde eski IP hâlâ dönüyor.</p>
<p>Ek olarak mevcut DNS ayarlarının dışa aktarımını ve SSL için hazırladığımız doğrulama kaydını gönderiyorum. Sertifika yenilemesi için başka bir şey gerekirse haber verin.</p>
<ul><li>A kaydı: @ → 185.0.0.10</li><li>CNAME: www → @</li><li>TXT: _acme-challenge → (ekte)</li></ul>
<p>Teşekkürler,<br><b>Ayşe Demir</b><br>Sistem Yöneticisi · Müşteri A</p>''';

  static List<Map<String, dynamic>> _ekler() => const [
    {'index': 1, 'filename': 'dns-ayarlari.pdf', 'content_type': 'application/pdf', 'size': 184320, 'inline': false, 'content_id': ''},
    {'index': 2, 'filename': 'panel-ekran-goruntusu.png', 'content_type': 'image/png', 'size': 96512, 'inline': false, 'content_id': ''},
  ];

  static Map<String, dynamic> _detay(String id) {
    final o = _gelen.firstWhere((m) => m['id'] == id, orElse: () => _gelen.first);
    final kimden = '${o['from']}';
    final ad = kimden.contains('<') ? kimden.substring(0, kimden.indexOf('<')).trim() : kimden;
    final ep = kimden.contains('<') ? kimden.substring(kimden.indexOf('<') + 1, kimden.indexOf('>')) : kimden;
    final ekVar = o['has_attachments'] == true;
    return {
      'message': {...o, 'attachments': ekVar ? _ekler() : []},
      'view': {
        'subject': o['subject'],
        'from': {'name': ad, 'email': ep},
        'to': [
          {'name': 'Elif Kaya', 'email': 'elif@ornek-firma.com'},
        ],
        'cc': [],
        'date': o['date'],
        'message_id': '<$id@ornek-firma.com>',
        'reply_to': null,
        'html': id == 'm-1' ? _govdeHtml : '<p>${o['preview']}</p><p>Saygılarımla,<br>$ad</p>',
        'text': '${o['preview']}',
        'truncated': false,
        'attachments': ekVar ? _ekler() : [],
      },
      'attachments': ekVar ? _ekler() : [],
      'threats': [],
      'spam': {'score': 0.1, 'rules': []},
      'auth': {'spf': 'pass', 'dkim': 'pass', 'dmarc': 'pass'},
      'links': {},
    };
  }

  static List<Map<String, dynamic>> _takvimler() => const [
    {'id': 'c-1', 'name': 'İş', 'color': 'blue', 'is_default': true},
    {'id': 'c-2', 'name': 'Ekip', 'color': 'green', 'is_default': false},
    {'id': 'c-3', 'name': 'Kişisel', 'color': 'purple', 'is_default': false},
  ];

  static List<Map<String, dynamic>> _etkinlikler() {
    final hb = _now.weekday - 1; // haftanın pazartesisi
    Map<String, dynamic> e(
      String id,
      String tk,
      String b,
      int gun,
      int s1,
      int d1,
      int s2,
      int d2, {
      String yer = '',
      List<Map<String, String>> kat = const [],
    }) => {
      'id': id,
      'calendar_id': tk,
      'title': b,
      'location': yer,
      'description': '',
      'starts_at': _saat(gun - hb, s1, d1),
      'ends_at': _saat(gun - hb, s2, d2),
      'all_day': false,
      'rrule': '',
      'reminder_minutes': 15,
      'attendees': kat,
      'color': tk == 'c-1' ? 'blue' : (tk == 'c-2' ? 'green' : 'purple'),
      'itip': null,
    };
    return [
      e(
        'e-1',
        'c-2',
        'Sprint planlaması',
        0,
        10,
        0,
        11,
        0,
        yer: 'Toplantı odası 2',
        kat: [
          {'name': 'Zeynep Arslan', 'email': 'zeynep.arslan@ornek-firma.com', 'partstat': 'ACCEPTED'},
        ],
      ),
      e(
        'e-2',
        'c-1',
        'Müşteri A · DNS geçişi görüşmesi',
        1,
        14,
        0,
        14,
        45,
        yer: 'Görüntülü',
        kat: [
          {'name': 'Ayşe Demir', 'email': 'ayse.demir@musteri-a.com', 'partstat': 'ACCEPTED'},
        ],
      ),
      e('e-3', 'c-2', 'Tasarım incelemesi', 2, 11, 30, 12, 30),
      e('e-4', 'c-1', 'Teklif sunumu · Müşteri B', 3, 15, 0, 16, 0, yer: 'Müşteri ofisi'),
      e('e-5', 'c-3', 'Ofis öğle yemeği', 3, 12, 30, 13, 30, yer: 'Kat 3'),
      e('e-6', 'c-1', 'Haftalık değerlendirme', 4, 16, 0, 16, 30),
      e('e-7', 'c-3', 'Spor', 1, 18, 30, 19, 30),
    ];
  }

  static List<Map<String, dynamic>> _gorevler(String durum) {
    const elif = {'id': 'mb-1', 'name': 'Elif Kaya', 'address': 'elif@ornek-firma.com'};
    const zeynep = {'id': 'mb-3', 'name': 'Zeynep Arslan', 'address': 'zeynep.arslan@ornek-firma.com'};
    const can = {'id': 'mb-4', 'name': 'Can Öztürk', 'address': 'can@ornek-firma.com'};
    Map<String, dynamic> g(
      String id,
      String b,
      String not,
      String? bitis,
      String oncelik,
      String st,
      Map<String, String> olusturan,
      Map<String, String>? atanan, {
      int yorum = 0,
      Map<String, String>? ileti,
    }) => {
      'id': id,
      'title': b,
      'notes': not,
      'due_at': bitis,
      'priority': oncelik,
      'status': st,
      'creator': olusturan,
      'assignee': atanan,
      'comments': yorum,
      'created_at': _t(const Duration(days: 2)),
      'updated_at': _t(const Duration(hours: 3)),
      'completed_at': st == 'done' ? _t(const Duration(hours: 1)) : null,
      'can_edit': true,
      'message': ileti,
    };
    final acik = [
      g(
        't-1',
        'DNS yayılmasını teyit et ve Ayşe Hanım\'a yaz',
        'A kaydı 185.0.0.10; farklı bölgelerden dig ile kontrol.',
        _ileri(const Duration(hours: 3)),
        'high',
        'todo',
        elif,
        elif,
        yorum: 2,
        ileti: {'id': 'm-1', 'subject': 'DNS kaydı güncellemesi hakkında', 'from': 'Ayşe Demir <ayse.demir@musteri-a.com>'},
      ),
      g(
        't-2',
        'Kasım faturasını e-Arşiv olarak gönder',
        '',
        _ileri(const Duration(days: 1)),
        'normal',
        'todo',
        elif,
        zeynep,
        ileti: {'id': 'm-2', 'subject': 'Kasım ayı faturası ve dekont', 'from': 'Mehmet Yıldız <mehmet@ornek.com.tr>'},
      ),
      g(
        't-3',
        'Sprint hedeflerini yaz',
        'Planlama toplantısından önce taslak.',
        _ileri(const Duration(days: 2, hours: 9)),
        'normal',
        'todo',
        zeynep,
        elif,
        yorum: 1,
      ),
      g('t-4', 'Müşteri B teklif revizyonu', 'Yönetim onayı bekleniyor.', _ileri(const Duration(days: 4)), 'low', 'todo', elif, can),
      g('t-5', 'Masraf formlarını gönder', '', _ileri(const Duration(days: 1, hours: 6)), 'normal', 'todo', elif, elif),
    ];
    final biten = [
      g('t-6', 'SSL sertifikasını yenile · musteri-b.net', '', _t(const Duration(days: 1)), 'high', 'done', elif, elif, yorum: 3),
      g('t-7', 'Toplantı notlarını paylaş', '', _t(const Duration(days: 1, hours: 5)), 'normal', 'done', elif, elif),
    ];
    return switch (durum) {
      'done' => biten,
      'all' => [...acik, ...biten],
      _ => acik,
    };
  }

  static Map<String, dynamic> _kisi(
    String id,
    String ad,
    String adres, {
    String presence = 'online',
    String unvan = '',
    String durum = '',
    String durumMetni = '',
  }) => {
    'mailbox_id': id,
    'address': adres,
    'display_name': ad,
    'presence': presence,
    'last_seen': _t(const Duration(minutes: 1)),
    'status': durum,
    'status_text': durumMetni,
    'status_until': null,
    'title': unvan,
    'department': 'Operasyon',
  };
  static List<Map<String, dynamic>> _kisiler() => [
    _kisi('mb-1', 'Elif Kaya', 'elif@ornek-firma.com', unvan: 'Operasyon Müdürü'),
    _kisi('mb-3', 'Zeynep Arslan', 'zeynep.arslan@ornek-firma.com', unvan: 'Ürün Yöneticisi'),
    _kisi('mb-4', 'Can Öztürk', 'can@ornek-firma.com', unvan: 'Satış', durum: 'meeting', durumMetni: 'Toplantıda'),
    _kisi('mb-5', 'Elif Şahin', 'elif.sahin@ornek-firma.com', presence: 'away', unvan: 'Tasarım'),
    _kisi('mb-6', 'Selin Koç', 'selin.koc@ornek-firma.com', presence: 'offline', unvan: 'İK'),
  ];
  static Map<String, dynamic> _sMesaj(int id, String oda, String gid, String gad, String metin, Duration once) => {
    'id': id,
    'room_id': oda,
    'sender_id': gid,
    'sender_name': gad,
    'body': metin,
    'created_at': _t(once),
    'mine': gid == 'mb-1',
    'reactions': [],
    'attachments': [],
    'deleted': false,
    'edited_at': null,
  };
  static List<Map<String, dynamic>> _sohbetMesajlari(String oda) => oda == 'r-ekip'
      ? [
          _sMesaj(1, oda, 'mb-3', 'Zeynep Arslan', 'Sprint planlamasını 10:00\'a aldım, takvim daveti gitti.', const Duration(minutes: 42)),
          _sMesaj(2, oda, 'mb-1', 'Elif Kaya', 'Harika, tasarım incelemesini de aynı güne koyalım mı?', const Duration(minutes: 40)),
          _sMesaj(3, oda, 'mb-5', 'Elif Şahin', 'Bence Çarşamba daha iyi, ödeme sayfası taslakları o güne hazır olur 🎨', const Duration(minutes: 37)),
          _sMesaj(4, oda, 'mb-3', 'Zeynep Arslan', 'Tamam, Çarşamba 11:30 yapıyorum.', const Duration(minutes: 35)),
          _sMesaj(
            5,
            oda,
            'mb-1',
            'Elif Kaya',
            'Müşteri A\'nın DNS geçişi yarın 14:00; Can, teklif sunumu Perşembe 15:00\'te kaldı mı?',
            const Duration(minutes: 20),
          ),
          _sMesaj(6, oda, 'mb-4', 'Can Öztürk', 'Evet, müşteri ofisinde. Revize teklif onaydan çıktı 👍', const Duration(minutes: 9)),
        ]
      : [
          _sMesaj(7, oda, 'mb-3', 'Zeynep Arslan', 'Toplantı notlarını Görevler\'e ekledim.', const Duration(hours: 1)),
          _sMesaj(8, oda, 'mb-1', 'Elif Kaya', 'Teşekkürler, akşam bakarım.', const Duration(minutes: 55)),
        ];
  static List<Map<String, dynamic>> _odalar() => [
    {
      'id': 'r-ekip',
      'kind': 'group',
      'name': 'Operasyon ekibi',
      'description': 'Günlük koordinasyon',
      'members': _kisiler(),
      'member_count': 5,
      'unread': 2,
      'last_message': _sohbetMesajlari('r-ekip').last,
      'last_message_at': _t(const Duration(minutes: 9)),
      'is_default': true,
      'can_manage': true,
      'created_by': 'mb-1',
    },
    {
      'id': 'r-zeynep',
      'kind': 'dm',
      'name': 'Zeynep Arslan',
      'description': '',
      'members': [_kisiler()[0], _kisiler()[1]],
      'member_count': 2,
      'unread': 0,
      'last_message': _sohbetMesajlari('r-zeynep').last,
      'last_message_at': _t(const Duration(minutes: 55)),
      'is_default': false,
      'can_manage': false,
      'created_by': 'mb-3',
    },
    {
      'id': 'r-duyuru',
      'kind': 'channel',
      'name': 'duyurular',
      'description': 'Şirket geneli duyurular',
      'members': _kisiler(),
      'member_count': 48,
      'unread': 1,
      'last_message': _sMesaj(9, 'r-duyuru', 'mb-6', 'Selin Koç', 'Perşembe öğle yemeği için yanıtları bekliyoruz 🍽️', const Duration(hours: 3)),
      'last_message_at': _t(const Duration(hours: 3)),
      'is_default': false,
      'can_manage': false,
      'created_by': 'mb-6',
    },
  ];

  static List<Map<String, dynamic>> _birlesik() {
    final a = _hesaplar[0], b = _hesaplar[1];
    Map<String, dynamic> h(Map<String, dynamic> m, Map<String, dynamic> hes) => {
      ...m,
      'mailbox_id': hes['id'],
      'account': {'id': hes['id'], 'address': hes['address'], 'display_name': hes['display_name'], 'color': hes['color']},
    };
    return [
      h(_gelen[0], a),
      h(
        _ileti(
          'u-1',
          'Burak Kaya <burak@musteri-c.com>',
          'Panele giriş yapamıyorum',
          'Şifre sıfırlama e-postası gelmiyor, yardımcı olur musunuz?',
          const Duration(minutes: 25),
          okundu: false,
        ),
        b,
      ),
      h(_gelen[1], a),
      h(
        _ileti(
          'u-2',
          'Deniz Yılmaz <deniz@ornek.com.tr>',
          'E-posta kotası doldu uyarısı',
          'Kotayı artırma seçeneği var mı?',
          const Duration(hours: 1, minutes: 10),
          okundu: false,
        ),
        b,
      ),
      h(_gelen[2], a),
      h(
        _ileti(
          'u-3',
          'Jonas Weber <jonas@example.de>',
          'Invoice copy request',
          'Could you resend the November invoice as PDF?',
          const Duration(hours: 2, minutes: 30),
        ),
        b,
      ),
      h(_gelen[3], a),
      h(_gelen[4], a),
      h(_ileti('u-4', 'Sanne de Vries <sanne@example.nl>', 'Domain renewal', 'Please confirm the renewal for example.nl.', const Duration(hours: 6)), b),
      h(_gelen[5], a),
    ];
  }

  /// Demo oturumunda yazılanlar (sohbet mesajı, görev, etkinlik) burada birikir; listeler bunları da döndürür.
  final _ekSohbet = <String, List<Map<String, dynamic>>>{};
  final _ekGorevler = <Map<String, dynamic>>[];
  final _ekEtkinlikler = <Map<String, dynamic>>[];
  int _sayac = 0;

  dynamic _yanit(String yol, Map<String, dynamic> q, {bool yazma = false, Object? govde}) {
    final p = yol.split('?').first.replaceFirst('/api/v1/mail/', '').replaceFirst(RegExp(r'^/+'), '');
    final seg = p.split('/');
    final g = govde is Map ? govde.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};
    if (p == 'auth/me') return {'mailbox': _ben, 'features': _ozellikler, 'user': _ben};
    if (p == 'auth/accounts') return {'items': _hesaplar};
    if (p.startsWith('auth/')) return {'ok': true};
    if (p == 'folders') return {'items': _klasorler};
    if (p == 'labels') return {'items': _etiketler};
    if (seg.length == 3 && seg[0] == 'folders' && seg[2] == 'messages') {
      final k = seg[1];
      if (k == 'f-inbox') return {'items': _gelen, 'total': 1284, 'page': 1, 'page_size': 50};
      if (k == 'f-sent')
        return {
          'items': _gelen
              .take(4)
              .map((m) => {...m, 'folder_id': 'f-sent', 'folder_role': 'sent', 'to': m['from'], 'from': 'Elif Kaya <elif@ornek-firma.com>', 'seen': true})
              .toList(),
          'total': 912,
          'page': 1,
          'page_size': 50,
        };
      return {'items': <Map<String, dynamic>>[], 'total': 0, 'page': 1, 'page_size': 50};
    }
    if (p == 'messages') {
      final g = '${q['view'] ?? 'all'}';
      final l = switch (g) {
        'unread' => _gelen.where((m) => m['seen'] == false).toList(),
        'flagged' || 'starred' => _gelen.where((m) => m['flagged'] == true).toList(),
        'attachments' => _gelen.where((m) => m['has_attachments'] == true).toList(),
        _ => _gelen,
      };
      return {'items': l, 'total': l.length, 'page': 1, 'page_size': 50};
    }
    if (seg.length >= 2 && seg[0] == 'messages') {
      if (seg.length == 2) return yazma ? {'ok': true} : _detay(seg[1]);
      if (seg[2] == 'thread')
        return {
          'items': [_gelen.firstWhere((m) => m['id'] == seg[1], orElse: () => _gelen.first)],
        };
      if (seg[2] == 'invite') return {'ok': true};
      return {'ok': true};
    }
    if (p == 'settings')
      return {
        'settings': {
          'display_name': 'Elif Kaya',
          'signature': 'Elif Kaya\nOperasyon Müdürü · Örnek Firma',
          'signature_html': '',
          'page_size': 50,
          'vacation_enabled': false,
        },
        'features': _ozellikler,
        'limits': {},
        'signature': {'html': '<p>Elif Kaya<br>Operasyon Müdürü · Örnek Firma</p>'},
        'connection': {},
      };
    if (p == 'calendars') return {'items': _takvimler()};
    if (p == 'calendar/events') {
      if (yazma) {
        final e = <String, dynamic>{
          'id': 'e-y${++_sayac}',
          'calendar_id': '${g['calendar_id'] ?? 'c-1'}',
          'title': '${g['title'] ?? 'Yeni etkinlik'}',
          'location': '${g['location'] ?? ''}',
          'description': '${g['description'] ?? ''}',
          'starts_at': g['starts_at'] ?? _t(Duration.zero),
          'ends_at': g['ends_at'] ?? _t(const Duration(hours: -1)),
          'all_day': g['all_day'] == true,
          'rrule': '',
          'reminder_minutes': 15,
          'attendees': const [],
          'color': 'blue',
          'itip': null,
        };
        _ekEtkinlikler.add(e);
        return {...e, 'ok': true};
      }
      return {
        'items': [..._etkinlikler(), ..._ekEtkinlikler],
      };
    }
    if (p == 'tasks') {
      if (yazma) {
        final t = <String, dynamic>{
          'id': 't-y${++_sayac}',
          'title': '${g['title'] ?? 'Yeni görev'}',
          'notes': '${g['notes'] ?? ''}',
          'due_at': g['due_at'],
          'priority': '${g['priority'] ?? 'normal'}',
          'status': 'open',
          'creator': const {'id': 'mb-1', 'name': 'Elif Kaya', 'address': 'elif@ornek-firma.com'},
          'assignee': null,
          'comments': 0,
          'created_at': _t(Duration.zero),
          'updated_at': _t(Duration.zero),
          'completed_at': null,
          'can_edit': true,
          'message': null,
        };
        _ekGorevler.add(t);
        return {...t, 'ok': true};
      }
      final d = '${q['status'] ?? 'open'}';
      return {
        'items': [..._ekGorevler.where((t) => d == 'all' || t['status'] == d), ..._gorevler(d)],
      };
    }
    if (p == 'tasks/people')
      return {
        'items': const [
          {'id': 'mb-1', 'name': 'Elif Kaya', 'address': 'elif@ornek-firma.com'},
          {'id': 'mb-3', 'name': 'Zeynep Arslan', 'address': 'zeynep.arslan@ornek-firma.com'},
          {'id': 'mb-4', 'name': 'Can Öztürk', 'address': 'can@ornek-firma.com'},
        ],
      };
    if (seg[0] == 'tasks' && seg.length == 2) return _gorevler('all').firstWhere((g) => g['id'] == seg[1], orElse: () => _gorevler('all').first);
    if (p == 'chat/me') return {..._kisiler()[0], 'is_org_admin': true, 'show_presence': true};
    if (p == 'chat/rooms') return yazma ? {'id': 'r-new'} : {'items': _odalar()};
    if (seg.length == 4 && seg[0] == 'chat' && seg[1] == 'rooms' && seg[3] == 'messages') {
      if (yazma) {
        final m = _sMesaj(1000 + ++_sayac, seg[2], 'mb-1', 'Elif Kaya', '${g['body'] ?? ''}', Duration.zero);
        (_ekSohbet[seg[2]] ??= []).add(m);
        return m;
      }
      return {
        'items': [..._sohbetMesajlari(seg[2]), ...?_ekSohbet[seg[2]]],
      };
    }
    if (p == 'chat/people') return {'items': _kisiler()};
    if (p == 'chat/channels') return {'items': _odalar().where((o) => o['kind'] == 'channel').toList()};
    if (p.startsWith('chat/')) return {'ok': true};
    if (p == 'unified')
      return {
        'items': _birlesik(),
        'accounts': _hesaplar.map((h) => {'id': h['id'], 'address': h['address'], 'display_name': h['display_name'], 'color': h['color']}).toList(),
        'next_before': null,
      };
    if (p == 'unified/counts')
      return {
        'accounts': _hesaplar.map((h) => {'id': h['id'], 'unread': h['unread']}).toList(),
        'total_unread': 11,
      };
    if (seg[0] == 'unified' && seg.length >= 4 && seg[1] == 'messages') return _detay(seg[3]);
    if (p == 'unified/actions') return {'done': true};
    if (p == 'drafts') return {'id': 'd-1', 'ok': true};
    if (p == 'send') return {'ok': true, 'id': 's-1'};
    if (p == 'contacts/suggest')
      return {
        'items': const [
          {'name': 'Ayşe Demir', 'email': 'ayse.demir@musteri-a.com'},
          {'name': 'Zeynep Arslan', 'email': 'zeynep.arslan@ornek-firma.com'},
        ],
      };
    if (p == 'app/version' || p.contains('version')) return {'ok': true};
    return {'ok': true, 'items': <dynamic>[], 'total': 0};
  }

  static const _ozellikler = {
    'chat': true,
    'tasks': true,
    'caldav': true,
    'imap': true,
    'smtp': true,
    'forwarding': true,
    'autoresponder': true,
    'backup': true,
    'calendar': true,
    'unified': true,
  };
}
