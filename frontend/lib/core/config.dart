class AppConfig {
  /// Override for physical device / remote backend:
  /// flutter run --dart-define=API_BASE=http://192.168.1.5:8000
  static const apiBase =
      String.fromEnvironment('API_BASE', defaultValue: 'http://localhost:8000');
}
