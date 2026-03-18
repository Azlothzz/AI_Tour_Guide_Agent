// weather_service.dart
import 'package:http/http.dart' as http;
import 'dart:convert';

class WeatherService {
  static const String _url =
      'https://api.open-meteo.com/v1/forecast?'
      'latitude=22.3049&longitude=114.1795'  // PolyU exact coords
      '&current=temperature_2m,apparent_temperature,weather_code'
      '&timezone=Asia/Hong_Kong';

  Future<Map<String, dynamic>> getCurrentWeather() async {
    try {
      final response = await http.get(Uri.parse(_url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final current = data['current'];

        String condition = _getWeatherCondition(current['weather_code']);

        return {
          'temperature': current['temperature_2m'].round(),
          'feelsLike': current['apparent_temperature'].round(),
          'condition': condition,
          'time': DateTime.now(),
        };
      }
    } catch (e) {
      print('Weather fetch failed: $e');
    }

    // Fallback
    return {
      'temperature': 27,
      'feelsLike': 29,
      'condition': 'Partly Cloudy',
    };
  }

  String _getWeatherCondition(int code) {
    switch (code) {
      case 0:
        return 'Clear Sky';
      case 1:
      case 2:
      case 3:
        return 'Partly Cloudy';
      case 45:
      case 48:
        return 'Fog';
      case 51:
      case 53:
      case 55:
        return 'Light Rain';
      case 61:
      case 63:
      case 65:
        return 'Rain';
      case 71:
      case 73:
      case 75:
        return 'Snow';
      case 95:
      case 96:
      case 99:
        return 'Thunderstorm';
      default:
        return 'Cloudy';
    }
  }
}