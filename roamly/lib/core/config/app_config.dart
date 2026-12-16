class AppConfig {
  AppConfig._(); // not meant to be instantiated

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000/api',
  );

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration sendTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 40);

  // Currencies offered in the trip and expense forms (LKR is the default).
  static const List<String> currencies = ['LKR', 'USD', 'EUR', 'GBP', 'INR'];
  static const String defaultCurrency = 'LKR';
}
