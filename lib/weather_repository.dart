import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Plot {
  Plot({
    required this.id,
    required this.name,
    required this.zone,
    required this.latitude,
    required this.longitude,
    this.alerts = false,
  });
  final String id;
  final String name;
  final String zone;
  final double latitude;
  final double longitude;
  bool alerts;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'zone': zone,
    'latitude': latitude,
    'longitude': longitude,
    'alerts': alerts,
  };
  factory Plot.fromJson(Map<String, dynamic> json) => Plot(
    id: json['id'],
    name: json['name'],
    zone: json['zone'],
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    alerts: json['alerts'] == true,
  );
}

class WeatherData {
  WeatherData({required this.days, required this.updatedAt});
  final List<WeatherDay> days;
  final DateTime updatedAt;
  Map<String, dynamic> toJson() => {
    'updatedAt': updatedAt.toIso8601String(),
    'days': days.map((day) => day.toJson()).toList(),
  };
  factory WeatherData.fromJson(Map<String, dynamic> json) => WeatherData(
    updatedAt: DateTime.parse(json['updatedAt']),
    days: (json['days'] as List).map((e) => WeatherDay.fromJson(e)).toList(),
  );
}

class WeatherDay {
  WeatherDay({
    required this.date,
    required this.rain,
    this.probability,
    this.high,
    this.low,
  });
  final DateTime date;
  final double rain;
  final int? probability;
  final double? high;
  final double? low;
  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'rain': rain,
    'probability': probability,
    'high': high,
    'low': low,
  };
  factory WeatherDay.fromJson(Map<String, dynamic> json) => WeatherDay(
    date: DateTime.parse(json['date']),
    rain: (json['rain'] as num).toDouble(),
    probability: json['probability'] as int?,
    high: (json['high'] as num?)?.toDouble(),
    low: (json['low'] as num?)?.toDouble(),
  );
}

class WeatherRepository {
  // Guarda las parcelas en el dispositivo sin crear una cuenta.
  Future<List<Plot>> loadPlots() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('plots');
    if (data == null) return [];
    return (jsonDecode(data) as List).map((e) => Plot.fromJson(e)).toList();
  }

  Future<void> savePlots(List<Plot> plots) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'plots',
      jsonEncode(plots.map((e) => e.toJson()).toList()),
    );
  }

  Future<WeatherData?> cached(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    return raw == null ? null : WeatherData.fromJson(jsonDecode(raw));
  }

  // Consulta Open-Meteo y conserva la última respuesta para usarla sin conexión.
  Future<WeatherData> fetch(Plot plot, {DateTime? month}) async {
    final history = month != null;
    final key = history
        ? 'history_${plot.id}_${month.year}_${month.month}'
        : 'forecast_${plot.id}';
    final query = <String, String>{
      'latitude': '${plot.latitude}',
      'longitude': '${plot.longitude}',
      'daily': history
          ? 'precipitation_sum'
          : 'precipitation_sum,precipitation_probability_max,temperature_2m_max,temperature_2m_min',
      'timezone': 'auto',
    };
    if (history) {
      final first = DateTime(month.year, month.month, 1);
      final last = DateTime(month.year, month.month + 1, 0);
      query['start_date'] = first.toIso8601String().substring(0, 10);
      query['end_date'] = last.toIso8601String().substring(0, 10);
    } else {
      query['forecast_days'] = '15';
    }
    final uri = Uri.https(
      history ? 'archive-api.open-meteo.com' : 'api.open-meteo.com',
      '/v1/${history ? 'archive' : 'forecast'}',
      query,
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('Weather service unavailable');
    }
    final daily = jsonDecode(response.body)['daily'] as Map<String, dynamic>;
    final dates = daily['time'] as List;
    final rains = daily['precipitation_sum'] as List;
    final probabilities = daily['precipitation_probability_max'] as List?;
    final highs = daily['temperature_2m_max'] as List?;
    final lows = daily['temperature_2m_min'] as List?;
    final days = <WeatherDay>[];
    for (var i = 0; i < dates.length; i++) {
      if (rains[i] != null) {
        days.add(
          WeatherDay(
            date: DateTime.parse(dates[i]),
            rain: (rains[i] as num).toDouble(),
            probability: probabilities?[i] as int?,
            high: (highs?[i] as num?)?.toDouble(),
            low: (lows?[i] as num?)?.toDouble(),
          ),
        );
      }
    }
    if (days.isEmpty) throw Exception('No weather data available');
    final data = WeatherData(days: days, updatedAt: DateTime.now());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(data.toJson()));
    return data;
  }
}
