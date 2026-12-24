import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const supportedLanguages = [Locale('en'), Locale('tr')];
const _key = 'f_order_language';

final initialLanguageProvider = Provider<Locale?>((ref) => null);
final languageProvider = NotifierProvider<LanguageController, Locale?>(
  LanguageController.new,
);

Future<Locale?> readLanguage() async {
  try {
    final code = await SharedPreferencesAsync().getString(_key);
    return supportedLanguages.where((l) => l.languageCode == code).firstOrNull;
  } catch (_) {
    return null;
  }
}

class LanguageController extends Notifier<Locale?> {
  @override
  Locale? build() => ref.watch(initialLanguageProvider);
  Future<void> select(Locale locale) async {
    state = locale;
    try {
      await SharedPreferencesAsync().setString(_key, locale.languageCode);
    } catch (_) {
      // Storage can be unavailable in a private browser session.
    }
  }
}

extension LanguageContext on BuildContext {
  AppStrings get words => AppStrings(Localizations.localeOf(this).languageCode);
}

class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = context.words.tr;
    return TextButton(
      onPressed: () =>
          ref.read(languageProvider.notifier).select(Locale(tr ? 'en' : 'tr')),
      style: TextButton.styleFrom(
        backgroundColor: const Color(0xE6112823),
        padding: const EdgeInsets.symmetric(horizontal: 9),
        minimumSize: const Size(0, 38),
        side: const BorderSide(color: Color(0xFF43665E)),
      ),
      child: Semantics(
        label: tr ? 'Switch to English' : 'Türkçeye geç',
        excludeSemantics: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              children: [
                TextSpan(
                  text: 'TR',
                  style: TextStyle(
                    color: tr
                        ? Theme.of(context).colorScheme.primary
                        : Colors.white70,
                  ),
                ),
                const TextSpan(
                  text: ' / ',
                  style: TextStyle(color: Colors.white38),
                ),
                TextSpan(
                  text: 'EN',
                  style: TextStyle(
                    color: !tr
                        ? Theme.of(context).colorScheme.primary
                        : Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AppStrings {
  const AppStrings(this.code);
  final String code;
  bool get tr => code == 'tr';
  String pick(String en, String turkish) => tr ? turkish : en;
  String upper(String value) =>
      (tr ? value.replaceAll('i', 'İ') : value).toUpperCase();

  String get authError =>
      pick('Authentication error', 'Oturum açılırken hata oluştu');
  String get profileError =>
      pick('Unable to load your profile.', 'Profilin yüklenemedi.');
  String get incomplete =>
      pick('Your profile is incomplete.', 'Profilin eksik.');
  String get inactiveAccount => pick(
    'Your account has been deactivated.',
    'Hesabın devre dışı bırakıldı.',
  );
  String get status => pick('Account status', 'Hesap durumu');
  String get logout => pick('Sign out', 'Çıkış yap');
  String get forgot => pick('Forgot PIN?', 'PIN’ini mi unuttun?');
  String get help => pick(
    'Contact dorm management or the pitch administrator to reset your account access.',
    'Hesabına yeniden erişmek için yurt yönetimi veya saha sorumlusuyla iletişime geç.',
  );
  String get ok => pick('OK', 'Tamam');
  String get loginHint => pick(
    'Sign in with your full name, block, room and PIN',
    'Ad soyad, blok, oda numarası ve PIN ile giriş yap',
  );
  String get name => pick('Full name', 'Ad soyad');
  String get block => pick('Dormitory block', 'Yurt bloğu');
  String get room => pick('Room number', 'Oda numarası');
  String get phone => pick('Phone number', 'Telefon numarası');
  String get pin => pick('6-digit PIN', '6 haneli PIN');
  String get confirmPin => pick('Confirm PIN', 'PIN’i tekrar gir');
  String get wait => pick('Please wait...', 'Lütfen bekle…');
  String get signIn => pick('Sign in', 'Giriş yap');
  String get create => pick('Create account', 'Hesap oluştur');
  String get creating => pick('Creating account...', 'Hesap oluşturuluyor…');
  String get register => pick('Register', 'Kayıt ol');
  String get blockHint => pick('e.g. A', 'Örn. A');
  String get roomHint => pick('e.g. 813', 'Örn. 813');
  String get notifications => pick('Notifications', 'Bildirimler');
  String get profile => pick('My profile', 'Profilim');
  String get paused =>
      pick('New bookings are paused.', 'Yeni rezervasyonlar durduruldu.');
  String get tomorrow => pick(
    'No more matches today. See you tomorrow!',
    'Bugünkü maçlar bitti. Yarın görüşürüz!',
  );
  String get inbox => pick('Recent notifications', 'Son bildirimler');
  String get inboxLogin => pick(
    'Sign in to view notifications.',
    'Bildirimleri görmek için giriş yap.',
  );
  String get inboxError =>
      pick('Could not load notifications.', 'Bildirimler yüklenemedi.');
  String get emptyInbox => pick('No notifications yet.', 'Henüz bildirim yok.');
  String get promoted =>
      pick('You moved to the regular squad', 'Asil kadroya geçtin');
  String get update => pick('Match update', 'Maç güncellemesi');
  String get markRead => pick('Mark as read', 'Okundu olarak işaretle');
  String get readError =>
      pick('Could not mark as read.', 'Okundu olarak işaretlenemedi.');
  String get completeProfile => pick(
    'Complete your registration (name, phone, block, room) to book.',
    'Rezervasyon için ad, telefon, blok ve oda bilgilerini tamamla.',
  );
  String get inactiveHint => pick(
    'Your account is inactive. Contact dorm management.',
    'Hesabın etkin değil. Yurt yönetimiyle iletişime geç.',
  );
  String get matchOpen => pick('Match window is open', 'Maç zamanı');
  String get nextMatch => pick('Your next match', 'Sıradaki maçın');
  String get regular => pick('Regular player', 'Asil oyuncu');
  String get sub => pick('Substitute', 'Yedek');
  String get today => pick('Today', 'Bugün');
  String get booked => pick(', booked', ', rezervasyon var');
  String get live => pick('Live now', 'Devam ediyor');
  String get finished => pick('Finished', 'Bitti');
  String get fullSquad => pick('Full squad', 'Kadro dolu');
  String get regularFull => pick('Regular squad full', 'Asil kadro dolu');
  String get yourSpot => pick('Your spot · Regular', 'Asil kadrodasın');
  String get playing => pick('Playing now', 'Maç devam ediyor');
  String get arrive => pick('Be at the pitch!', 'Sahada ol!');
  String get cancel => pick('Cancel', 'İptal');
  String get full => pick('Full', 'Dolu');
  String get joinSub => pick('JOIN AS SUBSTITUTE', 'YEDEK OL');
  String get book => pick('BOOK A SPOT', 'REZERVASYON YAP');
  String get closed => pick('Cancellation closed', 'İptal süresi doldu');
  String get openChat => pick('Open match chat', 'Maç sohbetini aç');
  String get emptySlot => pick(
    'Nobody has booked this hour yet. Be the first!',
    'Bu saatte henüz rezervasyon yok. İlk sen ol!',
  );
  String get squad => pick('Squad', 'Asil kadro');
  String get subs => pick(
    'Substitutes (promoted in this order)',
    'Yedekler (kadroya geçiş sırasıyla)',
  );
  String get cancelTitle =>
      pick('Cancel reservation?', 'Rezervasyonu iptal etmek istiyor musun?');
  String get keep => pick('Keep my spot', 'Yerimi koru');
  String get cancelBooking =>
      pick('Cancel reservation', 'Rezervasyonu iptal et');
  String get cancelled =>
      pick('Reservation cancelled.', 'Rezervasyon iptal edildi.');
  String get cancelledPromotion => pick(
    'Reservation cancelled. A substitute was promoted to the squad.',
    'Rezervasyon iptal edildi. İlk yedek asil kadroya geçti.',
  );
  String get loadProfile =>
      pick('Unable to load profile', 'Profil yüklenemedi');
  String get missingProfile => pick('Profile not found', 'Profil bulunamadı');
  String get dorm => pick('Dormitory', 'Yurt');
  String get active => pick('Active', 'Etkin');
  String get deactivated => pick('Deactivated', 'Devre dışı');
  String get noShows =>
      pick('Confirmed no-show incidents', 'Katılmadığın onaylanan maç sayısı');
  String get ban => pick('Active booking ban', 'Rezervasyon yasağın var');
  String get noBan => pick('No active ban', 'Aktif yasak yok');
  String get eligible =>
      pick('Eligible for booking', 'Rezervasyon yapabilirsin');
  String get restricted => pick('Booking restricted', 'Rezervasyon kısıtlı');
  String get admin => pick('Administration', 'Yönetim');
  String get confirmAction => pick('Confirm action', 'İşlemi onayla');
  String get confirm => pick('Confirm', 'Onayla');
  String get permissions =>
      pick('Unable to verify permissions', 'Yetkiler doğrulanamadı');
  String get denied => pick('Access denied', 'Erişim reddedildi');
  String get users => pick('Users', 'Kullanıcılar');
  String get cleanup => pick('Chat cleanup', 'Sohbet temizliği');
  String get loadUsers =>
      pick('Unable to load users', 'Kullanıcılar yüklenemedi');
  String get toggleAccount => pick(
    'Change account activation status?',
    'Hesabın etkinlik durumu değiştirilsin mi?',
  );
  String get revokeQuestion => pick(
    'Revoke the current booking ban?',
    'Rezervasyon yasağı kaldırılsın mı?',
  );
  String get activate => pick('Activate', 'Etkinleştir');
  String get deactivate => pick('Deactivate', 'Devre dışı bırak');
  String get revoke => pick('Revoke ban', 'Yasağı kaldır');
  String get loadEnded =>
      pick('Unable to load ended matches', 'Biten maçlar yüklenemedi');
  String get noEnded =>
      pick('No ended matches to clean up yet.', 'Temizlenecek maç yok.');
  String get noExpired =>
      pick('No expired messages found.', 'Süresi dolmuş mesaj yok.');
  String get purge => pick('Purge', 'Temizle');
  String get report => pick('Report no-show', 'Katılmayan oyuncuyu bildir');
  String get submit => pick('Submit report', 'Bildir');
  String get sentReport =>
      pick('Report submitted successfully', 'Bildirim gönderildi');
  String get reported => pick('Report submitted', 'Bildirildi');
  String get chat => pick('Match chat', 'Maç sohbeti');
  String get temporary => pick(
    'Temporary chat • closes at match end',
    'Geçici sohbet • maç bitince kapanır',
  );
  String get chatError =>
      pick('Chat access unavailable.', 'Sohbete erişilemiyor.');
  String get emptyChat => pick('No messages yet.', 'Henüz mesaj yok.');
  String get sending => pick('Sending…', 'Gönderiliyor…');
  String get atPitch => pick('At the pitch!', 'Sahadayım!');
  String get coming => pick('Coming in 2 mins', '2 dakikaya geliyorum');
  String get keeper => pick('Need a goalkeeper', 'Kaleci lazım');
  String get message => pick('Message', 'Mesaj');

  String translated(String text) => !tr
      ? text
      : switch (text) {
          'Full name is required' => 'Ad soyad gerekli',
          'Enter a valid full name' => 'Geçerli bir ad soyad gir',
          'Full name is too long' => 'Ad soyad çok uzun',
          'Enter a valid phone number (e.g. 0555 123 45 67 or +905551234567)' =>
            'Geçerli bir telefon gir (0555 123 45 67)',
          'Enter a valid dormitory block' => 'Geçerli bir yurt bloğu gir',
          'Enter a valid room number' => 'Geçerli bir oda numarası gir',
          'Enter exactly six digits' => 'Tam olarak altı rakam gir',
          'PINs do not match' => 'PIN’ler eşleşmiyor',
          'Session changed. Reopen chat.' =>
            'Oturum değişti. Sohbeti yeniden aç.',
          'Sign in first.' => 'Önce giriş yap.',
          'Match not found.' => 'Maç bulunamadı.',
          'Match access unavailable.' => 'Maça erişilemiyor.',
          'Complete your profile first.' => 'Önce profilini tamamla.',
          'Profile access unavailable.' => 'Profile erişilemiyor.',
          'Chat closed: match ended or access removed.' =>
            'Maç bitti veya erişimin kaldırıldı. Sohbet kapandı.',
          _ => text,
        };
  String? validation(String? message) =>
      message == null ? null : translated(message);
}
