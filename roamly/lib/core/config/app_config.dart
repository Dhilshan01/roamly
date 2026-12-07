// App-wide configuration, kept in ONE file so it is easy to find and change.
//
// The API base URL is read at COMPILE time from a --dart-define flag:
//   flutter run --dart-define=API_BASE_URL=https://my-api.onrender.com/api
// Without the flag we use 10.0.2.2, which is how the Android emulator
// reaches "localhost" on the computer running it.

class AppConfig {
  AppConfig._(); // not meant to be instantiated

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000/api',
  );

  // Network timeouts. Kept short enough that the UI never "hangs", but the
  // receive timeout is generous because a sleeping free-tier server can take
  // a while to answer the first request.
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration sendTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 40);

  // Currencies offered in the trip and expense forms (LKR is the default).
  static const List<String> currencies = ['LKR', 'USD', 'EUR', 'GBP', 'INR'];
  static const String defaultCurrency = 'LKR';
}
