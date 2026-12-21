## 1.7.12

**Posta — Ek yükleme ve taslak kaydı**
- Eklenen dosya hemen taslağa yüklenir; ek kartında "Yükleniyor %…", bitince "Yüklendi", başarısızsa "Yüklenemedi · Tekrar dene" görünür. Başlıkta taslak durumunun yanında yükleme yüzdesi gösterilir.
- "Taslak kaydedilemedi" artık dokununca yeniden dener; nedeni ipucu olarak görünür. (Sunucu tarafında büyük ekli isteklerin 30 saniyede kesilmesi de giderildi.)

**Posta — İleti listesi**
- Canlı yenileme, 200'den fazla ileti yüklenmiş uzun listeyi 200'e kırpıyordu: kaydırma yeri sıçrıyor, aşağıdaki seçimler kayboluyordu. Yenileme artık yalnızca baştaki iletileri günceller, gerisini ve seçimi korur.

**Yönetim**
- Kutu şifresi en az 8 karakter (sunucuyla aynı).

## 1.7.11

**Posta — Alıcı önerisini seçme (İlet / Yeni ileti / Yanıtla)**
- Kime / Bilgi / Gizli alanına ad yazınca (ör. "kadir") çıkan kişi önerisine basınca alıcı eklenmiyordu: fare ya da trackpad ile (Mac uygulaması, iPad) basıldığı anda alan odağı kaybediyor, yazılan metin geçersiz adres sayılıyor ve liste dokunuş bitmeden kapanıyordu. Öneri listesi artık alanın dokunma bölgesinin parçası; odak başka bir sebeple gitse de liste dokunuş bitene kadar kısa süre açık kalır.
- Öneri satırlarına basınca dokunma efekti görünür.
- Test: `test/adres_oneri_test.dart` (iOS/Android dokunma, macOS ve iPad fare ile İlet ekranında öneri seçimi).

## 1.7.10

**Posta — Telefonda ileti metnini seçme**
- İleti görünümünde (HTML iletiler) uzun basarak başlatılan seçim artık genişletilebilir: tutamaçlar sürüklenir, seçim sayfayı kaydırmadan uzatılır, Kopyala / Paylaş menüsü açılır. Önceden sürükleme dıştaki listeye gittiği için yalnızca dokunulan kelime seçili kalıyordu. Seçim kalkınca (boş yere dokununca) konuşma eskisi gibi kaydırılır.
- Seçilen metin her iki temada belirgin renkte görünür; tutamaçlar ana renktedir (posta, sohbet ve diğer seçilebilir metinler).

## 1.7.9

**Posta ve Yönetim — Demo kipi (App Store incelemesi) hatasız**
- Posta: demo sohbet odasında gönderilen mesaj listeye düşmüyordu. Sahte istemci gönderilen metni yok sayıp boş gövde döndürüyor, örnek mesaj kimlikleri metin olduğundan (`sm-1`) hepsi 0 sayılıyor ve yeni mesaj "zaten var" diye atılıyordu. Mesaj kimlikleri sayısal; gönderilen mesaj, oluşturulan görev ve takvim etkinliği demo oturumunda birikir ve listelerde görünür.
- Yönetim: demo kipinde Platform Ayarları telefon düzeninde çöküyordu (ActiveSync ve Boyut limitleri kartları aynı boş gövdeyi alıp aynı `ValueKey` ile çakışıyordu). `/settings`, `/activesync/settings`, `/settings/limits` için ayrı örnek veri; kartların anahtarları öneklendi.
- Her iki uygulamada demo duman testi (`test/demo_duman_test.dart`): kabuk demo istemcisiyle açılır, tüm bölümler/modüller telefon ve geniş düzende gezilir; istisna, ErrorWidget ve görünür hata metni aranır. Posta testi ileti açma, yeni ileti, sohbette mesaj gönderme, Görevler ve Takvim akışlarını da doğrular.

## 1.7.7

**Yönetim — Taşımalar: kutu başına canlı görünüm**
- Taşımalar artık "Kutular" görünümüyle açılır: her posta kutusu bir kez, en son taşımasıyla listelenir (yeniden denemeler eski denemelerin yerini alır; birden çok toplu yükleme kafa karıştırmaz). Ortaklar müşteriye göre süzer, satırda müşteri adı görünür.
- Üstte dokunulabilir sayaçlar: Sürüyor, Sırada, Duraklatıldı, Başarısız, Tamamlandı (dokununca süzer, yeniden dokununca kaldırır).
- Her satırda durum, ilerleme çubuğu, aktarılan / toplam ileti ve boyut, sürerken hız ve tahmini kalan süre, son hata (kırmızı) ve işlemler (Durdur, Sürdür, Yeniden başlat / Şifreyi düzeltip yeniden başlat).
- Süren ya da sıradaki iş varken 3 saniyede bir, yokken 30 saniyede bir yenilenir; "Son güncelleme ss:dd:sn" gösterilir. Sunucu yeniden başladığında süren işler kısa süre "Sırada" görünebilir.
- "Toplu yüklemeler" ikinci sekmede geçmiş olarak kalır.

## 1.7.6

**Yönetim — Taşımaları yeniden başlatma**
- Başarısız ya da iptal edilmiş her taşımada "Yeniden başlat" (kaynak sunucuya giriş hatasında "Şifreyi düzeltip yeniden başlat"): sunucu, port, güvenlik ve kullanıcı adı önceki işten gelir, kaynak şifresi yeniden girilir. Başarısız işin şifresi güvenlik için silindiğinden bu işler sürdürülemez; yeni taşıma açılır ve önceki denemede kopyalanan iletiler atlanır.
- Toplu taşıma ayrıntısında "Başarısızları yeniden başlat": başarısız her kutu için kullanıcı adı ve şifre (ya da "Hepsi için aynı şifre"), önce denetlenir, sonra tek seferde başlatılır; satır satır sonuç gösterilir, şifreler başlatınca ve pencere kapanınca silinir.
- Durdur yalnızca sıradaki / süren işte, Sürdür yalnızca duraklatılmış işte görünür.

## 1.7.5

**Yönetim — Taşımalar**
- Yeni "Taşımalar" bölümü (Posta Kutuları'nın altında; posta kutularını gören herkes görür). IMAP taşımalarının ilerlemesi artık uygulamadan izlenir.
- "Toplu taşımalar": müşteri, kaynak sunucu, oluşturma zamanı, satır sayıları (toplam / oluşturulan / reddedilen), ilerleme çubuğu ve toplu durum (Sürüyor, Duraklatıldı, Tamamlandı, Hatalarla tamamlandı…). Ortaklar müşteriye göre süzebilir.
- Toplu taşımaya dokununca kutu kutu işler: durum, aktarılan / toplam ileti, aktarılan boyut, son hata ve ilerleme. Süren iş varken görünüm 5 saniyede bir kendiliğinden yenilenir.
- "Tüm taşımalar": tek kutu taşımaları dahil bütün işler, durum çipleriyle (Sürenler, Duraklatıldı, Başarısız, Tamamlandı, İptal edildi).
- Posta kutusu yönetme yetkisiyle: Durdur (onaylı), duraklatılmış işte Sürdür; kaynak sunucuya giriş hatasıyla düşen işte "Şifreyi düzeltip yeniden başlat" (sunucu, port, güvenlik ve kullanıcı adı önceki işten gelir, yalnızca şifre yeniden girilir).
- Posta kutusu ayrıntısındaki taşıma satırları taşımanın ayrıntısını (klasörler, kaynak, toplu taşıma bağlantısı) açar; "Tamamlandı" durumu artık doğru gösterilir ve Sürdür yalnızca duraklatılmış işte çıkar.

## 1.7.4

**Yönetim — toplu posta kutusu oluşturma**
- Posta Kutuları › "Toplu oluştur": Excel'den kopyalanan ya da elle yazılan listeyle ("[sıra no] adres şifre [görünen ad]"; sekme, `;` ya da boşlukla ayrılmış) bir barındırma alan adında tek seferde 500'e kadar posta kutusu açılır.
- Kutu başına kota seçilir (paket varsayılanı, 512 MB – 10 GB). "Denetle" her satırı sunucuda değişiklik yapmadan sınar (geçersiz ad, şifre kuralı, yinelenen satır, var olan kutu / takma ad, paketin kutu sayısı ve depolama sınırı); kutu başı kota ve paketin kalan depolaması gösterilir.
- Sorunsuz denetimden sonra "N kutuyu oluştur" ile oluşturulur, satır satır sonuç gösterilir ve liste yenilenir. Liste yalnızca pencerenin belleğinde tutulur; tamamı oluşunca şifreli liste temizlenir.

## 1.7.3

**Görev hatırlatmaları**
- iPhone, iPad ve Mac: görevler Apple Hatırlatıcılar ile iki yönlü eşitlenir (Görevler › Hatırlatmalar ya da Ayarlar › Bildirimler › "Apple Hatırlatıcılar ile eşitle": kurulum profili CalDAV hesabını ekler; "Görevler" listesi). Son tarihi olan görevler Hatırlatıcılar'da son tarih saatinde uyarır.
- Android ve Windows: size atanan (ya da oluşturup atamadığınız) görevler için son tarihten 15 dakika önce cihaz bildirimi; uygulama kapalıyken de gelir, dokununca görev açılır (başka hesabınsa önce o hesaba geçilir). Ayarlar › Bildirimler › "Görev hatırlatmaları" ile kapatılabilir. Android 12+'da "Alarmlar ve hatırlatıcılar" izni verilmezse bildirim birkaç dakika gecikebilir.
- Görev ayrıntısında "Takvime ekle": Android'de takvim uygulamasının yeni etkinlik ekranı, Windows'ta Outlook / Takvim'e eklenecek takvim dosyası (15 dakika önce uyarılı).

## 1.7.2

- Çoklu hesap: başka bir hesaba gelen posta/sohbet bildirimine dokununca o hesaba geçilir ve ileti/oda açılır (uygulama açıkken, arka planda ya da kapalıyken; "Tüm hesaplar" görünümü açıkken de).
- Etkin hesabın bildirimi, başka bir bölüm (Sohbet, Takvim, Tüm hesaplar) açıkken de iletiyi açar.

## 1.7.1

- BogaMail'e özgü bildirim sesleri: posta için iki notalı çan, sohbet için kısa parlak ses (iPhone, Mac, Android, Windows).
- Android: posta ve sohbet için yeni sesli bildirim kanalları (eski sessiz kalmış kanal kaldırılır).
- Ayarlar › Bildirimler: "Sesi dinle" (Posta / Sohbet).

## 1.7.0

**BogaMail (posta) — masaüstü okuyucu (macOS/Windows), Outlook düzeni**
- Üstte sabit başlık bloğu (konu, gönderen, spam satırı, ekler, Biçimli/Düz metin); posta gövdesi altında kalan alanın tamamını kaplar ve kendi içinde kayar. Beyaz sayfa, sonradan uzama, iç içe kaydırma yok; fare tekerleği ve iz paneli her yerde çalışır.
- Gövde her postada aynı yerden, başlığın hemen altından başlar; postaya geçince en üstten açılır.
- Görüntüleyici iletiler arasında korunur: postalar arası geçiş anında; görseller sayfa yeniden yüklenmeden yerine oturur; açılmış postaya dönünce görselleriyle aynı hâlde anında gelir.
- Konuşma: önceki iletiler kısa satırlar; tıklanan ileti aynı tam boy alanda açılır, yanıt o iletiye gider.
- Altta sabit Yanıtla / Tümünü yanıtla / İlet çubuğu.
- Tümü / Okunmamış / Yıldızlı / Ekli sekmeleri sabit genişlikte; seçim ya da sayı değişince kaymaz.

## 1.6.4

- Posta görselleri beklemeden: sunucu yeni gelen postanın içeriğini ve görsellerini posta gelir gelmez hazırlar; uygulama görselleri hepsini beklemeden geldikçe gösterir.

## 1.6.3

- Posta içerikleri daha hızlı: sunucu açılan postaları ayrıştırılmış hâlde bellekte tutar (önyükleme sırasında da gecikme yok).
- macOS/Windows: görseller yüklenince posta gövdesi bir an kaybolup yeniden görünmez.

## 1.6.2

- macOS/Windows: posta önce kısa, kaydırma çubuklu kutuda görünüp sonra uzamıyor; ölçülünce tek seferde tam boyunda görünür.
- Okuma alanı Outlook/Gmail gibi tek hizada: başlık, spam satırı, ekler, Biçimli/Düz metin, gövde ve yanıt düğmeleri aynı sol kenardan başlar (konuşmada da).

## 1.6.1

- macOS/Windows: Gelen Kutusu'nda bazı postalar küçük kaydırmalı kutuda açılıyordu (önbellekten açılıp aynı içerikle tazelenince yükseklik ölçülmüyordu); artık her durumda tam boyunda.

## 1.6.0

**BogaMail (posta)**
- Önce yerel çalışma: görülen her şey (klasörler, listeler, iletiler, sohbet, kişiler, takvim) anında açılır; arka planda eşitlenir; internet yokken de okunur.
- Outlook gibi Giden Kutusu: çevrimdışı gönderilen iletiler ekleriyle bekler (Bekliyor / Gönderiliyor / Hata + Tekrar dene), açılıp düzenlenebilir ya da silinebilir; bağlantı gelince sırayla gider. Sunucudaki planlı ve gönderilemeyen iletiler de burada. Aynı ileti hiçbir durumda iki kez gönderilmez.
- Çevrimdışı değişiklikler (okundu, yıldız, arşiv, sil, taşı) sıraya alınır, bağlantı gelince işlenir; eşitleme göstergesinde "Çevrimdışı — son eşitleme" ve bekleyenler listesi.
- 1.5'te kaybolanlar geri geldi: Ekli iletiler, Tüm postalar, okunmamış sayıları, telefonda yanıt çubuğu. Ekler (PDF dahil) her iletide gövdenin üstünde kart; PDF/görsel/metin önizleme.
- Konuşmada önceki iletiler kararlı; açılan ileti kapanmaz, kaydırma zıplamaz.
- Masaüstü: posta gövdesi tam boyunda, tek kaydırma; geniş postalar alana sığar; gövde başlıkla hizalı.
- Spam denetimi satırı, SPF/DKIM/DMARC doğrulama çipleri, ayrıntı kutusu.
- Hesap değiştirince sağ üstte bildirim kartı.
- Taslak otomatik kaydı, planlı iletiyi düzenleme, Yazdır, takvimde Gün görünümü ve doğru takvim renkleri, kişileri vCard/CSV içe/dışa aktarma, sohbet durumunda "şu süre sonra temizle".

## 1.5.2

- Tüm hesaplar: satırdaki kutucukla seçim çalışır; seçince üstte toplu işlem çubuğu (Tümünü seç, Okundu/Okunmadı, Yıldız, Arşivle, Sil).

## 1.5.1

- macOS/Windows: HTML postalar küçük bir kutuda kesik açılıyordu; artık okuma alanının tamamını kullanır ve içerik kaydırılarak okunur.

## 1.5.0

**BogaMail (posta) — webmail ile aynı görünüm**
- Webin yazı tipi ve renkleri; liste satırı webdeki gibi: okunmamışta nokta, solda şerit ve kalın yazı, sağda tarih; konu satırının sonunda ataç, "Okundu/Okunmadı yap" ve yıldız.
- Klasör sütunu simgelere daraltılabilir (1400 px altında kendiliğinden); liste alanın %36'sı, okuma alanı daha geniş; aradaki çizgi sürüklenir.
- Okuma alanı konumu: Sağda / Altta / Kapalı (webdeki ayarla ortak).
- Konuşma: eski iletiler tek "N önceki ileti" düğmesinde, okundu işaretleri, kaydırınca üstte "Ad · saat" şeridi; konuşma gruplamasına sunucu karar verir, otomatik postalar (kodlar, bültenler) gruplanmaz.
- Geniş HTML postalar yatay kaydırma yerine alana sığdırılır; HTML gövde sağa kaymaz.

**Derleme**
- Android: işlemci başına ayrı APK (arm64 ~25 MB; eski cihazlar için -armv7); iOS/macOS derlemeleri analizi beklemeden başlar.

## 1.4.3

- Yeni posta bildirimleri: gönderen, konu ve içeriğin ilk satırları (önizleme) birlikte gösterilir; Android'de bildirim açılınca tam metin.

## 1.4.2

**BogaMail (posta) — masaüstü**
- Sol dar menünün altında Ayarlar, eşitleme durumu (renkli nokta), sürüm ve profil avatarı; menü genişlemez/taşmaz.
- Posta listesi daha geniş ve ferah; liste ile okuma alanı arası sürüklenerek ayarlanır (genişlik hatırlanır).
- Okuma alanı sadeleşti: kompakt konu ve gönderen satırı, Biçimli/Düz metin ⋯ menüsünde, içerik çerçevesiz ve tam genişlikte.
- Aynı konudaki iletiler otomatik konuşma görünümünde açılır.

## 1.4.1

- Posta listesi: fare iletinin üzerine gelince satır artık kaymıyor; işlem düğmeleri sağ üstte yüzerek belirir.

## 1.4.0

**BogaMail (posta)**
- Konuşma görünümü: eski iletiler tek satır, "N ileti daha", alıntı ve imzalar katlanır, ekler kompakt; ilk okunmamışa gider.
- Yeni tasarım: ince simge seti, daha hafif ve küçük yazılar, sık liste (ekrana daha çok ileti sığar).
- Hesap bloğu sol menünün altında; yükleme ekranı olmadan akıcı hesap geçişi (Ctrl/Cmd+1…9).
- Ayarlar gruplandı: Profil ve hesap / Posta / Uygulama; profil kartı.
- "Tüm hesaplar" sadeleşti.
- Bildirimler: izin isteme, her açılışta kayıt (tüm hesaplar), uygulama açıkken de bildirim, Mac bildirim sorunu giderildi.
- Arka planda çalışma: Android sürekli bağlantı servisi, Windows sistem tepsisi ve açılışta başlatma, Mac oturum açılınca başlatma.
- Hız: HTTP/2, resimlerin önceden yüklenmesi, sunucu resim önbelleği.

**BogaMail Yönetim**
- İnce simge seti, hafif yazılar, kullanıcı bloğu menünün altında.
- Bildirim izni, Android arka plan servisi, Windows tepsi, Mac oturum açılınca başlatma.

## 1.3.0

**BogaMail (posta)**
- "Tüm hesaplar": kayıtlı tüm hesapların postaları tek kutuda; hesap değiştirmeden okuma ve işlem, yanıtlarken otomatik hesap geçişi.
- Hesap ekleme düzeltildi: mevcut hesap kayıtlı değilse kaydetme önerilir; "Kayıtlı postalarınız" listesi ekleme ekranında.
- Hızlı açılış: yerel önbellek, önceden yükleme, tek istekte okundu işaretleme, önbellekli resimler.
- Masaüstü (macOS/Windows): web benzeri sol menü, klasör arama, sürükle-bırak taşıma, Shift/Cmd ile çoklu seçim, geniş ayarlar düzeni.
- Zengin metin düzenleyici (biçimlendirme araç çubuğu, düz metin kipi, Yüksek önem).
- Ayarlar web ile eşit: klasörler, etiket renkleri, süzgeç sıralama, IMAP taşıma, kurulum bilgileri, kayıtlı cihazlar, imza tasarımcısı.
- Canlı eşitleme göstergesi: Canlı / Bağlanıyor / geri sayım, "Şimdi eşitle".
- Renkli klasör simgeleri (Çöp, Spam, Gönderilenler…).
- Sohbet: Kişiler sekmesinde tüm iş arkadaşları ve siz; kanal/grup iletilerinde bildirim; yazarken harf yutma hatası giderildi.
- Yeni giriş ekranı.

**BogaMail Yönetim**
- Özet panelindeki okunmayan düğmeler düzeltildi.
- Masaüstü ayarlar düzeni.
- Yeni giriş ekranı.

## BogaMail 1.2.0

**1.2.0 yenilikleri**
- Sohbette dosya, fotoğraf ve kamera eki (virüs taramalı), resim önizleme
- Sohbette emoji tepkileri
- Yenilenen okuma ve yazma ekranları (konuşma görünümü, güvenlik uyarıları, ek şeridi, "Daha sonra gönder")
- Yönetim: bayi ve yönetici silme

## 1.1.0

**Yeni tasarım**
- Bogahost logosuyla yeni simgeler: BogaMail (indigo, zarf rozeti) ve BogaMail Yönetim (grafit, yeşil kontrol rozeti)
- Yeni açılış animasyonu; açık renk tema varsayılan
- Posta listesinde okunmuş/okunmamış ayrımı belirgin; üstte etiketli filtre (Tümü · Okunmamış · Yıldızlı · Ekli); anlaşılır alt gezinme
- Yönetimde yenilenen özet paneli ve tablolar

**BogaMail (posta)**
- Sohbet: kurum içi kanallar, bireysel ve grup sohbetleri, çevrimiçi durumu, anlık bildirim
- Takvim (ay/hafta/ajanda, davetler) ve Görevler (atama, yorum, e-postadan görev)
- Birden fazla hesap: hesaplar arası geçiş, hesap ekleme, "Kayıtlı postalarınız"
- Ek eklerken kamerayla fotoğraf/video çekme
- İmza düzenleyici (zengin metin, logo, değişkenler), süzgeçler, otomatik yanıt, kişiler, yönlendirme, güvenlik ayarları

**BogaMail Yönetim**
- Web panelindeki tüm bölümler (48 bölüm)
- Müşteri posta kutusuna ve müşteri/bayi paneline güvenli giriş
- Dosya yükleme/indirme, HTML önizleme, 2FA karekodu

**Genel**
- Uygulama içinden güncelleme (Android ve Windows indirip kurar; iPhone/Mac TestFlight)
- Oturumlar kendiliğinden sonlanmaz

Android APK ve Windows kurulum dosyaları bu sürümdedir; iPhone ve Mac sürümleri TestFlight'tadır.
