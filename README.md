# Kampüs Rehberi

Görme engelli öğrenciler için **sesli**, **internetsiz** ve **bina içinde** çalışan bir yönlendirme uygulaması.
GPS kullanmaz. Telefonun **adım sayarı** ve **pusulasıyla** çalışır, harita da yürüyerek çıkarılır.

## Nasıl çalışır?

| Mod | Kim kullanır | Ne yapar |
|---|---|---|
| **Kayıt modu** | Gören bir gönüllü | Yürür. Uygulama adımları ve yönü kaydederek haritayı kendisi çizer. Derslik kapılarında, merdivenlerde ve dönüşlerde durup nokta eklenir. |
| **Bir yere git** | Görme engelli kullanıcı | Kullanıcı "Neredesin?" ve "Nereye?" sorularını sesle cevaplar. Uygulama en kısa yolu bulur (Dijkstra) ve sesli tarif verir: "Sağa dön… Tamam, 18 adım düz yürü… Z-01 önündesin… Hedefe ulaştın." |
| **Harita** | Herkes | Harita JSON olarak paylaşılabilir. Başka bir fakülte ya da üniversite kendi haritasını kaydedip içe aktarabilir (**modüler** yapı). |

### Konum doğruluğu nasıl sağlanıyor?
1. **Pusula kontrolü:** Yürümeye başlamadan önce kullanıcının doğru yöne döndüğü pusulayla doğrulanır. Yoldan sapınca "Biraz sola yönel" uyarısı verilir.
2. **Metre cinsinden harita:** Harita adım sayısıyla değil metreyle saklanır. Her kullanıcı kendi adım uzunluğunu ölçer (Ayarlar → Yürüyerek ölç).
3. **"Buradayım" düğmesi:** Adım sayısında hata birikirse kullanıcı bir kapıya/dönüşe vardığında dokunur ve sayaç sıfırlanır.
4. **Dokunsal ipuçları:** Her yere "Kapının sağında yangın tüpü var" gibi bir ipucu eklenebilir. Uygulama bunu varışta okur, kullanıcı da doğru yerde olduğunu teyit eder.

## Kurulum (Windows / macOS)

Bilgisayarında Flutter ve Android Studio kurulu olmalı (`flutter doctor` komutu hata vermemeli).

```bash
# 1) Boş bir Flutter projesi oluştur
flutter create --platforms=android kampus_rehberi
cd kampus_rehberi

# 2) Bu klasördeki şu dosya ve klasörleri yeni projenin içine kopyala (üzerine yaz):
#    lib/   assets/   test/   pubspec.yaml
#    android_ayarlari/AndroidManifest.xml  →  android/app/src/main/AndroidManifest.xml

# 3) Paketleri indir
flutter pub get

# 4) Testleri çalıştır (rota ve ses eşleştirme mantığı)
flutter test

# 5) Telefonu USB ile bağla (Geliştirici seçenekleri → USB hata ayıklama açık) ve çalıştır
flutter run
```

`flutter pub get` sürüm hatası verirse şunu çalıştır: `flutter pub upgrade --major-versions`

### Telefonda kontrol edilecekler
- **Ayarlar → Erişilebilirlik → Metin okuma çıktısı:** Tercih edilen motor *Google Konuşma Hizmetleri*, dil **Türkçe** olmalı.
- Sesli komutun internetsiz çalışması için: Google uygulaması → Ayarlar → Ses → Çevrimdışı konuşma tanıma → **Türkçe** paketini indir.
- İlk açılışta mikrofon izni istenir, **İzin ver** seçilmeli.

## Haritayı çıkarma (kayıt rehberi)

1. Ayarlar'dan **adım uzunluğunu ölç** (ör. 10 metrelik bir koridoru yürü).
2. **Kayıt modu → Yeni bir yerden başla** → "Ana Giriş".
3. Telefonu **önünde, ekran yukarı bakacak şekilde düz** tut ve normal hızda yürü.
4. Her derslik kapısında dur → **Yer ekle** → adını yaz (ör. "Z-14 Dersliği"). Diğer adlarına "z on dört" ekle, istersen dokunsal ipucu da yaz.
5. Koridor dönünce dur → **Dönüş noktası**.
6. Daha önce kaydettiğin bir yere geri geldiysen → **Kayıtlı yere vardım** (haritadaki yollar birbirine bağlanır).
7. Yanlış yaptıysan → **Geri al**.

> İpucu: Bina içindeki çelik yapılar pusulayı biraz saptırabilir. Ama harita aynı koridorda kaydedildiği için aynı sapma kayıt sırasında da olur ve büyük ölçüde birbirini götürür.

## Proje yapısı

```
lib/
  main.dart                     Uygulama + yüksek kontrastlı tema
  app_services.dart             Servisler (tek örnek)
  models/campus_map.dart        Harita modeli: noktalar + yollar (graf), JSON
  services/
    motion_service.dart         Adım algılama + eğim düzeltmeli pusula
    route_planner.dart          Dijkstra en kısa yol
    guidance_controller.dart    Sesli yönlendirme mantığı
    tts_service.dart            Metinden sese (Türkçe)
    speech_service.dart         Sesten metne (Türkçe)
    map_repository.dart         Haritayı kaydet / yükle / paylaş
    settings_service.dart       Ayarlar
  screens/                      Ana ekran, yer seçme, yönlendirme, kayıt, harita, ayarlar
  utils/text_utils.dart         Yön hesapları, Türkçe sesli arama eşleştirme
assets/maps/ornek_fakulte.json  Örnek (hayali) harita, deneme için
test/logic_test.dart            Birim testleri
```

## Bilinen sınırlamalar / geliştirme fikirleri
- Telefon cepteyken pusula çalışmaz; elde tutulmalı.
- Adım sayma kişiden kişiye değişir. Hassasiyet ayarı ve "Buradayım" düğmesi bunun için var.
- Geliştirme fikirleri: kapılara **NFC etiketi** koyarak kesin konum, katlar arası geçiş, haritayı internet üzerinden ortak düzenleme.
