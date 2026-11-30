
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:5000',
  );

  static Uri uri(String path) {
    return Uri.parse('$baseUrl$path');
  }
}
