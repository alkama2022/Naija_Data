class AppConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://datanaijabackend.onrender.com',
  );

  static String get apiUrl => '$baseUrl/api';

  static const bool useMockData =
      bool.fromEnvironment('USE_MOCK_DATA', defaultValue: false);
}
