// Taşımalar: IMAP taşıma işleri (sunucu: internal/api/migration.go, migration_bulk.go).
//   GET /api/v1/migration-batches (?org)            toplu taşımalar
//   GET /api/v1/migration-batches/{id}               toplu taşıma + kutu kutu işler
//   GET /api/v1/migrations?latest=1 (?status, ?org)  kutu başına en son iş + durum sayaçları (counts)
//   GET /api/v1/migrations/{id}                      iş + klasörler
//   POST /api/v1/migrations/{id}/cancel | resume     Durdur / Sürdür (mailboxes.manage)
// Kuyrukta ya da sürmekte olan iş varken görünüm 3 sn'de bir, değilken 30 sn'de bir kendini yeniler.

import 'dart:async';
import 'dart:math';

import 'package:boga_ortak/boga_ortak.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../oturum.dart';
import '../ortak/bilesenler.dart';
import '../ortak/iskelet.dart';
import '../ortak/sayfali.dart';
import '../ortak/secimler.dart';
import '../ortak/simgeler.dart';
import '../ortak/tablo.dart';
import '../veri/json.dart';
import 'kutu_islemleri.dart';
import 'tasima_toplu_yeniden.dart';

/// Yenileme aralıkları (testler kısaltabilir): süren / sıradaki iş varken canlı, yoksa sakin.
Duration tasimaCanliAralik = const Duration(seconds: 3);
Duration tasimaSakinAralik = const Duration(seconds: 30);

const _etkinDurumlar = {'queued', 'running'};

/// IMAP taşıma işi (MigrationJob).
class TasimaIsi {
  TasimaIsi({
    required this.id,
    required this.kutuId,
    required this.kutuAdresi,
    required this.orgId,
    this.orgAdi = '',
    this.topluId,
    required this.sunucu,
    required this.port,
    required this.guvenlik,
    required this.kullanici,
    required this.durum,
    this.iptalIstendi = false,
    this.toplam = 0,
    this.biten = 0,
    this.atlanan = 0,
    this.hatali = 0,
    this.buyuk = 0,
    this.bayt = 0,
    this.sonHata = '',
    this.eklenme,
    this.baslama,
    this.bitis,
    this.klasorler = const [],
  });

  final String id, kutuId, kutuAdresi, orgId, orgAdi, sunucu, guvenlik, kullanici, durum, sonHata;
  final String? topluId;
  final int port, toplam, biten, atlanan, hatali, buyuk, bayt;
  final bool iptalIstendi;
  final DateTime? eklenme, baslama, bitis;
  final List<Map<String, dynamic>> klasorler;

  factory TasimaIsi.coz(Map<String, dynamic> m) => TasimaIsi(
    id: metin(m['id']),
    kutuId: metin(m['mailbox_id']),
    kutuAdresi: metin(m['mailbox_address']),
    orgId: metin(m['organization_id']),
    orgAdi: metin(m['organization_name']),
    topluId: metinYa(m['batch_id']),
    sunucu: metin(m['source_host']),
    port: tamsayi(m['source_port'], 993),
    guvenlik: metin(m['source_security'], 'tls'),
    kullanici: metin(m['source_username']),
    durum: metin(m['status']),
    iptalIstendi: mantik(m['cancel_requested']),
    toplam: tamsayi(m['messages_total']),
    biten: tamsayi(m['messages_done']),
    atlanan: tamsayi(m['messages_skipped']),
    hatali: tamsayi(m['messages_failed']),
    buyuk: tamsayi(m['messages_too_large']),
    bayt: tamsayi(m['bytes_done']),
    sonHata: metin(m['last_error']),
    eklenme: tarihOku(m['created_at']),
    baslama: tarihOku(m['started_at']),
    bitis: tarihOku(m['finished_at']),
    klasorler: haritalar(m['folders']),
  );

  bool get etkin => _etkinDurumlar.contains(durum) && !(iptalIstendi && durum != 'running');

  /// İşlenen ileti (aktarılan + atlanan + hatalı) / toplam; toplam bilinmiyorsa null.
  double? get oran => toplam > 0 ? ((biten + atlanan + hatali) / toplam).clamp(0, 1).toDouble() : null;

  /// Durdur yalnızca sıradaki / süren işte; duraklatılmış iş Sürdür ile devam eder.
  bool get durdurulabilir => (_etkinDurumlar.contains(durum) || durum == 'paused') && !iptalIstendi;

  /// Sunucu yalnızca kaynak şifresi saklı, duraklatılmış işi sürdürür.
  bool get surdurulebilir => durum == 'paused' && !iptalIstendi;

  /// Başarısız iş kaynak sunucuya giriş yüzünden mi düştü (şifre hatalı, uygulama şifresi gerekli, şifre silindi…).
  /// Başarısız ya da iptal edilmiş iş yeniden başlatılabilir (sunucu kaynak şifresini sildiği için şifre yeniden girilir).
  bool get yenidenBaslatilabilir => durum == 'failed' || durum == 'cancelled';

  String get yenidenEtiketi => girisHatasi ? 'Şifreyi düzeltip yeniden başlat' : 'Yeniden başlat';

  bool get girisHatasi {
    if (durum != 'failed') return false;
    final h = sonHata.toLowerCase();
    return const ['şifre', 'oturum', 'giriş', 'login', 'authentication', 'credentials'].any(h.contains);
  }
}

/// Toplu taşıma (migrationBatch).
class TopluTasima {
  TopluTasima({
    required this.id,
    required this.orgId,
    this.orgAdi = '',
    required this.sunucu,
    this.port = 993,
    this.guvenlik = 'tls',
    this.satir = 0,
    this.olusan = 0,
    this.reddedilen = 0,
    this.olusturan = '',
    this.eklenme,
    this.durumlar = const {},
    this.toplam = 0,
    this.biten = 0,
  });

  final String id, orgId, orgAdi, sunucu, guvenlik, olusturan;
  final int port;
  final int satir, olusan, reddedilen, toplam, biten;
  final DateTime? eklenme;
  final Map<String, int> durumlar;

  factory TopluTasima.coz(Map<String, dynamic> m) => TopluTasima(
    id: metin(m['id']),
    orgId: metin(m['organization_id']),
    orgAdi: metin(m['organization_name']),
    sunucu: metin(m['source_host']),
    port: tamsayi(m['source_port'], 993),
    guvenlik: metin(m['source_security'], 'tls'),
    satir: tamsayi(m['rows_total']),
    olusan: tamsayi(m['rows_created']),
    reddedilen: tamsayi(m['rows_rejected']),
    olusturan: metin(m['created_by']),
    eklenme: tarihOku(m['created_at']),
    durumlar: {for (final e in harita(m['status_counts']).entries) e.key: tamsayi(e.value)},
    toplam: tamsayi(m['messages_total']),
    biten: tamsayi(m['messages_done']),
  );

  int say(String d) => durumlar[d] ?? 0;
  bool get etkin => say('queued') + say('running') > 0;
  double? get oran => toplam > 0 ? (biten / toplam).clamp(0, 1).toDouble() : null;

  /// Toplu durum: (etiket, renk).
  (String, Color) get genelDurum {
    if (etkin) return ('Sürüyor', Marka.mavi);
    if (say('paused') > 0) return ('Duraklatıldı', Marka.kehribar);
    final bitti = say('completed'), hata = say('failed');
    if (hata > 0) return (bitti > 0 ? 'Hatalarla tamamlandı' : 'Başarısız', Marka.gul);
    if (bitti > 0) return ('Tamamlandı', Marka.zumrut);
    if (say('cancelled') > 0) return ('İptal edildi', Marka.gul);
    return ('Bekliyor', Marka.kehribar);
  }

  /// "12 tamamlandı · 2 başarısız" gibi durum özeti.
  String get durumOzeti => [
    for (final d in const ['running', 'queued', 'paused', 'completed', 'failed', 'cancelled'])
      if (say(d) > 0) '${say(d)} ${(tasimaDurumlari[d] ?? d).toLowerCase()}',
  ].join(' · ');
}

Color tasimaRengi(String durum) => switch (durum) {
  'completed' => Marka.zumrut,
  'failed' || 'cancelled' => Marka.gul,
  'running' => Marka.mavi,
  _ => Marka.kehribar,
};

Widget tasimaRozeti(TasimaIsi j) =>
    Rozet(j.iptalIstendi && j.durum == 'running' ? 'Durduruluyor' : (tasimaDurumlari[j.durum] ?? j.durum), renk: tasimaRengi(j.durum));

/// Dar tablo hücresinde rozet taşmasın.
Widget _sigdir(Widget w) => Align(
  alignment: Alignment.centerLeft,
  child: FittedBox(fit: BoxFit.scaleDown, child: w),
);

Widget _ilerleme(BuildContext context, double? oran, {bool etkin = false}) {
  final r = context.r;
  return ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: LinearProgressIndicator(value: oran ?? (etkin ? null : 0), minHeight: 6, backgroundColor: r.ic, color: r.vurgu),
  );
}

String _iletiOzeti(TasimaIsi j) => [
  '${sayiYaz(j.biten)} / ${j.toplam > 0 ? sayiYaz(j.toplam) : '?'} ileti',
  if (j.atlanan > 0) '${sayiYaz(j.atlanan)} atlandı',
  if (j.hatali > 0) '${sayiYaz(j.hatali)} hatalı',
  if (j.buyuk > 0) '${sayiYaz(j.buyuk)} çok büyük',
  if (j.bayt > 0) boyutYaz(j.bayt),
].join(' · ');

// ---- işlemler ----

/// Onay alıp taşımayı durdurur (sunucu kayıtlı kaynak şifresini siler).
Future<bool> tasimaDurdur(BuildContext context, TasimaIsi j) async {
  final ok = await onayla(
    context,
    'Taşıma durdurulsun mu?',
    mesaj: '${j.kutuAdresi} taşıması durdurulur ve kaydedilen kaynak şifresi silinir. Aktarılan iletiler kutuda kalır.',
    evet: 'Durdur',
    tehlikeli: true,
  );
  if (!ok) return false;
  return await islem(() => Uyg.api.post('/api/v1/migrations/${j.id}/cancel').then((_) => true), tamam: 'Taşıma durduruldu') == true;
}

Future<bool> tasimaSurdur(TasimaIsi j) async =>
    await islem(() => Uyg.api.post('/api/v1/migrations/${j.id}/resume').then((_) => true), tamam: 'Taşıma yeniden sıraya alındı') == true;

/// Başarısız işi aynı kaynak bilgileriyle, yeni şifreyle yeniden başlatır (POST /mailboxes/{id}/migrations).
Future<bool> tasimaYenidenBaslat(BuildContext context, TasimaIsi j) => imapTasimaBaslat(
  context,
  kutuId: j.kutuId,
  adres: j.kutuAdresi,
  adresAscii: j.kutuAdresi,
  yeniden: (sunucu: j.sunucu, port: j.port, guvenlik: j.guvenlik, kullanici: j.kullanici, hata: j.sonHata, baslik: j.yenidenEtiketi),
);

/// İşin ayrıntısını açar (klasörler, işlemler).
Future<void> tasimaAc(BuildContext context, TasimaIsi j, {VoidCallback? degisti}) async {
  await sayfaAc(context, j.kutuAdresi, TasimaAyrinti(id: j.id, ilk: j));
  degisti?.call();
}

/// Bir taşıma işinin satırı: adres, durum, ilerleme, son hata ve işlemler (kart ve liste ortak).
class TasimaSatiri extends StatelessWidget {
  const TasimaSatiri({super.key, required this.j, required this.degisti, this.baslik, this.altBaslik, this.hiz, this.onTap});
  final TasimaIsi j;
  final VoidCallback degisti;

  /// Varsayılan: kutu adresi.
  final String? baslik;

  /// Kaynağın önünde gösterilir (ör. müşteri adı).
  final String? altBaslik;

  /// Ölçülen hız / kalan süre.
  final String? hiz;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = context.r;
    final yonetir = Uyg.yetki('mailboxes.manage');
    final eylemler = <Widget>[
      if (yonetir && j.surdurulebilir)
        TextButton.icon(
          key: ValueKey('surdur-${j.id}'),
          onPressed: () async {
            if (await tasimaSurdur(j)) degisti();
          },
          icon: const Icon(Simgeler.playCircleOutline, size: 18),
          label: const Text('Sürdür'),
        ),
      if (yonetir && j.durdurulabilir)
        TextButton.icon(
          key: ValueKey('durdur-${j.id}'),
          onPressed: () async {
            if (await tasimaDurdur(context, j)) degisti();
          },
          style: TextButton.styleFrom(foregroundColor: Marka.gul),
          icon: const Icon(Simgeler.stopCircle, size: 18),
          label: const Text('Durdur'),
        ),
      if (yonetir && j.yenidenBaslatilabilir)
        TextButton.icon(
          key: ValueKey('yeniden-${j.id}'),
          onPressed: () async {
            if (await tasimaYenidenBaslat(context, j)) degisti();
          },
          icon: Icon(j.girisHatasi ? Simgeler.key : Simgeler.refresh, size: 18),
          label: Text(j.yenidenEtiketi),
        ),
    ];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        baslik ?? j.kutuAdresi,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                      Text(
                        [?altBaslik, '${j.kullanici} @ ${j.sunucu}'].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: r.silik, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                tasimaRozeti(j),
              ],
            ),
            const SizedBox(height: 8),
            _ilerleme(context, j.oran, etkin: j.etkin),
            const SizedBox(height: 4),
            Text(
              [_iletiOzeti(j), ?hiz, if (hiz == null && j.eklenme != null) goreliZaman(j.eklenme)].join(' · '),
              style: TextStyle(color: r.silik, fontSize: 12),
            ),
            if (j.sonHata.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(j.sonHata, style: TextStyle(color: j.durum == 'failed' ? Marka.gul : r.soluk, fontSize: 12.5)),
              ),
            if (eylemler.isNotEmpty) Wrap(spacing: 4, alignment: WrapAlignment.end, children: eylemler),
          ],
        ),
      ),
    );
  }
}

/// Kuyrukta / sürmekte olan iş varken [yenile]'yi aralıklarla çağıran yardımcı.
mixin _CanliYenileme<T extends StatefulWidget> on State<T> {
  Timer? _zamanlayici;

  bool get canli;
  Future<void> sessizYenile();

  void canliKur() {
    if (canli) {
      _zamanlayici ??= Timer.periodic(tasimaCanliAralik, (_) {
        if (mounted) sessizYenile();
      });
    } else {
      _zamanlayici?.cancel();
      _zamanlayici = null;
    }
  }

  @override
  void dispose() {
    _zamanlayici?.cancel();
    super.dispose();
  }
}

// ---- hız ölçümü ----

/// Saat (testler değiştirir): son güncelleme ve hız ölçümü buna göre.
DateTime Function() tasimaSaati = DateTime.now;

String _sureYaz(double sn) {
  if (sn < 60) return '${sn.ceil()} sn';
  if (sn < 3600) return '${(sn / 60).ceil()} dk';
  final sa = sn ~/ 3600, dk = ((sn % 3600) / 60).round();
  return dk == 0 ? '$sa sa' : '$sa sa $dk dk';
}

/// Süren işlerin hızını ardışık yenilemeler arasındaki aktarılan bayt / ileti farkından ölçer.
class TasimaHizOlcer {
  final _son = <String, (DateTime, int, int)>{};
  final _hiz = <String, (double, double)>{}; // bayt/sn, ileti/sn

  void olc(Iterable<TasimaIsi> isler) {
    final simdi = tasimaSaati();
    for (final j in isler) {
      final islenen = j.biten + j.atlanan + j.hatali;
      final once = _son[j.id];
      if (j.durum != 'running') {
        _hiz.remove(j.id);
      } else if (once != null) {
        final sn = simdi.difference(once.$1).inMilliseconds / 1000;
        if (sn >= 1 && (j.bayt > once.$2 || islenen > once.$3)) {
          _hiz[j.id] = (max(0, j.bayt - once.$2) / sn, max(0, islenen - once.$3) / sn);
        }
      }
      if (once == null || j.bayt != once.$2 || islenen != once.$3 || j.durum != 'running') _son[j.id] = (simdi, j.bayt, islenen);
    }
  }

  /// "1,2 MB/sn · ~4 dk kaldı" (ölçüm yoksa null).
  String? metin(TasimaIsi j) {
    final h = _hiz[j.id];
    if (h == null || j.durum != 'running') return null;
    final kalan = j.toplam - (j.biten + j.atlanan + j.hatali);
    return ['${boyutYaz(h.$1.round())}/sn', if (h.$2 > 0 && j.toplam > 0 && kalan > 0) '~${_sureYaz(kalan / h.$2)} kaldı'].join(' · ');
  }
}

// ---- ana ekran ----

class TasimalarEkrani extends StatefulWidget {
  const TasimalarEkrani({super.key, this.ilkSekme = 0});

  /// 0: Kutular (canlı, kutu başına son iş), 1: Toplu yüklemeler (geçmiş).
  final int ilkSekme;
  @override
  State<TasimalarEkrani> createState() => _TasimalarEkraniState();
}

/// Özet çubuğundaki sayaçlar (sırasıyla).
const _sayaclar = <(String, String)>[
  ('running', 'Sürüyor'),
  ('queued', 'Sırada'),
  ('paused', 'Duraklatıldı'),
  ('failed', 'Başarısız'),
  ('completed', 'Tamamlandı'),
  ('cancelled', 'İptal edildi'),
];

class _TasimalarEkraniState extends State<TasimalarEkrani> {
  (String, String)? _org; // (id, ad): ortaklar için müşteri süzgeci
  String _durum = '';
  Map<String, int> _sayilar = {};
  DateTime? _guncelleme;
  final _olcer = TasimaHizOlcer();
  Timer? _zamanlayici;

  late final _kutular = SayfaYukleyici<TasimaIsi>((s, b) async {
    final v = harita(
      await Uyg.api.get(
        '/api/v1/migrations',
        q: {
          'latest': '1',
          'page': '$s',
          'page_size': '$b',
          'sort': 'created_at',
          'order': 'desc',
          'status': ?(_durum.isEmpty ? null : _durum),
          'org': ?_org?.$1,
        },
      ),
    );
    final sayfa = Sayfa.coz(v, TasimaIsi.coz);
    _sayilar = {for (final e in harita(v['counts']).entries) e.key: tamsayi(e.value)};
    _olcer.olc(sayfa.ogeler);
    _guncelleme = tasimaSaati();
    return sayfa;
  }, sayfaBoyu: 100)..addListener(_zamanla);

  late final _toplular = SayfaYukleyici.yerel<TopluTasima>(() async {
    final v = await Uyg.api.get('/api/v1/migration-batches', q: {'org': ?_org?.$1});
    return haritalar(harita(v)['items']).map(TopluTasima.coz).where((b) => _org == null || b.orgId == _org!.$1).toList();
  });

  @override
  void initState() {
    super.initState();
    _kutular.yenile();
    _toplular.yenile();
  }

  @override
  void dispose() {
    _zamanlayici?.cancel();
    _kutular.dispose();
    _toplular.dispose();
    super.dispose();
  }

  /// Süren / sıradaki iş varken (süzgeçten bağımsız sayaçlara göre) canlı.
  bool get _canli => (_sayilar['running'] ?? 0) + (_sayilar['queued'] ?? 0) > 0 || _kutular.ogeler.any((j) => j.etkin);

  /// Her yüklemeden sonra bir sonraki yenilemeyi kurar: canlıyken 3 sn, değilken 30 sn.
  void _zamanla() {
    if (_kutular.yukleniyor || !mounted) return;
    _zamanlayici?.cancel();
    _zamanlayici = Timer(_canli ? tasimaCanliAralik : tasimaSakinAralik, () {
      if (!mounted || _kutular.yukleniyor) return;
      // Telefonda ilerleyen sayfalar eklenmişse liste sıfırlanmasın; tablo kendi sayfasını yeniler.
      if (_kutular.sayfa <= 1) {
        _kutular.yenile();
      } else if (context.genis) {
        _kutular.sayfaGit(_kutular.sayfa);
      } else {
        _zamanla();
      }
      if (_toplular.ogeler.any((b) => b.etkin) && !_toplular.yukleniyor) _toplular.yenile();
    });
  }

  Future<void> _hepsiniYenile() async {
    await Future.wait([_kutular.yenile(), _toplular.yenile()]);
  }

  Future<void> _musteriSec() async {
    final o = await musteriSec(context);
    if (o == null || !mounted) return;
    setState(() => _org = (o.id, o.ad));
    _hepsiniYenile();
  }

  void _musteriKaldir() {
    setState(() => _org = null);
    _hepsiniYenile();
  }

  void _durumSec(String d) {
    setState(() => _durum = _durum == d ? '' : d);
    _kutular.yenile();
  }

  Widget _musteriCipi(BuildContext context) {
    final r = context.r;
    return ActionChip(
      key: const ValueKey('musteri-sec'),
      avatar: Icon(SimgelerKalin.apartment, size: 16, color: _org != null ? r.vurgu : r.soluk),
      label: Text(_org?.$2 ?? 'Müşteri'),
      onPressed: _musteriSec,
    );
  }

  /// Özet çubuğu: dokunulabilir durum sayaçları, son güncelleme.
  Widget _ozet(BuildContext context) => ListenableBuilder(
    listenable: _kutular,
    builder: (context, _) {
      final r = context.r;
      final toplam = _sayilar.values.fold(0, (a, b) => a + b);
      final saat = _guncelleme == null ? null : DateFormat('HH:mm:ss').format(_guncelleme!);
      return Padding(
        padding: EdgeInsets.fromLTRB(context.genis ? 16 : 12, 10, context.genis ? 16 : 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!Uyg.musteri) _musteriCipi(context),
                ChoiceChip(key: const ValueKey('sayac-'), label: Text('Tümü $toplam'), selected: _durum.isEmpty, onSelected: (_) => _durumSec('')),
                for (final (d, e) in _sayaclar)
                  if (d != 'cancelled' || (_sayilar[d] ?? 0) > 0)
                    ChoiceChip(
                      key: ValueKey('sayac-$d'),
                      avatar: CircleAvatar(radius: 5, backgroundColor: tasimaRengi(d)),
                      label: Text('$e ${_sayilar[d] ?? 0}'),
                      selected: _durum == d,
                      onSelected: (_) => _durumSec(d),
                    ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              [
                if (saat != null) 'Son güncelleme $saat',
                _canli ? '${tasimaCanliAralik.inSeconds} sn\'de bir yenilenir' : '${tasimaSakinAralik.inSeconds} sn\'de bir yenilenir',
                'her kutunun en son taşıması gösterilir',
              ].join(' · '),
              key: const ValueKey('son-guncelleme'),
              style: TextStyle(color: r.silik, fontSize: 12),
            ),
            if (_org != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(label: Text('Müşteri: ${_org!.$2}'), onDeleted: _musteriKaldir),
                ),
              ),
          ],
        ),
      );
    },
  );

  List<SatirEylemi> _eylemler(TasimaIsi j) => [
    if (Uyg.yetki('mailboxes.manage')) ...[
      if (j.surdurulebilir)
        SatirEylemi(Simgeler.playCircleOutline, 'Sürdür', () async {
          if (await tasimaSurdur(j)) _kutular.yenile();
        }),
      if (j.yenidenBaslatilabilir)
        SatirEylemi(j.girisHatasi ? Simgeler.key : Simgeler.refresh, j.yenidenEtiketi, () async {
          if (await tasimaYenidenBaslat(context, j)) _kutular.yenile();
        }),
      if (j.durdurulabilir)
        SatirEylemi(Simgeler.stopCircle, 'Durdur', () async {
          if (await tasimaDurdur(context, j)) _kutular.yenile();
        }, tehlikeli: true),
    ],
  ];

  Widget _kutuTablo(BuildContext context) {
    final ortak = !Uyg.musteri;
    return VeriTablosu<TasimaIsi>(
      yukleyici: _kutular,
      bosMetin: _durum.isEmpty ? 'Henüz taşıma yok. Posta kutusunun ayrıntısında "IMAP ile taşı" ile başlatılır.' : 'Bu durumda kutu yok.',
      bosIkon: Simgeler.moveDown,
      ust: _ozet(context),
      onTap: (j) => tasimaAc(context, j, degisti: _kutular.yenile),
      eylemler: _eylemler,
      sutunlar: [
        Sutun(
          'Posta kutusu',
          esnek: 4,
          hucre: (_, j) => IkiSatir(j.kutuAdresi, alt: [if (ortak && j.orgAdi.isNotEmpty) j.orgAdi, '${j.kullanici} @ ${j.sunucu}'].join(' · ')),
        ),
        Sutun(
          'İlerleme',
          esnek: 5,
          hucre: (c, j) {
            final hiz = _olcer.metin(j);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [_iletiOzeti(j), ?hiz].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: c.r.soluk),
                ),
                const SizedBox(height: 4),
                _ilerleme(c, j.oran, etkin: j.etkin),
                if (j.sonHata.isNotEmpty)
                  Text(
                    j.sonHata,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Marka.gul),
                  ),
              ],
            );
          },
        ),
        Sutun('Başlama', esnek: 2, hucre: (_, j) => SolukMetin(kisaZaman(j.baslama ?? j.eklenme))),
        Sutun('Durum', genislik: 130, hucre: (_, j) => _sigdir(tasimaRozeti(j))),
      ],
      kart: (c, j) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Kutu(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: TasimaSatiri(
            j: j,
            hiz: _olcer.metin(j),
            altBaslik: ortak && j.orgAdi.isNotEmpty ? j.orgAdi : null,
            degisti: _kutular.yenile,
            onTap: () => tasimaAc(c, j, degisti: _kutular.yenile),
          ),
        ),
      ),
    );
  }

  void _topluAc(TopluTasima b) async {
    await sayfaAc(context, b.orgAdi.isEmpty ? 'Toplu yükleme' : b.orgAdi, TopluTasimaAyrinti(id: b.id));
    if (mounted) _hepsiniYenile();
  }

  Widget _topluTablo(BuildContext context) {
    final ortak = !Uyg.musteri;
    final r = context.r;
    return VeriTablosu<TopluTasima>(
      yukleyici: _toplular,
      bosMetin: 'Henüz toplu yükleme yok. Web panelinde Posta Kutuları › Toplu taşıma ile listeden başlatılır.',
      bosIkon: Simgeler.moveDown,
      ust: Padding(
        padding: EdgeInsets.fromLTRB(context.genis ? 16 : 12, 10, context.genis ? 16 : 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Bant(
              'Geçmiş: her toplu yükleme (ve her "Başarısızları yeniden başlat") ayrı bir kayıttır. Kutuların güncel, canlı durumu için Kutular sekmesine bakın.',
              ikon: Simgeler.infoOutline,
            ),
            if (ortak) ...[const SizedBox(height: 8), Align(alignment: Alignment.centerLeft, child: _musteriCipi(context))],
            if (_org != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    label: Text('Müşteri: ${_org!.$2}', style: TextStyle(color: r.metin)),
                    onDeleted: _musteriKaldir,
                  ),
                ),
              ),
          ],
        ),
      ),
      onTap: _topluAc,
      sutunlar: [
        if (ortak) Sutun('Müşteri', esnek: 3, hucre: (_, b) => Text(b.orgAdi, maxLines: 1, overflow: TextOverflow.ellipsis)),
        Sutun('Kaynak sunucu', esnek: 3, hucre: (_, b) => Text(b.sunucu, maxLines: 1, overflow: TextOverflow.ellipsis)),
        Sutun('Oluşturma', esnek: 2, hucre: (_, b) => SolukMetin(kisaZaman(b.eklenme))),
        Sutun('Satır', esnek: 2, hucre: (_, b) => _satirlar(b)),
        Sutun(
          'İlerleme',
          esnek: 3,
          hucre: (c, b) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                b.durumOzeti,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: c.r.soluk),
              ),
              const SizedBox(height: 4),
              _ilerleme(c, b.oran, etkin: b.etkin),
            ],
          ),
        ),
        Sutun('Durum', genislik: 150, hucre: (_, b) => _sigdir(Rozet(b.genelDurum.$1, renk: b.genelDurum.$2))),
      ],
      kart: (c, b) => VeriKarti(
        baslik: ortak && b.orgAdi.isNotEmpty ? b.orgAdi : b.sunucu,
        alt: [if (ortak && b.orgAdi.isNotEmpty) b.sunucu, kisaZaman(b.eklenme)].join(' · '),
        sol: const Icon(Simgeler.moveDown),
        rozetler: [Rozet(b.genelDurum.$1, renk: b.genelDurum.$2)],
        alanlar: [('Satır', '${b.satir} · ${b.olusan} oluşturuldu · ${b.reddedilen} reddedildi'), if (b.durumOzeti.isNotEmpty) ('Durum', b.durumOzeti)],
        ek: _ilerleme(c, b.oran, etkin: b.etkin),
        onTap: () => _topluAc(b),
      ),
    );
  }

  Widget _satirlar(TopluTasima b) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: '${b.satir}'),
        TextSpan(
          text: ' · ${b.olusan} oluşturuldu',
          style: const TextStyle(color: Marka.zumrut),
        ),
        if (b.reddedilen > 0)
          TextSpan(
            text: ' · ${b.reddedilen} reddedildi',
            style: const TextStyle(color: Marka.gul),
          ),
      ],
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(fontSize: 12.5),
  );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.ilkSekme,
      child: Iskelet(
        baslik: 'Taşımalar',
        alt: 'Kutu başına en son IMAP taşıması, canlı ilerleme',
        yenile: _hepsiniYenile,
        sekmeler: const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: 'Kutular'),
            Tab(text: 'Toplu yüklemeler'),
          ],
        ),
        govde: TabBarView(children: [_kutuTablo(context), _topluTablo(context)]),
      ),
    );
  }
}

// ---- toplu taşıma ayrıntısı ----

const _durumSecenekleri = <(String, String)>[
  ('', 'Tümü'),
  ('queued,running', 'Sürenler'),
  ('paused', 'Duraklatıldı'),
  ('failed', 'Başarısız'),
  ('completed', 'Tamamlandı'),
  ('cancelled', 'İptal edildi'),
];

class TopluTasimaAyrinti extends StatefulWidget {
  const TopluTasimaAyrinti({super.key, required this.id});
  final String id;
  @override
  State<TopluTasimaAyrinti> createState() => _TopluTasimaAyrintiState();
}

class _TopluTasimaAyrintiState extends State<TopluTasimaAyrinti> with _CanliYenileme {
  TopluTasima? _b;
  List<TasimaIsi> _isler = [];
  String? _hata;
  bool _yukleniyor = false;
  String _durum = '';

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  @override
  bool get canli => _isler.any((j) => j.etkin);

  @override
  Future<void> sessizYenile() => _yukle();

  Future<void> _yukle() async {
    if (_yukleniyor) return;
    _yukleniyor = true;
    try {
      final v = harita(await Uyg.api.get('/api/v1/migration-batches/${widget.id}'));
      if (!mounted) return;
      setState(() {
        _b = TopluTasima.coz(harita(v['batch']));
        _isler = haritalar(v['jobs']).map(TasimaIsi.coz).toList();
        _hata = null;
      });
    } catch (e) {
      if (mounted) setState(() => _hata = hataMetni(e));
    } finally {
      _yukleniyor = false;
      if (mounted) canliKur();
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _b;
    if (b == null) return _hata != null ? Durum.hata(_hata!, tekrar: _yukle) : const Durum.yukleniyor();
    final r = context.r;
    final gorunen = _durum.isEmpty ? _isler : _isler.where((j) => _durum.split(',').contains(j.durum)).toList();
    return RefreshIndicator.adaptive(
      onRefresh: _yukle,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Kutu(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(b.sunucu, style: gosterim(17, agirlik: FontWeight.w600)),
                        ),
                        Rozet(b.genelDurum.$1, renk: b.genelDurum.$2),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [if (b.orgAdi.isNotEmpty && !Uyg.musteri) b.orgAdi, kisaZaman(b.eklenme), if (b.olusturan.isNotEmpty) b.olusturan].join(' · '),
                      style: TextStyle(color: r.silik, fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    _ilerleme(context, b.oran, etkin: b.etkin),
                    const SizedBox(height: 6),
                    Text(
                      [
                        '${sayiYaz(b.biten)} / ${sayiYaz(b.toplam)} ileti işlendi',
                        '${b.satir} satır: ${b.olusan} oluşturuldu, ${b.reddedilen} reddedildi',
                        if (b.durumOzeti.isNotEmpty) b.durumOzeti,
                      ].join(' · '),
                      key: const ValueKey('toplu-ozet'),
                      style: TextStyle(color: r.soluk, fontSize: 13),
                    ),
                    if (b.etkin)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('Sürüyor; görünüm 5 saniyede bir yenilenir.', style: TextStyle(color: r.silik, fontSize: 12)),
                      ),
                    if (Uyg.yetki('mailboxes.manage') && _isler.any((j) => j.durum == 'failed'))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: FilledButton.tonalIcon(
                            key: const ValueKey('basarisizlari-yeniden'),
                            onPressed: () async {
                              final basarisiz = _isler.where((j) => j.durum == 'failed').toList();
                              if (await basarisizlariYenidenBaslat(context, b, basarisiz)) _yukle();
                            },
                            icon: const Icon(Simgeler.refresh, size: 18),
                            label: Text('Başarısızları yeniden başlat (${_isler.where((j) => j.durum == 'failed').length})'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (d, e) in _durumSecenekleri)
                    if (d.isEmpty || _isler.any((j) => d.split(',').contains(j.durum)))
                      ChoiceChip(label: Text(e), selected: _durum == d, onSelected: (_) => setState(() => _durum = d)),
                ],
              ),
              const SizedBox(height: 8),
              if (gorunen.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Durum.bos('Bu durumda iş yok.'))
              else
                Kutu(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < gorunen.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: r.kenar.withValues(alpha: .6)),
                        TasimaSatiri(
                          j: gorunen[i],
                          degisti: _yukle,
                          onTap: () => tasimaAc(context, gorunen[i], degisti: _yukle),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- tek taşıma ayrıntısı ----

class TasimaAyrinti extends StatefulWidget {
  const TasimaAyrinti({super.key, required this.id, this.ilk});
  final String id;
  final TasimaIsi? ilk;
  @override
  State<TasimaAyrinti> createState() => _TasimaAyrintiState();
}

class _TasimaAyrintiState extends State<TasimaAyrinti> with _CanliYenileme {
  late TasimaIsi? _j = widget.ilk;
  String? _hata;
  bool _yukleniyor = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  @override
  bool get canli => _j?.etkin ?? false;

  @override
  Future<void> sessizYenile() => _yukle();

  Future<void> _yukle() async {
    if (_yukleniyor) return;
    _yukleniyor = true;
    try {
      final j = TasimaIsi.coz(harita(await Uyg.api.get('/api/v1/migrations/${widget.id}')));
      if (mounted) {
        setState(() {
          _j = j;
          _hata = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _hata = hataMetni(e));
    } finally {
      _yukleniyor = false;
      if (mounted) canliKur();
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = _j;
    if (j == null) return _hata != null ? Durum.hata(_hata!, tekrar: _yukle) : const Durum.yukleniyor();
    final r = context.r;
    final guvenlik = switch (j.guvenlik) {
      'tls' => 'SSL/TLS',
      'starttls' => 'STARTTLS',
      _ => j.guvenlik,
    };
    return RefreshIndicator.adaptive(
      onRefresh: _yukle,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Kutu(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: TasimaSatiri(j: j, degisti: _yukle),
              ),
              const Baslik('Kaynak'),
              Kutu(
                child: Column(
                  children: [
                    BilgiSatiri('Sunucu', '${j.sunucu}:${j.port} ($guvenlik)', mono: true),
                    BilgiSatiri('Kullanıcı adı', j.kullanici, mono: true),
                    if (j.orgAdi.isNotEmpty && !Uyg.musteri) BilgiSatiri('Müşteri', j.orgAdi),
                    BilgiSatiri('Oluşturma', kisaZaman(j.eklenme)),
                    if (j.baslama != null) BilgiSatiri('Başlama', kisaZaman(j.baslama)),
                    if (j.bitis != null) BilgiSatiri('Bitiş', kisaZaman(j.bitis)),
                  ],
                ),
              ),
              if (j.topluId != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => sayfaAc(context, 'Toplu taşıma', TopluTasimaAyrinti(id: j.topluId!)),
                    icon: const Icon(Simgeler.moveDown, size: 18),
                    label: const Text('Toplu taşımayı aç'),
                  ),
                ),
              ],
              if (j.klasorler.isNotEmpty) ...[
                const Baslik('Klasörler'),
                Kutu(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    children: [
                      for (final f in j.klasorler)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  metin(f['source_name']) == metin(f['target_name']) || metin(f['target_name']).isEmpty
                                      ? metin(f['source_name'])
                                      : '${metin(f['source_name'])} → ${metin(f['target_name'])}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${sayiYaz(tamsayi(f['messages_done']))} / ${sayiYaz(tamsayi(f['messages_total']))}',
                                style: TextStyle(color: r.soluk, fontSize: 12.5),
                              ),
                              const SizedBox(width: 8),
                              Rozet(tasimaDurumlari[metin(f['status'])] ?? metin(f['status']), renk: tasimaRengi(metin(f['status']))),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
