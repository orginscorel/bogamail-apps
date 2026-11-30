// Demo kipi duman testi: kabuk VitrinApi ile açılır, her bölüme geçilir; istisna, ErrorWidget ya da görünür hata metni olmamalı.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yonetim/ekranlar/bolumler.dart';
import 'package:yonetim/ekranlar/kabuk.dart';
import 'package:yonetim/oturum.dart';

import 'sahte_api.dart';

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
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
  }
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
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
    Intl.defaultLocale = 'tr_TR';
    SharedPreferences.setMockInitialValues({});
    await Uyg.demoBaslat();
    expect(await Uyg.yukle(), isTrue);
  });
  tearDownAll(() {
    for (final x in tasmalar.toSet()) {
      // ignore: avoid_print
      print('TAŞMA (test yazı tipi): $x');
    }
  });

  for (final b in Bolum.values) {
    for (final genis in [true, false]) {
      testWidgets('demo bölüm ${b.name} ${genis ? 'geniş' : 'telefon'}', (t) async {
        ekranBoyutu(t, genis ? const Size(1600, 1000) : const Size(390, 844));
        tasmaSuzgeci();
        await t.pumpWidget(testUygulamasi(const Kabuk()));
        await bekle(t, 6);
        bolumIstegi.value = b;
        await bekle(t);
        kontrol(t, b.name);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
