import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prediccion_del_clima/main.dart';
import 'package:prediccion_del_clima/weather_repository.dart';

void main() {
  test('plots persist their location and alert preference', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = WeatherRepository();
    await repository.savePlots([
      Plot(
        id: '1',
        name: 'North field',
        zone: 'Quito',
        latitude: -0.2,
        longitude: -78.5,
        alerts: true,
      ),
    ]);
    final plots = await repository.loadPlots();
    expect(plots.single.name, 'North field');
    expect(plots.single.latitude, -0.2);
    expect(plots.single.alerts, isTrue);
  });

  test('saved forecasts retain temperature and rain values', () {
    final day = WeatherDay(
      date: DateTime(2026, 11, 28),
      rain: 2.4,
      probability: 70,
      high: 25,
      low: 14,
    );
    final saved = WeatherDay.fromJson(day.toJson());
    expect(saved.high, 25);
    expect(saved.low, 14);
    expect(saved.rain, 2.4);
    expect(saved.probability, 70);
  });

  testWidgets('a new user can open the plot form', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes terrenos'), findsOneWidget);
    await tester.tap(find.text('Agregar terreno'));
    await tester.pumpAndSettle();
    expect(find.text('Elige una ubicación'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('main tabs are available without saved plots', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terrenos'));
    await tester.pumpAndSettle();
    expect(find.text('Mis terrenos'), findsOneWidget);
    await tester.tap(find.text('Avisos'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes terrenos'), findsOneWidget);
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes terrenos'), findsOneWidget);
  });
}
