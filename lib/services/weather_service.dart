import 'dart:convert';
import 'package:http/http.dart' as http;

class WeatherService {
  static const double latitude = 14.73129;
  static const double longitude = 121.13519;

  static Future<Map<String, dynamic>> getWeather() async {
    final url = Uri.https(
      'api.open-meteo.com',
      '/v1/forecast',
      {
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'current': 'temperature_2m,weather_code,is_day',
        'timezone': 'Asia/Manila',
      },
    );

    final response = await http.get(url).timeout(
      const Duration(seconds: 10),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      return Map<String, dynamic>.from(data['current']);
    }

    throw Exception('Unable to load weather');
  }

  static String getWeatherIcon(int code, bool isDay) {
    if (code == 0) {
      return isDay ? '☀️' : '🌙';
    }

    if (code == 1 || code == 2) {
      return isDay ? '⛅' : '☁️';
    }

    if (code == 3) {
      return '☁️';
    }

    if (code == 45 || code == 48) {
      return '🌫️';
    }

    if (code >= 95 && code <= 99) {
      return '⛈️';
    }

    if ((code >= 51 && code <= 67) ||
        (code >= 80 && code <= 82)) {
      return '🌧️';
    }

    if ((code >= 71 && code <= 77) ||
        code == 85 || code == 86) {
      return '❄️';
    }

    return '🌡️';
  }
}