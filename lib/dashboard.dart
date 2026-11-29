import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'main.dart' show PlotForm;
import 'notifications.dart';
import 'weather_repository.dart';

const _green = Color(0xff145127);
const _ink = Color(0xff103b22);
const _cream = Color(0xfff3f0e5);
const _lightGreen = Color(0xffd3e5c9);

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final repository = WeatherRepository();
  List<Plot> plots = [];
  Plot? selected;
  WeatherData? weather;
  bool loading = true;
  bool fetching = false;
  bool offline = false;
  bool fullForecast = false;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  // Recupera los terrenos guardados y consulta el primero disponible.
  Future<void> load() async {
    final saved = await repository.loadPlots();
    if (!mounted) return;
    setState(() {
      plots = saved;
      selected = saved.isEmpty ? null : saved.first;
      loading = false;
    });
    if (selected != null) await refresh();
  }

  Future<void> persist() async {
    await repository.savePlots(plots);
    await configureBackgroundChecks(plots.any((plot) => plot.alerts));
    if (mounted) setState(() {});
  }

  // Si la consulta falla, muestra únicamente la última respuesta guardada.
  Future<void> refresh() async {
    final plot = selected;
    if (plot == null) return;
    setState(() {
      fetching = true;
      weather = null;
    });
    WeatherData? result;
    var failed = false;
    try {
      result = await repository.fetch(plot);
    } catch (_) {
      failed = true;
      result = await repository.cached('forecast_${plot.id}');
    }
    if (!mounted || selected?.id != plot.id) return;
    setState(() {
      weather = result;
      offline = failed;
      fetching = false;
    });
  }

  Future<void> addPlot() async {
    final plot = await Navigator.push<Plot>(
      context,
      MaterialPageRoute(builder: (_) => const PlotForm()),
    );
    if (plot == null || !mounted) return;
    setState(() {
      plots.add(plot);
      selected = plot;
      tab = 0;
    });
    await persist();
    await refresh();
  }

  Future<void> selectPlot(Plot plot) async {
    if (selected?.id == plot.id) return;
    setState(() {
      selected = plot;
    });
    await refresh();
  }

  Future<void> setAlerts(bool value) async {
    final plot = selected;
    if (plot == null) return;
    if (value && !await enableNotifications()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Permite las notificaciones en los ajustes de Android.',
            ),
          ),
        );
      }
      return;
    }
    setState(() => plot.alerts = value);
    await persist();
  }

  @override
  Widget build(BuildContext context) {
    Widget page;
    if (loading) {
      page = const Center(child: CircularProgressIndicator());
    } else if (tab == 1) {
      page = plotsPage();
    } else if (tab == 2) {
      page = alertsPage();
    } else if (tab == 3) {
      page = selected == null
          ? emptyState()
          : HistoryPage(
              key: ValueKey(selected!.id),
              plot: selected!,
              repository: repository,
            );
    } else {
      page = homePage();
    }
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            BrandHeader(onAlerts: () => setState(() => tab = 2)),
            Expanded(child: page),
            bottomNavigation(),
          ],
        ),
      ),
    );
  }

  Widget bottomNavigation() {
    const labels = ['Inicio', 'Terrenos', 'Avisos', 'Historial'];
    const icons = [
      Icons.home_outlined,
      Icons.grass,
      Icons.notifications_none,
      Icons.history,
    ];
    return Container(
      color: const Color(0xfffffdf4),
      padding: EdgeInsets.fromLTRB(
        8,
        5,
        8,
        math.max(6, MediaQuery.paddingOf(context).bottom),
      ),
      child: Row(
        children: List.generate(
          4,
          (index) => Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() {
                tab = index;
                fullForecast = false;
              }),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tab == index ? _lightGreen : Colors.transparent,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      icons[index],
                      color: tab == index ? _ink : Colors.black87,
                      size: 24,
                    ),
                  ),
                  Text(
                    labels[index],
                    style: TextStyle(
                      fontSize: 11,
                      color: tab == index ? _ink : Colors.black87,
                      fontWeight: tab == index
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget plotSelector() => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: const Color(0xfff8f6ec),
      border: Border.all(color: const Color(0xffd7d2c4)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.location_on, color: _ink),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<Plot>(
              isExpanded: true,
              value: selected,
              hint: const Text('Selecciona un terreno'),
              items: plots
                  .map(
                    (plot) => DropdownMenuItem(
                      value: plot,
                      child: Text(
                        plot.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _ink,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (plot) {
                if (plot != null) selectPlot(plot);
              },
            ),
          ),
        ),
      ],
    ),
  );

  Widget emptyState() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.grass, size: 56, color: _green),
          const SizedBox(height: 12),
          const Text(
            'Aún no tienes terrenos',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: _ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Agrega un terreno para consultar su pronóstico de lluvia.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          GreenButton(
            label: 'Agregar terreno',
            icon: Icons.add_circle_outline,
            onPressed: addPlot,
          ),
        ],
      ),
    ),
  );

  Widget homePage() {
    if (selected == null) return emptyState();
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
        children: [
          plotSelector(),
          if (fetching)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (weather == null) ...[
            const SizedBox(height: 25),
            const Icon(Icons.cloud_off, size: 48, color: _green),
            const SizedBox(height: 12),
            const Text(
              'No hay datos guardados. Conéctate a internet para consultar el pronóstico.',
              textAlign: TextAlign.center,
            ),
            TextButton(onPressed: refresh, child: const Text('Reintentar')),
          ] else ...[
            if (offline) offlineBanner(),
            if (fullForecast) ...[
              IllustrationBanner(
                title: 'Pronóstico de 15 días',
                subtitle: '',
                icon: Icons.calendar_month,
              ),
              const SizedBox(height: 10),
              forecastGrid(weather!.days),
              const SizedBox(height: 10),
              const Center(
                child: Text(
                  'El pronóstico puede cambiar.',
                  style: TextStyle(color: Colors.brown, fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => fullForecast = false),
                child: const Text('Volver al inicio'),
              ),
            ] else ...[
              weatherHero(),
              const SizedBox(height: 12),
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.calendar_month, size: 20, color: _ink),
                        SizedBox(width: 8),
                        Text(
                          'Pronóstico de 5 días',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    forecastGrid(weather!.days.take(5).toList()),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GreenButton(
                label: 'Ver pronóstico de 15 días',
                icon: Icons.calendar_month,
                onPressed: () => setState(() => fullForecast = true),
              ),
            ],
            updatedLabel(weather!),
            if (offline)
              const SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Consejos básicos',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                        color: _ink,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      '• Si se esperan lluvias, prepara la siembra con anticipación.\n• Evita sembrar si el terreno está saturado.\n• Revisa el pronóstico cuando vuelva la conexión.',
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget weatherHero() {
    final rainy = weather!.days.where((day) => day.rain > 0).toList();
    return IllustrationBanner(
      title: rainy.isEmpty ? 'Sin lluvia prevista' : 'Se espera lluvia',
      subtitle: rainy.isEmpty
          ? 'Consulta el pronóstico antes de planificar.'
          : 'Condiciones para planificar tu siembra.',
      icon: rainy.isEmpty ? Icons.wb_sunny_outlined : Icons.thunderstorm,
      footer: rainy.isEmpty
          ? 'Sin lluvia en los próximos días'
          : 'Próxima lluvia: ${formatDate(rainy.first.date)}',
    );
  }

  Widget offlineBanner() => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xffffe6ab),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Row(
      children: [
        Icon(Icons.wifi_off, color: Colors.brown),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'Sin conexión o servicio no disponible. Estás viendo la última información guardada.',
          ),
        ),
      ],
    ),
  );

  Widget forecastGrid(List<WeatherDay> days) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: days.length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 5,
      mainAxisExtent: 100,
      crossAxisSpacing: 3,
      mainAxisSpacing: 5,
    ),
    itemBuilder: (context, index) {
      final day = days[index];
      final rain = day.rain > 0;
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 1),
        decoration: BoxDecoration(
          color: rain ? const Color(0xffd7eaf4) : const Color(0xfff2f1e9),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Text(
              shortDate(day.date),
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
            ),
            Icon(
              rain ? Icons.thunderstorm : Icons.wb_sunny_outlined,
              color: rain ? const Color(0xff248fc8) : const Color(0xffdcad35),
              size: 27,
            ),
            Text(
              day.high == null || day.low == null
                  ? '— / —'
                  : '${day.high!.round()}° / ${day.low!.round()}°',
              style: const TextStyle(fontSize: 10),
            ),
            Text(
              '${day.rain.toStringAsFixed(1)} mm',
              style: const TextStyle(fontSize: 9),
            ),
            Text(
              day.probability == null ? '—' : '${day.probability}%',
              style: const TextStyle(
                fontSize: 10,
                color: Color(0xff1975a9),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget updatedLabel(WeatherData data) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Center(
      child: Text(
        '⟳  Última actualización: ${formatDate(data.updatedAt)} ${data.updatedAt.hour.toString().padLeft(2, '0')}:${data.updatedAt.minute.toString().padLeft(2, '0')}',
        style: const TextStyle(fontSize: 11, color: Colors.black54),
      ),
    ),
  );

  Widget plotsPage() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
    children: [
      const Row(
        children: [
          Icon(Icons.grass, color: _ink, size: 28),
          SizedBox(width: 8),
          Text(
            'Mis terrenos',
            style: TextStyle(
              fontSize: 22,
              color: _ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      const SizedBox(height: 5),
      const Text(
        'Administra tus terrenos guardados y consulta el pronóstico de cada uno.',
        style: TextStyle(color: Colors.black54),
      ),
      const SizedBox(height: 14),
      if (plots.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: Text('Aún no tienes terrenos guardados.')),
        ),
      ...plots.map(
        (plot) => Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: SurfaceCard(
            child: InkWell(
              onTap: () async {
                await selectPlot(plot);
                if (mounted) {
                  setState(() {
                    tab = 0;
                    fullForecast = false;
                  });
                }
              },
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/fields.png',
                      width: 65,
                      height: 60,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plot.name,
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '📍 ${plot.zone}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: _ink),
                  PopupMenuButton<String>(
                    tooltip: 'Opciones del terreno',
                    onSelected: (value) async {
                      if (value != 'delete') return;
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('¿Eliminar terreno?'),
                          content: Text(
                            'Se eliminará ${plot.name} de tus terrenos guardados.',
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
                      if (confirmed != true || !mounted) return;
                      setState(() {
                        plots.remove(plot);
                        if (selected?.id == plot.id) {
                          selected = plots.isEmpty ? null : plots.first;
                          weather = null;
                        }
                      });
                      await persist();
                      if (selected != null) await refresh();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Eliminar terreno'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 18),
      GreenButton(
        label: 'Agregar terreno',
        icon: Icons.add_circle_outline,
        onPressed: addPlot,
      ),
    ],
  );

  Widget alertsPage() {
    if (selected == null) return emptyState();
    final rainy = weather?.days.where((day) => day.rain > 0).toList() ?? [];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        const Text(
          'Avisos',
          style: TextStyle(
            fontSize: 23,
            color: _ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        plotSelector(),
        SurfaceCard(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.notifications_none, color: _ink),
            title: const Text(
              'Recibir avisos de lluvia',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            value: selected!.alerts,
            activeThumbColor: _green,
            onChanged: setAlerts,
          ),
        ),
        const SizedBox(height: 12),
        IllustrationBanner(
          title: rainy.isEmpty ? 'Consulta de lluvia' : 'Se espera lluvia',
          subtitle: rainy.isEmpty
              ? 'Revisa el pronóstico actualizado de tu terreno.'
              : 'En ${selected!.name}, a partir del ${formatDate(rainy.first.date)}.',
          icon: Icons.thunderstorm,
        ),
        const SizedBox(height: 12),
        const SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.check_box, color: _green),
                title: Text(
                  'Revisión automática',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Android comprueba periódicamente si se espera lluvia hoy.',
                ),
              ),
              Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.location_on_outlined, color: _green),
                title: Text(
                  'Avisos por terreno',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Activa los avisos para cada terreno que quieras consultar.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xffd2e9f4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, color: Color(0xff23638d)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Los avisos necesitan conexión y pueden retrasarse por el ahorro de batería.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String shortDate(DateTime date) {
  const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  return '${weekdays[date.weekday - 1]} ${date.day}';
}

String formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xfffffdf5),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xffe7e2d5)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .06),
          blurRadius: 5,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: child,
  );
}

class GreenButton extends StatelessWidget {
  const GreenButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: _green,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
    ),
  );
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.onAlerts});
  final VoidCallback? onAlerts;
  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _HeaderClipper(),
    child: SizedBox(
      height: 104,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/fields.png',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xff063b25),
                  Color(0xdd073d28),
                  Color(0x33305725),
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
          if (onAlerts != null)
            Positioned(
              left: 18,
              top: 12,
              child: Row(
                children: [
                  const SizedBox(
                    width: 53,
                    height: 50,
                    child: CustomPaint(painter: _LogoPainter()),
                  ),
                  Container(
                    width: 1,
                    height: 42,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: Colors.white54,
                  ),
                  const Text(
                    'Siembra a\nTiempo',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      height: .95,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          Positioned(
            right: 10,
            top: 9,
            child: IconButton(
              tooltip: 'Avisos',
              onPressed: onAlerts,
              icon: const Icon(Icons.notifications_none, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}

class _HeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - 12)
    ..quadraticBezierTo(
      size.width * .25,
      size.height - 37,
      size.width * .55,
      size.height - 12,
    )
    ..quadraticBezierTo(
      size.width * .8,
      size.height + 5,
      size.width,
      size.height - 12,
    )
    ..lineTo(size.width, 0)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

// Dibuja las hojas blancas y los surcos del símbolo de la marca.
class _LogoPainter extends CustomPainter {
  const _LogoPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 66, size.height / 70);
    canvas.translate(-21, -18);
    final white = Paint()..color = Colors.white;
    final gold = Paint()
      ..color = const Color(0xffd9a341)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    final lime = Paint()
      ..color = const Color(0xff93c761)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    final leaf = Path()
      ..moveTo(50, 45)
      ..cubicTo(34, 44, 28, 33, 28, 20)
      ..cubicTo(42, 20, 51, 29, 50, 45)
      ..close();
    canvas.drawPath(leaf, white);
    final other = Path()
      ..moveTo(53, 45)
      ..cubicTo(53, 29, 64, 20, 80, 19)
      ..cubicTo(78, 34, 68, 43, 53, 45)
      ..close();
    canvas.drawPath(other, white);
    canvas.drawPath(
      Path()
        ..moveTo(22, 58)
        ..cubicTo(33, 56, 42, 58, 50, 64),
      lime,
    );
    canvas.drawPath(
      Path()
        ..moveTo(25, 66)
        ..cubicTo(31, 63, 36, 63, 41, 65),
      lime,
    );
    canvas.drawPath(
      Path()
        ..moveTo(31, 77)
        ..cubicTo(43, 63, 58, 57, 82, 57),
      gold,
    );
    canvas.drawPath(
      Path()
        ..moveTo(50, 83)
        ..cubicTo(58, 72, 68, 69, 82, 69),
      gold,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class IllustrationBanner extends StatelessWidget {
  const IllustrationBanner({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.footer,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final String? footer;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 145),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xffb7deef), Color(0xffe8f5f5), Color(0xffabd67f)],
      ),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _HillsPainter())),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 58, color: const Color(0xff218fca)),
                    Container(
                      height: 53,
                      width: 1,
                      color: Colors.black26,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 20,
                              height: 1.08,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              subtitle,
                              style: const TextStyle(
                                color: Color(0xff36504d),
                                fontSize: 13,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 25),
                if (footer != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xff12679b),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      footer!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _HillsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xff93c86d);
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height * .8)
        ..quadraticBezierTo(
          size.width * .35,
          size.height * .62,
          size.width * .65,
          size.height * .81,
        )
        ..quadraticBezierTo(
          size.width * .85,
          size.height * .7,
          size.width,
          size.height * .72,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      p,
    );
    p.color = const Color(0xff60a34e);
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height * .92)
        ..quadraticBezierTo(
          size.width * .45,
          size.height * .75,
          size.width,
          size.height * .89,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.plot, required this.repository});
  final Plot plot;
  final WeatherRepository repository;
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late int year;
  bool trends = false;
  bool loading = true;
  bool usingCache = false;
  List<double?> totals = List.filled(12, null);
  DateTime? updated;

  @override
  void initState() {
    super.initState();
    year = DateTime.now().year - 1;
    load();
  }

  // Suma los registros diarios de cada mes para construir la gráfica anual.
  Future<void> load() async {
    final requestedYear = year;
    setState(() {
      loading = true;
      updated = null;
    });
    var cachedAny = false;
    final results = await Future.wait(
      List.generate(12, (index) async {
        final month = DateTime(requestedYear, index + 1);
        if (!month.isBefore(
          DateTime(DateTime.now().year, DateTime.now().month),
        )) {
          return null;
        }
        WeatherData? data;
        try {
          data = await widget.repository.fetch(widget.plot, month: month);
        } catch (_) {
          cachedAny = true;
          data = await widget.repository.cached(
            'history_${widget.plot.id}_${month.year}_${month.month}',
          );
        }
        return data;
      }),
    );
    if (!mounted || requestedYear != year) return;
    setState(() {
      totals = results
          .map(
            (data) => data?.days.fold<double>(0, (sum, day) => sum + day.rain),
          )
          .toList();
      final dates =
          results
              .whereType<WeatherData>()
              .map((data) => data.updatedAt)
              .toList()
            ..sort();
      updated = dates.isEmpty ? null : dates.first;
      usingCache = cachedAny;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    const months = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    final available = totals.whereType<double>().toList();
    final maxValue = available.isEmpty ? 0.0 : available.reduce(math.max);
    final wettest = maxValue > 0 ? totals.indexOf(maxValue) : -1;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
      children: [
        const Row(
          children: [
            Icon(Icons.bar_chart, color: _green, size: 27),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Historial y tendencias',
                style: TextStyle(
                  color: _ink,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xfff8f6ec),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xffd8d3c6)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: !trends ? _green : Colors.transparent,
                    foregroundColor: !trends ? Colors.white : _ink,
                  ),
                  onPressed: () => setState(() => trends = false),
                  child: const Text('Historial'),
                ),
              ),
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: trends ? _green : Colors.transparent,
                    foregroundColor: trends ? Colors.white : _ink,
                  ),
                  onPressed: () => setState(() => trends = true),
                  child: const Text('Tendencias'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Expanded(
              child: SurfaceCard(
                child: Row(
                  children: [
                    Icon(Icons.water_drop, color: Colors.blue, size: 18),
                    SizedBox(width: 5),
                    Text('Lluvia (mm)'),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SurfaceCard(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    isExpanded: true,
                    isDense: true,
                    value: year,
                    items:
                        List.generate(
                              11,
                              (index) => DateTime.now().year - index,
                            )
                            .map(
                              (y) =>
                                  DropdownMenuItem(value: y, child: Text('$y')),
                            )
                            .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => year = value);
                        load();
                      }
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const IllustrationBanner(
          title: 'Historial de lluvias',
          subtitle: 'Precipitación mensual del año seleccionado.',
          icon: Icons.thunderstorm,
        ),
        const SizedBox(height: 10),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (available.isEmpty)
          const SurfaceCard(
            child: Text(
              'No hay datos históricos guardados para este año. Conéctate a internet e inténtalo de nuevo.',
            ),
          )
        else ...[
          if (usingCache)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Algunos meses usan datos guardados o no están disponibles.',
                style: TextStyle(color: Colors.brown, fontSize: 12),
              ),
            ),
          SurfaceCard(
            child: SizedBox(
              height: 190,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(12, (index) {
                  final value = totals[index];
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          value == null ? '—' : value.toStringAsFixed(0),
                          style: const TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          height: value == null || maxValue == 0
                              ? 2
                              : math.max(3, 125 * value / maxValue),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xff299ed5),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          months[index],
                          style: const TextStyle(fontSize: 9),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SurfaceCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.trending_up, color: _green, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trends
                            ? 'Referencia de temporada'
                            : 'Tendencia de lluvias',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _ink,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        wettest < 0
                            ? 'No se registró lluvia en los datos disponibles.'
                            : '${months[wettest]} fue el mes con más lluvia entre los datos disponibles de $year (${maxValue.toStringAsFixed(0)} mm). Los registros anteriores no garantizan lluvias futuras.',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (updated != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Center(
                child: Text(
                  'Datos guardados desde: ${formatDate(updated!)}',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
