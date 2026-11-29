import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geolocator/geolocator.dart';
import 'package:workmanager/workmanager.dart';
import 'notifications.dart';
import 'weather_repository.dart';
import 'dashboard.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0xff063b25),
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await initializeNotifications();
  await Workmanager().initialize(callbackDispatcher);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Siembra a Tiempo',
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff145127),
        surface: const Color(0xfff3f0e5),
      ),
      scaffoldBackgroundColor: const Color(0xfff3f0e5),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xfff3f0e5)),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: const Dashboard(),
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final repository = WeatherRepository();
  List<Plot> plots = [];
  bool loading = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final saved = await repository.loadPlots();
    if (mounted) {
      setState(() {
        plots = saved;
        loading = false;
      });
    }
  }

  Future<void> save() async {
    await repository.savePlots(plots);
    await configureBackgroundChecks(plots.any((plot) => plot.alerts));
    if (mounted) setState(() {});
  }

  Future<void> addPlot() async {
    final plot = await Navigator.push<Plot>(
      context,
      MaterialPageRoute(builder: (_) => const PlotForm()),
    );
    if (plot != null) {
      plots.add(plot);
      await save();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Siembra a Tiempo',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      actions: [
        IconButton(
          tooltip: 'Acerca de',
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'Siembra a Tiempo',
            applicationVersion: '1.0',
            children: const [
              Text(
                'Información meteorológica de Open-Meteo. Los pronósticos pueden cambiar y las lluvias anteriores no garantizan lluvias futuras.',
              ),
            ],
          ),
          icon: const Icon(Icons.info_outline),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: addPlot,
      icon: const Icon(Icons.add_location_alt_outlined),
      label: const Text('Agregar terreno'),
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xffdcebd3),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Planifica con la lluvia',
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Consulta el pronóstico de cada terreno y planifica tus actividades.',
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 12),
                    Icon(Icons.agriculture, size: 58, color: Color(0xff527347)),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Mis terrenos',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (plots.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.landscape_outlined, size: 48),
                        SizedBox(height: 12),
                        Text(
                          'Aún no tienes terrenos',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Agrega un terreno para consultar el pronóstico de lluvia.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...plots.map(
                  (plot) => Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      leading: const CircleAvatar(child: Icon(Icons.grass)),
                      title: Text(
                        plot.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${plot.zone}\n${plot.latitude.toStringAsFixed(4)}, ${plot.longitude.toStringAsFixed(4)}',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PlotScreen(
                              plot: plot,
                              repository: repository,
                              onChanged: save,
                              onDelete: () async {
                                plots.remove(plot);
                                await save();
                              },
                            ),
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                ),
            ],
          ),
  );
}

class PlotForm extends StatefulWidget {
  const PlotForm({super.key});
  @override
  State<PlotForm> createState() => _PlotFormState();
}

class _PlotFormState extends State<PlotForm> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final zone = TextEditingController();
  double? latitude;
  double? longitude;
  bool locating = false;
  @override
  void dispose() {
    name.dispose();
    zone.dispose();
    super.dispose();
  }

  Future<void> locate() async {
    setState(() => locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Activa los servicios de ubicación primero.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Se necesita permiso de ubicación para usar el GPS.');
      }
      final position = await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          latitude = position.latitude;
          longitude = position.longitude;
        });
      }
    } catch (e) {
      if (mounted) {
        final message = e.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              message.startsWith('Exception: ')
                  ? message.replaceFirst('Exception: ', '')
                  : 'No se pudo obtener la ubicación. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: PreferredSize(
      preferredSize: Size.fromHeight(160 + MediaQuery.paddingOf(context).top),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const BrandHeader(onAlerts: null),
            AppBar(primary: false, title: const Text('Agregar terreno')),
          ],
        ),
      ),
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Ponle un nombre a tu terreno',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: name,
            decoration: const InputDecoration(
              labelText: 'Nombre del terreno',
              prefixIcon: Icon(Icons.grass),
            ),
            validator: (v) => v == null || v.trim().isEmpty
                ? 'Ingresa un nombre para el terreno'
                : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: zone,
            decoration: const InputDecoration(
              labelText: 'Zona o sector',
              prefixIcon: Icon(Icons.place_outlined),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Ingresa una zona' : null,
          ),
          const SizedBox(height: 24),
          Text(
            'Elige una ubicación',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Usa tu ubicación actual o selecciona un punto en el mapa.',
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: locating ? null : locate,
            icon: const Icon(Icons.my_location),
            label: Text(
              locating ? 'Buscando ubicación...' : 'Usar ubicación actual',
            ),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final point = await Navigator.push<List<double>>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      MapScreen(latitude: latitude, longitude: longitude),
                ),
              );
              if (point != null) {
                setState(() {
                  latitude = point[0];
                  longitude = point[1];
                });
              }
            },
            icon: const Icon(Icons.map_outlined),
            label: const Text('Elegir en el mapa'),
          ),
          if (latitude != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Seleccionada: ${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}',
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              if (latitude == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Primero elige una ubicación.')),
                );
                return;
              }
              Navigator.pop(
                context,
                Plot(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  name: name.text.trim(),
                  zone: zone.text.trim(),
                  latitude: latitude!,
                  longitude: longitude!,
                ),
              );
            },
            child: const Text('Guardar terreno'),
          ),
        ],
      ),
    ),
  );
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.latitude, this.longitude});
  final double? latitude;
  final double? longitude;
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late double lat = widget.latitude ?? -0.18;
  late double lon = widget.longitude ?? -78.47;
  int zoom = 7;
  bool selected = false;
  // Convierte entre coordenadas geogrÃ¡ficas y teselas Web Mercator.
  double tileX(double longitude) => (longitude + 180) / 360 * math.pow(2, zoom);
  double tileY(double latitude) {
    final rad = latitude.clamp(-85.0, 85.0) * math.pi / 180;
    return (1 - math.log(math.tan(rad) + 1 / math.cos(rad)) / math.pi) /
        2 *
        math.pow(2, zoom);
  }

  double fromY(double y) =>
      math.atan(
        ((math.exp(math.pi * (1 - 2 * y / math.pow(2, zoom))) -
                math.exp(-math.pi * (1 - 2 * y / math.pow(2, zoom)))) /
            2),
      ) *
      180 /
      math.pi;
  @override
  Widget build(BuildContext context) {
    final x = tileX(lon).floor();
    final y = tileY(lat).floor();
    final count = 1 << zoom;
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(160 + MediaQuery.paddingOf(context).top),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const BrandHeader(onAlerts: null),
              AppBar(primary: false, title: const Text('Elige una ubicación')),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Toca el mapa para elegir un punto. Usa las flechas para desplazarte.',
            ),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = constraints.maxWidth / 3;
                    return Column(
                      children: List.generate(
                        3,
                        (row) => Row(
                          children: List.generate(3, (col) {
                            final tx = (x + col - 1) % count;
                            final ty = y + row - 1;
                            return GestureDetector(
                              onTapDown: (details) {
                                if (ty < 0 || ty >= count) return;
                                setState(() {
                                  lon =
                                      (tx + details.localPosition.dx / size) /
                                          count *
                                          360 -
                                      180;
                                  lat = fromY(
                                    ty + details.localPosition.dy / size,
                                  );
                                  selected = true;
                                });
                              },
                              child: SizedBox(
                                width: size,
                                height: size,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (ty >= 0 && ty < count)
                                      Image.network(
                                        'https://tile.openstreetmap.org/$zoom/$tx/$ty.png',
                                        headers: const {
                                          'User-Agent':
                                              'SiembraATiempo/1.0 (academic Android application)',
                                        },
                                        fit: BoxFit.fill,
                                        errorBuilder: (_, error, stack) =>
                                            const ColoredBox(
                                              color: Color(0xffe3eadf),
                                              child: Center(
                                                child: Icon(Icons.wifi_off),
                                              ),
                                            ),
                                      )
                                    else
                                      const ColoredBox(
                                        color: Color(0xffe3eadf),
                                      ),
                                    if ((selected || widget.latitude != null) &&
                                        col == 1 &&
                                        row == 1)
                                      Positioned(
                                        left: (tileX(lon) - x) * size - 12,
                                        top: (tileY(lat) - y) * size - 24,
                                        child: const Icon(
                                          Icons.location_on,
                                          color: Colors.red,
                                          size: 28,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const Text(
            '© colaboradores de OpenStreetMap',
            style: TextStyle(fontSize: 11),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Alejar',
                onPressed: zoom > 2 ? () => setState(() => zoom--) : null,
                icon: const Icon(Icons.remove),
              ),
              IconButton(
                tooltip: 'Mover al oeste',
                onPressed: () => setState(
                  () => lon = (lon - 360 / count).clamp(-179.9, 179.9),
                ),
                icon: const Icon(Icons.arrow_back),
              ),
              IconButton(
                tooltip: 'Mover al norte',
                onPressed: () => setState(() => lat = fromY(tileY(lat) - 1)),
                icon: const Icon(Icons.arrow_upward),
              ),
              IconButton(
                tooltip: 'Mover al sur',
                onPressed: () => setState(() => lat = fromY(tileY(lat) + 1)),
                icon: const Icon(Icons.arrow_downward),
              ),
              IconButton(
                tooltip: 'Mover al este',
                onPressed: () => setState(
                  () => lon = (lon + 360 / count).clamp(-179.9, 179.9),
                ),
                icon: const Icon(Icons.arrow_forward),
              ),
              IconButton(
                tooltip: 'Acercar',
                onPressed: zoom < 17 ? () => setState(() => zoom++) : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: selected || widget.latitude != null
                    ? () => Navigator.pop(context, [lat, lon])
                    : null,
                child: const Text('Confirmar ubicación'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PlotScreen extends StatefulWidget {
  const PlotScreen({
    super.key,
    required this.plot,
    required this.repository,
    required this.onChanged,
    required this.onDelete,
  });
  final Plot plot;
  final WeatherRepository repository;
  final Future<void> Function() onChanged;
  final Future<void> Function() onDelete;
  @override
  State<PlotScreen> createState() => _PlotScreenState();
}

class _PlotScreenState extends State<PlotScreen> {
  WeatherData? data;
  bool loading = true;
  bool offline = false;
  bool history = false;
  late DateTime month;
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    month = DateTime(now.year, now.month - 1);
    refresh();
  }

  Future<void> refresh() async {
    setState(() => loading = true);
    final key = history
        ? 'history_${widget.plot.id}_${month.year}_${month.month}'
        : 'forecast_${widget.plot.id}';
    try {
      final result = await widget.repository.fetch(
        widget.plot,
        month: history ? month : null,
      );
      if (mounted) {
        setState(() {
          data = result;
          offline = false;
        });
      }
    } catch (_) {
      final cached = await widget.repository.cached(key);
      if (mounted) {
        setState(() {
          data = cached;
          offline = true;
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  @override
  Widget build(BuildContext context) {
    final plot = widget.plot;
    return Scaffold(
      appBar: AppBar(
        title: Text(plot.name),
        actions: [
          IconButton(
            tooltip: 'Eliminar terreno',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('¿Eliminar este terreno?'),
                  content: Text(
                    '¿Quieres eliminar ${plot.name} de tus terrenos guardados?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Eliminar'),
                    ),
                  ],
                ),
              );
              if (confirmed == true) {
                await widget.onDelete();
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
        children: [
          Text(plot.zone, style: Theme.of(context).textTheme.titleMedium),
          Text(
            '${plot.latitude.toStringAsFixed(4)}, ${plot.longitude.toStringAsFixed(4)}',
          ),
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile(
              title: const Text('Avisos de lluvia'),
              subtitle: const Text(
                'Consultar la lluvia automáticamente cuando haya conexión',
              ),
              secondary: const Icon(Icons.notifications_outlined),
              value: plot.alerts,
              onChanged: (value) async {
                if (value && !await enableNotifications()) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Permite las notificaciones en los ajustes de Android para recibir avisos.',
                        ),
                      ),
                    );
                  }
                  return;
                }
                setState(() => plot.alerts = value);
                await widget.onChanged();
              },
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Pronóstico'),
                icon: Icon(Icons.cloud_outlined),
              ),
              ButtonSegment(
                value: true,
                label: Text('Historial'),
                icon: Icon(Icons.history),
              ),
            ],
            selected: {history},
            onSelectionChanged: (selection) {
              setState(() {
                history = selection.first;
                data = null;
              });
              refresh();
            },
          ),
          const SizedBox(height: 16),
          if (history)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () {
                    setState(
                      () => month = DateTime(month.year, month.month - 1),
                    );
                    refresh();
                  },
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  '${month.month.toString().padLeft(2, '0')}/${month.year}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                IconButton(
                  onPressed:
                      DateTime(month.year, month.month + 1).isBefore(
                        DateTime(DateTime.now().year, DateTime.now().month),
                      )
                      ? () {
                          setState(
                            () => month = DateTime(month.year, month.month + 1),
                          );
                          refresh();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            )
          else
            Text(
              'Próximos 15 días',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (data == null)
            Column(
              children: [
                const SizedBox(height: 30),
                const Icon(Icons.cloud_off, size: 48),
                const SizedBox(height: 12),
                const Text(
                  'No hay datos guardados. Conéctate a internet e inténtalo de nuevo.',
                  textAlign: TextAlign.center,
                ),
                TextButton.icon(
                  onPressed: refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            )
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                '${offline ? 'Sin conexión · Guardado' : 'Actualizado'}: ${date(data!.updatedAt)} ${data!.updatedAt.hour.toString().padLeft(2, '0')}:${data!.updatedAt.minute.toString().padLeft(2, '0')}',
                style: TextStyle(
                  color: offline ? Colors.deepOrange : Colors.black54,
                ),
              ),
            ),
            if (!history)
              Card(
                color: const Color(0xffe7f0df),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    data!.days.any((d) => d.rain > 0)
                        ? 'Es posible que llueva en los próximos días. Ten en cuenta el pronóstico al planificar tus actividades.'
                        : 'Por ahora no se esperan lluvias. Vuelve a consultar antes de planificar tus actividades.',
                  ),
                ),
              ),
            if (history)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Las lluvias anteriores son una referencia y no predicen lluvias futuras.',
                ),
              ),
            ...data!.days.map(
              (day) => Card(
                child: ListTile(
                  leading: Icon(
                    day.rain > 0 ? Icons.water_drop : Icons.wb_sunny_outlined,
                    color: day.rain > 0 ? Colors.blue : Colors.orange,
                  ),
                  title: Text(date(day.date)),
                  subtitle: Text(
                    day.rain > 0
                        ? 'Posible lluvia · ${day.rain.toStringAsFixed(1)} mm'
                        : 'No se indica lluvia',
                  ),
                  trailing: day.probability == null
                      ? null
                      : Text('${day.probability}%'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Los pronósticos pueden cambiar. Las estimaciones de lluvia no están garantizadas.',
              style: TextStyle(color: Colors.black54),
            ),
            TextButton.icon(
              onPressed: refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Actualizar'),
            ),
          ],
        ],
      ),
    );
  }
}
