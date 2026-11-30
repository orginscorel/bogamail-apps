// Demo kipi duman testi: kabuk VitrinApi ile açılır, modüller gezilir; istisna, ErrorWidget ya da görünür hata metni olmamalı.
import 'dart:io';

import 'package:boga_ortak/boga_ortak.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:posta/ekranlar/kabuk.dart';
import 'package:posta/ekranlar/sohbet/sohbet_odasi.dart';
import 'package:posta/oturum.dart';
import 'package:posta/veri/baglanti.dart';
import 'package:posta/veri/durum.dart';
import 'package:posta/veri/kuyruk.dart';
import 'package:posta/veri/onbellek.dart';
import 'package:posta/veri/onyukleme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hataIzleri = ['hata oluştu', 'alınamadı', 'yüklenemedi', 'ulaşılamıyor', 'başarısız oldu', 'İşlem başarısız', 'Beklenmeyen', 'Bir hata', 'Hata:'];
final tasmalar = <String>[];

void tasmaSuzgeci() {
  final eski = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.exceptionAsString().contains('overflowed')) {
      tasmalar.add(d.exceptionAsString());
      return;
    }
    eski?.call(d);
  };
  addTearDown(() => FlutterError.onError = eski);
}

Future<void> bekle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 80));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
  }
}

/// Açık sayfayı kapatır (geri düğmesi düzene göre değiştiğinden gezgin üzerinden).
Future<void> geri(WidgetTester t) async {
  await t.runAsync(() async => kokGezgin.currentState?.maybePop());
  await bekle(t, 6);
}

void kontrol(WidgetTester t, String ad) {
  final e = t.takeException();
  expect(e, isNull, reason: '$ad: istisna: $e');
  expect(find.byType(ErrorWidget), findsNothing, reason: '$ad: ErrorWidget');
  for (final iz in _hataIzleri) {
    expect(find.textContaining(iz, findRichText: true), findsNothing, reason: '$ad: "$iz" görünüyor');
  }
}

void main() {
  late Directory kok;
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
    Onyukleme.etkin = false;
    SharedPreferences.setMockInitialValues({});
    kok = Directory.systemTemp.createTempSync('demo_duman_');
    Onbellek.kok = () async => kok;
    Kabuk.acilisBildirimi = () async => null;
    await Uyg.demoBaslat();
    Uyg.api.ulasilabilirlik = Baglanti.ben.bildir;
    expect(await Uyg.yukle(), isTrue);
  });
  setUp(() {
    IslemKuyrugu.ben.sifirla();
    Baglanti.ben.testSifirla();
    PostaDurum.ben.sifirla();
  });
  tearDownAll(() {
    Onbellek.ben.testSifirla();
    kok.deleteSync(recursive: true);
    for (final x in tasmalar.toSet()) {
      // ignore: avoid_print
      print('TAŞMA (test yazı tipi): $x');
    }
  });

  for (final genis in [true, false]) {
    testWidgets('demo kabuk ve modüller ${genis ? 'geniş' : 'telefon'}', (t) async {
      t.view.physicalSize = genis ? const Size(1600, 1000) : const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      tasmaSuzgeci();
      await t.pumpWidget(MaterialApp(theme: temaKur(Brightness.light), navigatorKey: kokGezgin, scaffoldMessengerKey: kokMesaj, home: const Kabuk()));
      await bekle(t);
      kontrol(t, 'kabuk');
      for (final m in Modul.values) {
        final f = find.text(m.ad);
        if (f.evaluate().isEmpty) {
          // ignore: avoid_print
          print('modül düğmesi yok: ${m.ad} (${genis ? 'geniş' : 'telefon'})');
          continue;
        }
        await t.tap(f.first, warnIfMissed: false);
        await bekle(t);
        kontrol(t, m.ad);
      }
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('demo akışlar: ileti aç, yeni ileti, sohbette yaz, görevler', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    tasmaSuzgeci();
    await t.pumpWidget(MaterialApp(theme: temaKur(Brightness.light), navigatorKey: kokGezgin, scaffoldMessengerKey: kokMesaj, home: const Kabuk()));
    await bekle(t);
    // İleti aç
    final konu = find.textContaining('DNS kaydı güncellemesi');
    expect(konu, findsWidgets, reason: 'gelen kutusunda örnek ileti yok');
    await t.tap(konu.first, warnIfMissed: false);
    await bekle(t);
    kontrol(t, 'ileti okuyucu');
    expect(find.textContaining('yayılma'), findsWidgets, reason: 'ileti gövdesi görünmüyor');
    await geri(t);
    // Yeni ileti
    final yeni = find.byTooltip('Yeni ileti (C)');
    if (yeni.evaluate().isNotEmpty) {
      await t.tap(yeni.first, warnIfMissed: false);
      await bekle(t);
      kontrol(t, 'yeni ileti');
      expect(find.byKey(const ValueKey('gonder')), findsOneWidget);
      await geri(t);
    }
    // Sohbet
    await t.tap(find.text('Sohbet').first, warnIfMissed: false);
    await bekle(t);
    await t.tap(find.textContaining('Operasyon ekibi').first, warnIfMissed: false);
    await bekle(t);
    kontrol(t, 'sohbet odası');
    final once = find.byType(MesajBalonu).evaluate().length;
    expect(once, greaterThan(0), reason: 'odada örnek mesaj yok');
    await t.enterText(find.byKey(const ValueKey('sohbet-yaz')), 'Demo deneme mesajı');
    await t.pump();
    await t.tap(find.byKey(const ValueKey('sohbet-gonder')));
    await bekle(t);
    kontrol(t, 'sohbet gönder');
    expect(find.byType(MesajBalonu).evaluate().length, once + 1, reason: 'gönderilen sohbet mesajı balonu eklenmedi');
    await geri(t);
    // Görevler ve Takvim
    for (final m in ['Görevler', 'Takvim']) {
      await t.tap(find.text(m).first, warnIfMissed: false);
      await bekle(t);
      kontrol(t, m);
    }
    await t.pumpWidget(const SizedBox());
  });
}
