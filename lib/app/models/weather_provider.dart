// app/data/providers/weather_provider.dart

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';

class WeatherProvider extends GetConnect {
  static String get _apiKey => (dotenv.env['OPENWEATHER_API_KEY'] ?? '').trim();
  static const String _baseUrl = 'https://api.openweathermap.org/data/2.5';

  @override
  void onInit() {
    httpClient.baseUrl = _baseUrl;
    httpClient.timeout = const Duration(seconds: 30);
    
    // Interceptor untuk logging (optional)
    httpClient.addRequestModifier<dynamic>((request) {
      print('Request: ${request.url}');
      return request;
    });

    httpClient.addResponseModifier((request, response) {
      print('Response: ${response.statusCode}');
      return response;
    });
  }

  Future<Response> getWeatherByCoordinates({
    required double latitude,
    required double longitude,
  }) async {
    return get(
      '/weather',
      query: {
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'appid': _apiKey,
      },
    );
  }

  Future<Response> getWeatherByCity(String cityName) async {
    return get(
      '/weather',
      query: {
        'q': cityName,
        'appid': _apiKey,
      },
    );
  }
}