// Toplu posta kutusu oluşturma (web: components/admin/bulk-mailbox-dialog.tsx; sunucu: mailbox_bulk.go).
// Her satıra "[sıra no] adres şifre [görünen ad]" (sekme, ';' ya da boşlukla ayrılmış; Excel'den yapıştırılabilir).
// Önce denetlenir (POST /api/v1/mailboxes/bulk dry_run), sorunsuzsa oluşturulur. Liste yalnız bu pencerenin
// belleğindedir; şifreler hiçbir yere yazılmaz, günlüğe düşmez, sunucu geri göndermez.

import 'package:boga_ortak/boga_ortak.dart';
import 'package:flutter/material.dart';

import '../oturum.dart';
import '../ortak/secimler.dart';
import '../ortak/simgeler.dart';
import '../veri/json.dart';
import '../veri/modeller.dart';

const enFazlaTopluKutu = 500;

/// Kutu başına kota seçenekleri (0 = paket varsayılanı).
const topluKotalar = <(int, String)>[
  (0, 'Paket varsayılanı'),
  (512 << 20, '512 MB'),
  (1 << 30, '1 GB'),
  (2 << 30, '2 GB'),
  (3 << 30, '3 GB'),
  (5 << 30, '5 GB'),
  (10 << 30, '10 GB'),
];

/// Listenin bir satırı. [satir]: metindeki satır numarası.
class TopluSatir {
  const TopluSatir({required this.satir, required this.yerel, required this.sifre, this.ad = '', this.hata});
  final int satir;
  final String yerel;
  final String sifre;
  final String ad;
  final String? hata;

  Map<String, String> get govde => {'local_part': yerel, 'password': sifre, 'display_name': ad};

  // Şifre hiçbir zaman metne dönüşmez (hata ayıklama çıktısı, günlük).
  @override
  String toString() => 'TopluSatir($satir, $yerel${hata == null ? '' : ', $hata'})';
}

final _siraNo = RegExp(r'^\d+[.)]?$');

/// Yapıştırılan listeyi çözer (web parseMailboxList ile aynı kurallar). [alanlar]: seçili alan adının yazılışları
/// (ASCII ve Unicode); adresin alanı bunlardan biri olmalı. Kullanıcı adı küçük harfe çevrilir.
List<TopluSatir> topluListeCoz(String metin, {Iterable<String> alanlar = const []}) {
  final kabul = {
    for (final a in alanlar)
      if (a.trim().isNotEmpty) a.trim().toLowerCase(),
  };
  final out = <TopluSatir>[];
  final satirlar = metin.split(RegExp(r'\r?\n'));
  for (var i = 0; i < satirlar.length; i++) {
    final satir = satirlar[i].trim();
    if (satir.isEmpty) continue;
    final ham = satir.contains('\t') ? satir.split('\t') : (satir.contains(';') ? satir.split(';') : satir.split(RegExp(r'\s+')));
    var p = ham.map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    if (p.length > 2 && _siraNo.hasMatch(p[0])) p = p.sublist(1);
    final adres = p.isNotEmpty ? p[0] : '';
    final sifre = p.length > 1 ? p[1] : '';
    final ad = p.length > 2 ? p.sublist(2).join(' ') : '';
    final at = adres.lastIndexOf('@');
    final yerel = (at >= 0 ? adres.substring(0, at) : adres).toLowerCase();
    String? hata;
    if (at >= 0 && kabul.isNotEmpty && !kabul.contains(adres.substring(at + 1).toLowerCase())) {
      hata = 'Alan adı ${kabul.last} değil';
    } else if (sifre.isEmpty) {
      hata = 'Şifre yok';
    }
    out.add(TopluSatir(satir: i + 1, yerel: yerel, sifre: sifre, ad: ad, hata: hata));
  }
  return out;
}

/// Sunucunun satır sonucu.
class TopluSonucSatiri {
  TopluSonucSatiri({required this.sira, required this.adres, required this.tamam, this.hata = ''});
  final int sira;
  final String adres;
  final bool tamam;
  final String hata;
  factory TopluSonucSatiri.coz(Map<String, dynamic> m) =>
      TopluSonucSatiri(sira: tamsayi(m['line']), adres: metin(m['address']), tamam: m['ok'] == true, hata: metin(m['error']));
}

class TopluSonuc {
  TopluSonuc({
    required this.deneme,
    this.hazir = 0,
    this.olusan = 0,
    this.basarisiz = 0,
    this.uyari = '',
    this.kota,
    this.kalanDepolama,
    this.satirlar = const [],
  });
  final bool deneme;
  final int hazir, olusan, basarisiz;
  final String uyari;
  final int? kota, kalanDepolama;
  final List<TopluSonucSatiri> satirlar;
  factory TopluSonuc.coz(Map<String, dynamic> m) => TopluSonuc(
    deneme: m['dry_run'] == true,
    hazir: tamsayi(m['ready']),
    olusan: tamsayi(m['created']),
    basarisiz: tamsayi(m['failed']),
    uyari: metin(m['warning']),
    kota: tamsayiYa(m['quota_bytes']),
    kalanDepolama: tamsayiYa(m['storage_left_bytes']),
    satirlar: haritalar(m['items']).map(TopluSonucSatiri.coz).toList(),
  );
}

/// "Toplu oluştur" penceresini açar; en az bir kutu oluşturulduysa true.
Future<bool> topluKutuOlustur(BuildContext context, {String? orgId, AlanAdi? alan}) async {
  final dar = MediaQuery.sizeOf(context).width < 700;
  final v = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => dar
        ? Dialog.fullscreen(
            child: TopluKutuPenceresi(orgId: orgId, alan: alan),
          )
        : Dialog(
            insetPadding: const EdgeInsets.all(24),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 760, maxHeight: MediaQuery.sizeOf(c).height - 48),
              child: TopluKutuPenceresi(orgId: orgId, alan: alan),
            ),
          ),
  );
  return v ?? false;
}

class TopluKutuPenceresi extends StatefulWidget {
  const TopluKutuPenceresi({super.key, this.orgId, this.alan});
  final String? orgId;
  final AlanAdi? alan;
  @override
  State<TopluKutuPenceresi> createState() => _TopluKutuPenceresiState();
}

class _TopluKutuPenceresiState extends State<TopluKutuPenceresi> {
  late AlanAdi? _alan = widget.alan;
  int _kota = 0;
  final _metin = TextEditingController();
  TopluSonuc? _sonuc;
  String? _hata;
  String? _mesgul; // denetle | olustur
  bool _olustu = false;

  @override
  void dispose() {
    _metin.dispose();
    super.dispose();
  }

  List<TopluSatir> get _satirlar => topluListeCoz(_metin.text, alanlar: [?_alan?.ad, ?_alan?.unicodeAd]);

  void _degisti() => setState(() {
    _sonuc = null;
    _hata = null;
  });

  Future<void> _calistir(bool deneme, List<TopluSatir> satirlar) async {
    setState(() {
      _mesgul = deneme ? 'denetle' : 'olustur';
      _hata = null;
    });
    try {
      final v = await Uyg.api.post('/api/v1/mailboxes/bulk', {
        'domain_id': _alan!.id,
        'dry_run': deneme,
        'quota_bytes': _kota,
        'items': [for (final s in satirlar) s.govde],
      });
      final s = TopluSonuc.coz(harita(v));
      if (!mounted) return;
      setState(() => _sonuc = s);
      if (!deneme) {
        if (s.olusan > 0) {
          _olustu = true;
          bildir('${s.olusan} posta kutusu oluşturuldu', tur: MesajTur.basari);
        }
        // Tamamı oluştuysa şifreli liste bellekte kalmasın.
        if (s.basarisiz == 0) _metin.clear();
      }
    } on ApiHata catch (e) {
      if (mounted) setState(() => _hata = e.mesaj);
    } catch (e) {
      if (mounted) setState(() => _hata = hataMetni(e));
    } finally {
      if (mounted) setState(() => _mesgul = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = context.r;
    final satirlar = _satirlar;
    final yerelHatalar = satirlar.where((s) => s.hata != null).toList();
    final cok = satirlar.length > enFazlaTopluKutu;
    final sonuc = _sonuc;
    final denetlendi = sonuc != null && sonuc.deneme;
    final olusturulabilir = denetlendi && sonuc.hazir > 0 && sonuc.basarisiz == 0 && _mesgul == null;
    final denetlenebilir = _alan != null && satirlar.isNotEmpty && yerelHatalar.isEmpty && !cok && _mesgul == null;
    Widget yukleniyor() => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));

    final govde = ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      children: [
        Text(
          'Her satıra adres (ya da yalnızca kullanıcı adı) ve şifre yazın; Excel\'den kopyalayıp yapıştırabilirsiniz. Baştaki sıra numarası ve isteğe '
          'bağlı üçüncü sütun (görünen ad) tanınır. Önce denetlenir, sonra oluşturulur.',
          style: TextStyle(color: r.soluk, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 14),
        SecimAlani(
          etiket: 'Alan adı',
          deger: _alan == null ? null : [_alan!.gorunenAd, if (!Uyg.musteri && _alan!.orgAdi.isNotEmpty) _alan!.orgAdi].join(' — '),
          onTap: () async {
            final d = await alanSec(context, orgId: widget.orgId);
            if (d != null) {
              _alan = d;
              _degisti();
            }
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: const ValueKey('toplu-kota'),
          initialValue: _kota,
          decoration: const InputDecoration(labelText: 'Kutu başına kota'),
          items: [for (final (b, e) in topluKotalar) DropdownMenuItem(value: b, child: Text(e))],
          onChanged: (v) {
            _kota = v ?? 0;
            _degisti();
          },
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('toplu-liste'),
          controller: _metin,
          minLines: 6,
          maxLines: 12,
          keyboardType: TextInputType.multiline,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          smartDashesType: SmartDashesType.disabled,
          smartQuotesType: SmartQuotesType.disabled,
          textCapitalization: TextCapitalization.none,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.35),
          decoration: const InputDecoration(
            labelText: 'Liste',
            alignLabelWithHint: true,
            hintText: '1\tali@ornek.com.tr\tSifre-12345\n2\tayse@ornek.com.tr\tBaska-Sifre-9',
          ),
          onChanged: (_) => _degisti(),
        ),
        const SizedBox(height: 6),
        Text(
          [
            '${satirlar.length} satır',
            if (yerelHatalar.isNotEmpty) '${yerelHatalar.length} satırda sorun',
            if (cok) 'tek seferde en fazla $enFazlaTopluKutu',
          ].join(' · '),
          key: const ValueKey('toplu-sayac'),
          style: TextStyle(color: yerelHatalar.isNotEmpty || cok ? Marka.gul : r.silik, fontSize: 12),
        ),
        for (final s in yerelHatalar.take(10))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Satır ${s.satir} (${s.yerel.isEmpty ? '?' : s.yerel}): ${s.hata}', style: const TextStyle(color: Marka.gul, fontSize: 13)),
          ),
        if (_hata != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _hata!,
              key: const ValueKey('toplu-hata'),
              style: const TextStyle(color: Marka.gul),
            ),
          ),
        if (sonuc != null) ...[const SizedBox(height: 14), _sonucKutusu(sonuc, satirlar)],
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text('Toplu posta kutusu oluştur', style: gosterim(19, agirlik: FontWeight.w600)),
              ),
              IconButton(
                key: const ValueKey('toplu-kapat'),
                tooltip: 'Kapat',
                onPressed: _mesgul == 'olustur' ? null : () => Navigator.pop(context, _olustu),
                icon: const Icon(Simgeler.close),
              ),
            ],
          ),
        ),
        Flexible(child: govde),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('toplu-denetle'),
                onPressed: denetlenebilir ? () => _calistir(true, satirlar) : null,
                icon: _mesgul == 'denetle' ? yukleniyor() : const Icon(Simgeler.verifiedUser, size: 18),
                label: const Text('Denetle'),
              ),
              FilledButton.icon(
                key: const ValueKey('toplu-olustur-dugmesi'),
                onPressed: olusturulabilir ? () => _calistir(false, satirlar) : null,
                icon: _mesgul == 'olustur' ? yukleniyor() : const Icon(Simgeler.playlistAddCheck, size: 18),
                label: Text(denetlendi && sonuc.hazir > 0 ? '${sonuc.hazir} kutuyu oluştur' : 'Oluştur'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sonucKutusu(TopluSonuc s, List<TopluSatir> satirlar) {
    final r = context.r;
    final temiz = s.basarisiz == 0;
    String boyut(int? b) => b == null ? '' : boyutYaz(b);
    return Container(
      key: const ValueKey('toplu-sonuc'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: r.kenar),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(temiz ? Simgeler.checkCircle : Simgeler.warningAmber, size: 18, color: temiz ? Marka.zumrut : Marka.kehribar),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.deneme
                      ? '${s.hazir} kutu oluşturulmaya hazır, ${s.basarisiz} satırda sorun var'
                      : '${s.olusan} kutu oluşturuldu, ${s.basarisiz} satır oluşturulmadı',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (s.deneme && s.kota != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Kutu başı ${boyut(s.kota)}${s.kalanDepolama == null ? '' : ' · paketin kalan depolaması ${boyut(s.kalanDepolama)}'}',
                style: TextStyle(color: r.soluk, fontSize: 13),
              ),
            ),
          if (s.deneme && !temiz)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Sorunlu satırları düzeltin ya da listeden çıkarın, sonra yeniden denetleyin.', style: TextStyle(color: r.soluk, fontSize: 13)),
            ),
          if (s.uyari.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(s.uyari, style: const TextStyle(color: Marka.kehribar, fontSize: 13)),
            ),
          const SizedBox(height: 8),
          for (final x in s.satirlar)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      // Sunucunun sıra numarası gönderilen satırlar içindedir; metindeki satıra çevrilir.
                      '${x.sira >= 1 && x.sira <= satirlar.length ? satirlar[x.sira - 1].satir : x.sira}',
                      style: TextStyle(color: r.silik, fontSize: 12, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(x.adres, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: Text(
                      x.tamam ? (s.deneme ? 'Hazır' : 'Oluşturuldu') : x.hata,
                      style: TextStyle(color: x.tamam ? Marka.zumrut : Marka.gul, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
