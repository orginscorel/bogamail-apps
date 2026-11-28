// Toplu taşımada başarısız kutuları yeniden başlatma: her kutu için kaynak şifresi (ya da hepsine aynı şifre)
// girilir, bellekte CSV kurulur ve POST /api/v1/migrations/bulk {organization_id, host, port, security, csv, dry_run}
// ile önce denetlenir, sonra başlatılır (sunucu: migration_bulk.go). Başarısız işin şifresi sunucuda silindiği için
// sürdürülemez; yeni iş açılır ve önceki denemede kopyalanan iletiler atlanır. Şifreler hiçbir yere yazılmaz,
// pencere kapanınca ve başlatınca silinir.

import 'package:boga_ortak/boga_ortak.dart';
import 'package:flutter/material.dart';

import '../oturum.dart';
import '../ortak/simgeler.dart';
import '../veri/json.dart';
import 'tasimalar.dart';

/// CSV alanı: her zaman tırnak içinde, içteki tırnak ikilenir (virgül, noktalı virgül, tırnak içeren şifreler için).
String csvAlani(String v) => '"${v.replaceAll('"', '""')}"';

/// mailbox_address, source_username, source_password satırları (başlık satırıyla: sunucu ayırıcıyı ondan anlar).
String tasimaCsv(Iterable<(String, String, String)> satirlar) => [
  'mailbox_address,source_username,source_password',
  for (final (a, k, s) in satirlar) [a, k, s].map(csvAlani).join(','),
].join('\n');

/// Pencereyi açar; en az bir taşıma başlatıldıysa true.
Future<bool> basarisizlariYenidenBaslat(BuildContext context, TopluTasima b, List<TasimaIsi> isler) async {
  final dar = MediaQuery.sizeOf(context).width < 700;
  final govde = BasarisizlariYenidenBaslat(toplu: b, isler: isler);
  final v = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => dar
        ? Dialog.fullscreen(child: govde)
        : Dialog(
            insetPadding: const EdgeInsets.all(24),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 720, maxHeight: MediaQuery.sizeOf(c).height - 48),
              child: govde,
            ),
          ),
  );
  return v ?? false;
}

class BasarisizlariYenidenBaslat extends StatefulWidget {
  const BasarisizlariYenidenBaslat({super.key, required this.toplu, required this.isler});
  final TopluTasima toplu;

  /// Başarısız işler.
  final List<TasimaIsi> isler;
  @override
  State<BasarisizlariYenidenBaslat> createState() => _BasarisizlariYenidenBaslatState();
}

class _Satir {
  _Satir(this.j) : kullanici = TextEditingController(text: j.kullanici);
  final TasimaIsi j;
  final TextEditingController kullanici;
  final sifre = TextEditingController();
  bool dahil = true;
}

class _BasarisizlariYenidenBaslatState extends State<BasarisizlariYenidenBaslat> {
  late final _sunucu = TextEditingController(text: widget.toplu.sunucu);
  final _ortak = TextEditingController();
  late final _satirlar = [for (final j in widget.isler) _Satir(j)];
  bool _ayniSifre = false;
  String? _mesgul; // denetle | baslat
  String? _hata;
  Map<String, dynamic>? _sonuc;
  bool _baslatildi = false;

  @override
  void dispose() {
    _sifreleriSil();
    _sunucu.dispose();
    _ortak.dispose();
    for (final s in _satirlar) {
      s.kullanici.dispose();
      s.sifre.dispose();
    }
    super.dispose();
  }

  void _sifreleriSil() {
    _ortak.clear();
    for (final s in _satirlar) {
      s.sifre.clear();
    }
  }

  void _degisti() => setState(() {
    _sonuc = null;
    _hata = null;
  });

  List<_Satir> get _secili => _satirlar.where((s) => s.dahil).toList();

  String _sifre(_Satir s) => _ayniSifre ? _ortak.text : s.sifre.text;

  /// Yerel sorun (sunucuya gitmeden): boş kullanıcı adı / şifre, satır sonu.
  String? _yerelHata(_Satir s) {
    if (s.kullanici.text.trim().isEmpty) return 'Kullanıcı adı yok';
    final p = _sifre(s);
    if (p.isEmpty) return 'Şifre yok';
    if (p.contains('\n') || p.contains('\r')) return 'Şifre satır sonu içeremez';
    return null;
  }

  Future<void> _calistir(bool deneme) async {
    final secili = _secili;
    setState(() {
      _mesgul = deneme ? 'denetle' : 'baslat';
      _hata = null;
    });
    try {
      final v = harita(
        await Uyg.api.post('/api/v1/migrations/bulk', {
          'organization_id': widget.toplu.orgId,
          'host': _sunucu.text.trim(),
          'port': widget.toplu.port,
          'security': widget.toplu.guvenlik,
          'csv': tasimaCsv([for (final s in secili) (s.j.kutuAdresi, s.kullanici.text.trim(), _sifre(s))]),
          'dry_run': deneme,
        }),
      );
      if (!mounted) return;
      setState(() => _sonuc = v);
      if (!deneme) {
        final n = tamsayi(v['created']);
        if (n > 0) {
          _baslatildi = true;
          bildir('$n taşıma yeniden başlatıldı', tur: MesajTur.basari);
        }
        _sifreleriSil();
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
    final b = widget.toplu;
    final secili = _secili;
    final yerel = {for (final s in secili) s: _yerelHata(s)}..removeWhere((_, v) => v == null);
    final sonuc = _sonuc;
    final denendi = sonuc != null && sonuc['dry_run'] == true;
    final gecerli = denendi ? tamsayi(sonuc['valid']) : 0;
    final satirSonucu = {for (final x in haritalar(sonuc?['rows'])) metin(x['mailbox_address']).toLowerCase(): x};
    final denetlenebilir = _mesgul == null && secili.isNotEmpty && yerel.isEmpty && _sunucu.text.trim().isNotEmpty;
    final baslatilabilir = _mesgul == null && denendi && gecerli > 0;
    final guvenlik = b.guvenlik == 'starttls' ? 'STARTTLS' : (b.guvenlik == 'tls' ? 'SSL/TLS' : b.guvenlik);
    Widget yukleniyor() => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));

    final govde = ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      children: [
        Text(
          'Başarısız işlerin kaynak şifresi güvenlik için silindiğinden sürdürülemez; her kutu için şifre yeniden girilir ve yeni taşıma '
          'başlatılır. Önceki denemede kopyalanan iletiler yeniden kopyalanmaz, atlanır.',
          style: TextStyle(color: r.soluk, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _sunucu,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Kaynak IMAP sunucusu', isDense: true),
                onChanged: (_) => _degisti(),
              ),
            ),
            const SizedBox(width: 10),
            Text('${b.port} · $guvenlik', style: TextStyle(color: r.silik, fontSize: 12.5)),
          ],
        ),
        const SizedBox(height: 4),
        SwitchListTile.adaptive(
          key: const ValueKey('ayni-sifre'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Hepsi için aynı şifre'),
          value: _ayniSifre,
          onChanged: (v) {
            _ayniSifre = v;
            _degisti();
          },
        ),
        if (_ayniSifre)
          TextField(
            key: const ValueKey('ortak-sifre'),
            controller: _ortak,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'Kaynak şifresi (tüm kutular)', isDense: true),
            onChanged: (_) => _degisti(),
          ),
        const SizedBox(height: 8),
        for (final s in _satirlar) _satir(s, yerel[s], satirSonucu[s.j.kutuAdresi.toLowerCase()], sonuc),
        if (yerel.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${yerel.length} kutuda ${yerel.values.toSet().join(' / ').toLowerCase()}',
              key: const ValueKey('yeniden-eksik'),
              style: TextStyle(color: r.silik, fontSize: 12.5),
            ),
          ),
        if (_hata != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _hata!,
              key: const ValueKey('yeniden-hata'),
              style: const TextStyle(color: Marka.gul),
            ),
          ),
        if (sonuc != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              denendi
                  ? '$gecerli taşıma başlatılmaya hazır, ${tamsayi(sonuc['rejected'])} satırda sorun var'
                  : '${tamsayi(sonuc['created'])} taşıma başlatıldı, ${tamsayi(sonuc['rejected'])} satır başlatılmadı',
              key: const ValueKey('yeniden-ozet'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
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
                child: Text('Başarısızları yeniden başlat', style: gosterim(19, agirlik: FontWeight.w600)),
              ),
              IconButton(
                key: const ValueKey('yeniden-kapat'),
                tooltip: 'Kapat',
                onPressed: _mesgul == 'baslat' ? null : () => Navigator.pop(context, _baslatildi),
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
                key: const ValueKey('yeniden-denetle'),
                onPressed: denetlenebilir ? () => _calistir(true) : null,
                icon: _mesgul == 'denetle' ? yukleniyor() : const Icon(Simgeler.verifiedUser, size: 18),
                label: const Text('Denetle'),
              ),
              FilledButton.icon(
                key: const ValueKey('yeniden-baslat'),
                onPressed: baslatilabilir ? () => _calistir(false) : null,
                icon: _mesgul == 'baslat' ? yukleniyor() : const Icon(Simgeler.playCircleOutline, size: 18),
                label: Text(denendi && gecerli > 0 ? '$gecerli taşımayı başlat' : 'Başlat'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _satir(_Satir s, String? yerelHata, Map<String, dynamic>? x, Map<String, dynamic>? sonuc) {
    final r = context.r;
    final durum = metin(x?['status']);
    final (sonucMetni, renk) = switch (durum) {
      'ok' => ('Hazır', Marka.zumrut),
      'created' => ('Başlatıldı', Marka.zumrut),
      'error' => (metin(x?['error'], 'Hata'), Marka.gul),
      _ => ('', Marka.gul),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Checkbox(
                key: ValueKey('dahil-${s.j.id}'),
                value: s.dahil,
                onChanged: (v) {
                  s.dahil = v ?? false;
                  _degisti();
                },
              ),
              Expanded(
                child: Text(
                  s.j.kutuAdresi,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
              ),
            ],
          ),
          if (s.j.sonHata.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 48, bottom: 4),
              child: Text(
                s.j.sonHata,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: r.silik, fontSize: 12),
              ),
            ),
          if (s.dahil)
            Padding(
              padding: const EdgeInsets.only(left: 48),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: s.kullanici,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Kaynak kullanıcı adı', isDense: true),
                      onChanged: (_) => _degisti(),
                    ),
                  ),
                  if (!_ayniSifre)
                    SizedBox(
                      width: 260,
                      child: TextField(
                        key: ValueKey('sifre-${s.j.id}'),
                        controller: s.sifre,
                        obscureText: true,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: const InputDecoration(labelText: 'Kaynak şifresi', isDense: true),
                        onChanged: (_) => _degisti(),
                      ),
                    ),
                ],
              ),
            ),
          if (s.dahil && sonucMetni.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 48, top: 4),
              child: Text(
                sonucMetni,
                key: ValueKey('sonuc-${s.j.id}'),
                style: TextStyle(color: renk, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }
}
