# F-order — ücretsiz Spark yapılandırması

Hedef `forder-01414`, Firestore Standard `europe-west3`. Faturalandırma bağlanmaz.
Firebase Authentication içinde Email/Password etkinleştirilir. SMS, Blaze,
Secret Manager ve Cloud Functions kullanılmaz. Kota dolduğunda istekler
durabilir. Varsayılan firebase.json yalnızca Firestore dağıtır.

## Kimlik doğrulama

Flutter adı NFKC ile düzenler, boşlukları birleştirir, Türkçe küçük harfe
ve NFC biçimine çevirir. Ad, blok ve odayı sıralı JSON dizisi yapar. Blok ve oda büyük harfe çevrilir. UTF-8 SHA-256 özetiyle `<hex>@pin.forder.invalid`
oluşturur. Bu adres bir posta kutusu değildir. Altı ASCII rakamlı PIN,
baştaki sıfırlar korunarak yalnızca Auth parolası olarak gönderilir.
Aynı ad, blok ve oda birlikte tek hesap tanımlar. E-posta ile kurtarma yoktur. Normalizasyonu değiştirmek
mevcut girişleri bozar. Ad özeti gizli değildir ve kimliği doğrulamaz.
Sunucu tarafında özel deneme sayacı, PIN biçimi denetimi veya ad ile
hesap adresinin eşleştiğine dair garanti yoktur. İstemci dışından kayıt
mümkündür. Telefon sahipliği doğrulanmaz.

Auth kaydından sonra kullanıcı kendi UID belgesini işlemle oluşturur.
Yarım kalırsa aynı ad, blok, oda ve PIN ile kayıt tekrar denenebilir. Var olan
profilin üzerine yazılamaz. App Check Android yapılandırması korunur.

## Firestore

| Yol | İçerik ve erişim |
|---|---|
| users/{uid} | fullName, dormBlock, roomNumber, phoneNumber, isActive, banUntil, banMatch, noShowCount, createdAt. Profil sahibi ve etkin yöneticiler okuyabilir. Sahibi varsayılan değerlerle bir defa oluşturur. |
| admins/{uid} | enabled alanı yetki verir. İstemci yazamaz. |
| fields/main | name, active, updatedAt. Yönetici yeni rezervasyonları durdurabilir. Kayıt yoksa saha açık kabul edilir. |
| match_slots/slot_{UTC başlangıç milisaniyesi} | matchId, startTime, endTime, regularCapacity, substituteCapacity, regularPlayerIds, substitutePlayerIds, createdAt, updatedAt. Tek saha, bir saat, 14 asil ve 2 yedek. |
| match_slots/{id}/roster/{uid} | userId, matchId, matchStartTime, fullName, playerType, status, bookedAt, cancelledAt, promotedAt. Katılımcılar kadroyu, sahip kendi kaydını, yönetici tümünü okuyabilir. |
| match_slots/{id}/chatMessages/{mid} | uid, name, text, createdAt, expiresAt. Üyeler maç sonuna kadar yazıp okuyabilir. Yönetici denetleyebilir ve maç sonunda silebilir. Serbest mesaj metni kullanıcıların gönüllü paylaşımlarını engellemez. |
| match_slots/{id}/reports/{targetUid} | matchId, targetUid, reporterIds, banApplied, updatedAt. Dördüncü bağımsız bildirim atomik olarak 7 gün yasak uygular. |
| users/{uid}/notifications/{eventId} | type, matchId, matchStartTime, createdAt, readAt. Sunucu oluşturur. Sahibi okur ve bir kez okundu işareti koyar. |
| fcm_tokens/{uid} | tokens, updatedAt. Yalnızca sahibi erişir. |

Rezervasyon işlemi profil ve saat belgesini okur. Kadro ve saat aynı işlemde güncellenir. Kurallar getAfter ile sonuçları denetler. Asil iptalinde sıradaki ilk yedek asile alınır. Terfi işlemi için sunucu gerekmez. Otomatik push ve gelen kutusu bildirimi üretilmez.

Kişisel rezervasyon sorgusu için roster koleksiyon grubunda userId, status, matchStartTime artan indeksi tanımlıdır. Önceki participants indeksi geçiş sırasında silinmemesi için korunur. Emülatör canlı indeksin oluşturulduğunu doğrulamaz.

## Doğrulama

```bash
flutter analyze
flutter test
npm --prefix tests ci
firebase emulators:exec --config firebase.test.json --project demo-forder-spark --only auth,firestore 'node --test --test-concurrency=1 tests/*.test.mjs'
```

Eski functions dizini ve tests/pin-http.mjs Spark akışında kullanılmaz.
Canlıda Authentication sağlayıcısını, Play Integrity imzasını ve cihazda
kayıt, giriş, rezervasyon, iptal, kadro gizliliği ve sohbeti doğrulayın.
