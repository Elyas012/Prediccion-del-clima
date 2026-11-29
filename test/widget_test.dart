import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prediccion_del_clima/main.dart';
import 'package:prediccion_del_clima/weather_repository.dart';

void main() {
  test('plots persist their location and alert preference', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = WeatherRepository();
    await repository.savePlots([Plot(id: '1', name: 'North field', zone: 'Quito', latitude: -0.2, longitude: -78.5, alerts: true)]);
    final plots = await repository.loadPlots();
    expect(plots.single.name, 'North field');
    expect(plots.single.latitude, -0.2);
    expect(plots.single.alerts, isTrue);
  });

  testWidgets('a new user can open the plot form', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('No plots yet'), findsOneWidget);
    await tester.tap(find.text('Add plot'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a location'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}
