// Central Application Configuration for Fekra (فكرة)
// Contains payment credentials, WhatsApp support numbers, and admin security PINs

class AppConfig {
  /// Vodafone Cash Number for Egyptian subscription payments
  static const String vodafoneCashNumber = '01023456789';

  /// InstaPay Address (IPA) for instant Egyptian bank transfers
  static const String instaPayAddress = 'fekra@instapay';

  /// Official WhatsApp Customer Support number (with country code, no + or spaces)
  static const String supportWhatsAppNumber = '201023456789';

  /// Hidden Owner Admin Panel Access PIN
  static const String adminPin = '2026';

  /// Subscription Pricing (EGP)
  static const int monthlyPriceEgp = 49;
  static const int annualPriceEgp = 399;
}
