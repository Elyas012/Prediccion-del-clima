import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';
import 'weather_repository.dart';

const backgroundTask = 'rain-check';
final notifications = FlutterLocalNotificationsPlugin();

// Comprueba las parcelas con avisos activos durante una tarea de Android.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    await initializeNotifications();
    final repository = WeatherRepository();
    for (final plot in await repository.loadPlots()) {
      if (!plot.alerts) continue;
      try {
        final data = await repository.fetch(plot);
        if (data.days.isNotEmpty && data.days.first.rain > 0) {
          await notifications.show(
            plot.id.hashCode & 0x7fffffff,
            'Podría llover',
            'Se pronostica lluvia hoy en ${plot.name}.',
            const NotificationDetails(
              android: AndroidNotificationDetails(
                'rain_alerts',
                'Avisos de lluvia',
                channelDescription:
                    'Pronósticos de lluvia para los terrenos guardados',
                importance: Importance.defaultImportance,
              ),
            ),
          );
        }
      } catch (_) {
        // Sin conexión se conserva el pronóstico anterior y no se crea un aviso nuevo.
      }
    }
    return true;
  });
}

Future<void> initializeNotifications() async {
  await notifications.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
}

Future<bool> enableNotifications() async {
  final android = notifications
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  return await android?.requestNotificationsPermission() ?? true;
}

Future<void> configureBackgroundChecks(bool enabled) async {
  if (!enabled) {
    await Workmanager().cancelByUniqueName(backgroundTask);
    return;
  }
  await Workmanager().registerPeriodicTask(
    backgroundTask,
    backgroundTask,
    frequency: const Duration(hours: 12),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
