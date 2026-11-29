import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:workmanager/workmanager.dart';
import 'notifications.dart';
import 'weather_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeNotifications();
  await Workmanager().initialize(callbackDispatcher);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Siembra a Tiempo',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff527347),
        surface: const Color(0xfff8f8f1),
      ),
      scaffoldBackgroundColor: const Color(0xfff8f8f1),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xfff8f8f1)),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: const HomeScreen(),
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
          tooltip: 'About',
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'Siembra a Tiempo',
            applicationVersion: '1.0',
            children: const [
              Text(
                'Weather information from Open-Meteo. Forecasts may change and historical rainfall does not guarantee future rain.',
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
      label: const Text('Add plot'),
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
                            'Plan with the rain',
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'See the forecast for each of your plots and plan your next steps.',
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
                'My plots',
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
                          'No plots yet',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Add a plot to see its rain forecast.',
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
        throw Exception('Turn on location services first.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is needed to use GPS.');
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add a plot')),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Give your plot a name',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: name,
            decoration: const InputDecoration(
              labelText: 'Plot name',
              prefixIcon: Icon(Icons.grass),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Enter a plot name' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: zone,
            decoration: const InputDecoration(
              labelText: 'Zone or sector',
              prefixIcon: Icon(Icons.place_outlined),
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Enter a zone' : null,
          ),
          const SizedBox(height: 24),
          Text(
            'Choose a location',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('Use your current location or select a point on the map.'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: locating ? null : locate,
            icon: const Icon(Icons.my_location),
            label: Text(
              locating ? 'Finding location...' : 'Use current location',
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
            label: const Text('Choose on map'),
          ),
          if (latitude != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Selected: ${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}',
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              if (latitude == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Choose a location first.')),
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
            child: const Text('Save plot'),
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
      math.atan(((math.exp(math.pi * (1 - 2 * y / math.pow(2, zoom))) - math.exp(-math.pi * (1 - 2 * y / math.pow(2, zoom)))) / 2)) *
      180 /
      math.pi;
  @override
  Widget build(BuildContext context) {
    final x = tileX(lon).floor();
    final y = tileY(lat).floor();
    final count = 1 << zoom;
    return Scaffold(
      appBar: AppBar(title: const Text('Choose a location')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Tap the map to select a point. Use the arrows to move.',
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
            'Â© OpenStreetMap contributors',
            style: TextStyle(fontSize: 11),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Zoom out',
                onPressed: zoom > 2 ? () => setState(() => zoom--) : null,
                icon: const Icon(Icons.remove),
              ),
              IconButton(
                tooltip: 'Move west',
                onPressed: () => setState(
                  () => lon = (lon - 360 / count).clamp(-179.9, 179.9),
                ),
                icon: const Icon(Icons.arrow_back),
              ),
              IconButton(
                tooltip: 'Move north',
                onPressed: () => setState(() => lat = fromY(tileY(lat) - 1)),
                icon: const Icon(Icons.arrow_upward),
              ),
              IconButton(
                tooltip: 'Move south',
                onPressed: () => setState(() => lat = fromY(tileY(lat) + 1)),
                icon: const Icon(Icons.arrow_downward),
              ),
              IconButton(
                tooltip: 'Move east',
                onPressed: () => setState(
                  () => lon = (lon + 360 / count).clamp(-179.9, 179.9),
                ),
                icon: const Icon(Icons.arrow_forward),
              ),
              IconButton(
                tooltip: 'Zoom in',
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
                child: const Text('Confirm location'),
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
            tooltip: 'Delete plot',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Delete this plot?'),
                  content: Text('Remove ${plot.name} from your saved plots?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete'),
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
              title: const Text('Rain alerts'),
              subtitle: const Text(
                'Check for rain automatically when connected',
              ),
              secondary: const Icon(Icons.notifications_outlined),
              value: plot.alerts,
              onChanged: (value) async {
                if (value && !await enableNotifications()) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Allow notifications in Android settings to receive alerts.',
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
                label: Text('Forecast'),
                icon: Icon(Icons.cloud_outlined),
              ),
              ButtonSegment(
                value: true,
                label: Text('History'),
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
              'Next 15 days',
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
                  'No saved data is available. Connect to the internet and try again.',
                  textAlign: TextAlign.center,
                ),
                TextButton.icon(
                  onPressed: refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            )
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                '${offline ? 'Offline Â· Saved' : 'Updated'}: ${date(data!.updatedAt)} ${data!.updatedAt.hour.toString().padLeft(2, '0')}:${data!.updatedAt.minute.toString().padLeft(2, '0')}',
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
                        ? 'Rain is possible in the coming days. Consider the forecast when planning field work.'
                        : 'No rain is currently forecast. Check again before planning field work.',
                  ),
                ),
              ),
            if (history)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Past rainfall is a reference, not a prediction of future rain.',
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
                        ? 'Rain possible Â· ${day.rain.toStringAsFixed(1)} mm'
                        : 'No rain indicated',
                  ),
                  trailing: day.probability == null
                      ? null
                      : Text('${day.probability}%'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Forecasts can change. Rainfall estimates are not guaranteed.',
              style: TextStyle(color: Colors.black54),
            ),
            TextButton.icon(
              onPressed: refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ],
      ),
    );
  }
}

