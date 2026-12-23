# F-order Firebase backend sözleşmesi

Hedef proje `forder-01414`. Yerel testler yalnızca `demo-forder-spark` projesinde çalışır. Canlı ayarlar yerel dosyalardan doğrulanamaz.

## Kimlik doğrulama

İstemci geçerli bir Firebase App Check jetonuyla `europe-west3` bölgesindeki callable fonksiyonlarını çağırır. Başarılı yanıtın `data.token` değerini Firebase Auth `signInWithCustomToken` metoduna iletir. İlk oturum açılışında Firebase Auth kullanıcıyı oluşturur. E-posta sağlayıcısı gerekmez.

| Fonksiyon | İstek alanları (string) |
|---|---|
| registerPin | fullName, roomNumber, phoneNumber, password |
| loginPin | fullName, password |

- PIN tam altı ASCII rakamıdır. Başındaki sıfırlar korunur. Telefon E.164 biçimine dönüştürülür. Telefon sahipliği doğrulanmaz.
- Ad NFKC ile normalleştirilir. Ardışık boşluklar birleştirilir ve Türkçe küçük harfe dönüştürülen adın SHA-256 özeti belge anahtarı olur. Aynı anahtarı isteyen iki işlemden biri kazanır. Diğeri `already-exists` alır. Gerçek adaşlar için yönetici desteği gerekir. Ad tek başına kimlik kanıtı değildir.
- `pinAccounts/{nameHash}` yalnızca sunucuya açıktır. Rastgele UID, salt ve Secret Manager'daki PIN_PEPPER ile HMAC uygulanmış PIN'in scrypt doğrulayıcısını tutar. Profil ve ad kaydı aynı işlemde oluşturulur. PIN düz metin olarak saklanmaz. Gizli anahtarı geçiş planı olmadan değiştirmek mevcut girişleri engeller.
- `pinAttempts/{key}` sunucuda 15 dakikalık sayaç tutar. IP başına 20 kayıt ve 60 giriş, hesap başına 6 giriş denemesi kabul edilir. Başarılı giriş hesap sayacını sıfırlar. Kurallar bu koleksiyonları istemcilere kapatır.
- Uygulama erişimi için sunucunun verdiği `pinSession` yetkisi veya etkin yönetici kaydı gerekir. Hatalı ad ve yanlış PIN aynı hatayı döndürür. Etkin olmayan kullanıcıya yeni giriş jetonu verilmez.

## Firestore

| Yol | İçerik ve erişim |
|---|---|
| users/{uid} | fullName, roomNumber, phoneNumber, isActive, banUntil, banMatch, noShowCount, createdAt. Profil sahibi ve etkin yöneticiler okuyabilir. Yalnızca sunucu oluşturur. |
| admins/{uid} | enabled alanı yetki verir. İstemci yazamaz. |
| fields/main | name, active, updatedAt. Yönetici yeni rezervasyonları durdurabilir. Kayıt yoksa saha açık kabul edilir. |
| match_slots/slot_{UTC başlangıç milisaniyesi} | matchId, startTime, endTime, regularCapacity, substituteCapacity, regularPlayerIds, substitutePlayerIds, createdAt, updatedAt. Tek saha, bir saat, 14 asil ve 2 yedek. |
| match_slots/{id}/roster/{uid} | userId, matchId, matchStartTime, fullName, playerType, status, bookedAt, cancelledAt, promotedAt. Katılımcılar kadroyu, sahip kendi kaydını, yönetici tümünü okuyabilir. |
| match_slots/{id}/chatMessages/{mid} | uid, name, text, createdAt, expiresAt. Üyeler maç sonuna kadar yazıp okuyabilir. Yönetici denetleyebilir ve maç sonunda silebilir. Serbest mesaj metni kullanıcıların gönüllü paylaşımlarını engellemez. |
| match_slots/{id}/reports/{targetUid} | matchId, targetUid, reporterIds, banApplied, updatedAt. Dördüncü bağımsız bildirim atomik olarak 7 gün yasak uygular. |
| users/{uid}/notifications/{eventId} | type, matchId, matchStartTime, createdAt, readAt. Sunucu oluşturur. Sahibi okur ve bir kez okundu işareti koyar. |
| fcm_tokens/{uid} | tokens, updatedAt. Yalnızca sahibi erişir. |

Rezervasyon işlemi profil ve saat belgesini okur. Kadro ve saat aynı işlemde güncellenir. Kurallar getAfter ile sonuçları denetler. Asil iptalinde sıradaki ilk yedek asile alınır. Bildirim fonksiyonu roster güncellemesini dinler. Tekrarlanan olay aynı bildirim belgesini kullanır.

Kişisel rezervasyon sorgusu için roster koleksiyon grubunda userId, status, matchStartTime artan indeksi tanımlıdır. Önceki participants indeksi geçiş sırasında silinmemesi için korunur. Emülatör canlı indeksin oluşturulduğunu doğrulamaz.

## Canlıya geçiş öncesi

**Eski mobil sürüm bu sözleşmeyle uyumlu değildir.** İstemci telefon tabanlı girişten callable akışına geçmeli, App Check etkinleştirilmeli, dormBlock zorunluluğu kaldırılmalı ve yeni yollar kullanılmalıdır. Önceki participants ve messages yolları istemcilere kapalıdır. Kurallar eski belgeleri veya cihaz önbelleklerini silmez.

Canlı veri varsa önce yedek alın. Kimliği doğrulanmış eski hesapların UID değerlerini koruyarak ad çakışmalarını çözün ve güvenli PIN belirleme süreci uygulayın. Eski kadro ve mesajları yalnızca izin verilen alanları seçerek taşıyın. Aktif maçlarda saat ve kadro tutarlılığını doğrulayın. Geçiş tamamlanmadan kayıt uçlarını açmak başkalarının mevcut adları almasına yol açabilir. Eski yetkileri kaldırmadan önce yönetici erişimini kontrol edin.

## Yerel doğrulama

Node.js 22, Java 21 ve Firebase CLI kullanın. Testler demo verilerini temizler. Gerekirse tests ve functions dizinlerinde npm ci çalıştırın.

```bash
npm --prefix functions run build
firebase emulators:exec --config firebase.test.json --project demo-forder-spark --only auth,firestore 'node --test --test-concurrency=1 tests/*.test.mjs && node --test functions/promotion.test.cjs'
```

HTTP testi için functions/.secret.local içinde yalnızca emülatöre özgü, en az 32 karakterlik PIN_PEPPER değeri tanımlayın. Dosyayı depoya eklemeyin. App Check yalnızca yerel Functions emülatöründe devre dışıdır.

```bash
firebase emulators:exec --config firebase.test.json --project demo-forder-spark --only auth,firestore,functions 'node tests/pin-http.mjs'
```

## Dağıtım sırası

Aşağıdaki komutlar proje kökünden çalıştırılır. Dağıtım öncesi Firebase Console üzerinden varsayılan Firestore veritabanını, Auth etkinliğini ve Blaze planını kontrol edin. Functions için Secret Manager, IAM Credentials API ve çalıştıran hizmet hesabında kendi adına iam.serviceAccounts.signBlob yetkisi gerekir. App Check uygulama kaydını tamamlayın. Üretimde gerçek cihazdan doğrulayın.

```bash
firebase login
firebase projects:list
firebase firestore:databases:list --project forder-01414
gcloud billing projects describe forder-01414
firebase deploy --only firestore:indexes --project forder-01414
```

İndekslerin hazır olmasını bekleyin. Geçiş penceresinde eski istemcileri durdurun. İlk kurulumda PIN_PEPPER için en az 32 rastgele baytlık gizli bir değer kullanın. Mevcut bir değeri kontrol etmeden değiştirmeyin.

```bash
firebase functions:secrets:set PIN_PEPPER --project forder-01414
firebase deploy --only firestore:rules --project forder-01414
firebase deploy --only functions:registerPin,functions:loginPin,functions:notifyPromotedSubstitute --project forder-01414
```

[Özel jetonlar](https://firebase.google.com/docs/auth/admin/create-custom-tokens) · [App Check](https://firebase.google.com/docs/app-check/cloud-functions) · [Firestore alan erişimi](https://firebase.google.com/docs/firestore/security/rules-fields) · [İşlemler](https://firebase.google.com/docs/firestore/manage-data/transactions) · [Cloud Functions](https://firebase.google.com/docs/functions/get-started)
