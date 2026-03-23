import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Force landscape for HUD feel
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeRight,
    DeviceOrientation.landscapeLeft,
  ]);
  
  // Hide status bar
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await Supabase.initialize(
    url: 'https://povfognvbnalkbphddfg.supabase.co',
    anonKey: 'sb_publishable_etUGCSJIFsJKoBsKan99dw_s9VaWZJg',
  );

  runApp(const SciFiHudApp());
}

// ---------------------------------------------------------
// Theme Constants
// ---------------------------------------------------------
const Color cBgDark = Color(0xFF020C17);
const Color cBgLight = Color(0xFF0B1F34);
const Color cGridLine = Color(0xFF0A2B44);
const Color cNeonCyan = Color(0xFF00F0FF);
const Color cNeonBlue = Color(0xFF0077D4);
const Color cNeonRed = Color(0xFFFF2A2A);

class SciFiHudApp extends StatelessWidget {
  const SciFiHudApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sci-Fi HUD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: cBgDark,
        fontFamily: 'monospace',
      ),
      home: const HudDashboardScreen(),
    );
  }
}

// ---------------------------------------------------------
// Main Screen
// ---------------------------------------------------------
class HudDashboardScreen extends StatefulWidget {
  const HudDashboardScreen({super.key});

  @override
  State<HudDashboardScreen> createState() => _HudDashboardScreenState();
}

class _HudDashboardScreenState extends State<HudDashboardScreen> {
  final _supabase = Supabase.instance.client;
  final _mapController = MapController();
  LatLng? _lastPosition;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background Grid
          Positioned.fill(child: CustomPaint(painter: GridPainter())),
          
          // Data Stream Body
          Positioned.fill(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _supabase
                  .from('telemetrie_drone')
                  .stream(primaryKey: ['id'])
                  .order('timestamp', ascending: false)
                  .limit(30),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: cNeonCyan),
                  );
                }
                
                final data = snapshot.data;
                if (data == null || data.isEmpty) {
                  return const Center(child: Text('WAITING FOR SIGNAL...', style: TextStyle(color: cNeonCyan, letterSpacing: 3)));
                }

                return _buildHudContent(data);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHudContent(List<Map<String, dynamic>> rawData) {
    final latest = rawData.first;
    final chartData = rawData.reversed.toList();
    
    final int battery = latest['batterie'] ?? 0;
    final double altitude = (latest['altitude'] ?? 0.0).toDouble();
    final double vitesse = (latest['vitesse'] ?? 0.0).toDouble();

    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // LEFT PANEL
          Expanded(
            flex: 3,
            child: Column(
              children: [
                Expanded(
                  flex: 3,
                  child: HudPanel(
                    title: 'ALTITUDE / VITESSE (FUSION)',
                    child: _buildCombinedChart(chartData),
                  ),
                ),
                const SizedBox(height: 10),
                const Expanded(
                  flex: 2,
                  child: HudPanel(
                    title: 'ESPACE RADAR',
                    hasTitle: false,
                    child: Center(child: RadarWidget()),
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(width: 10),
          
          // CENTER PANEL (MAP)
          Expanded(
            flex: 4,
            child: Column(
              children: [
                _buildTopInfo(battery),
                const SizedBox(height: 10),
                Expanded(
                  child: HudPanel(
                    title: 'LOCALISATION SATELLITE',
                    child: _buildCenteredMap(latest),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),
          
          // RIGHT PANEL
          Expanded(
            flex: 3,
            child: Column(
              children: [
                Expanded(flex: 1, child: _buildKpiPanel('ALTITUDE', altitude, 'M', cNeonCyan)),
                const SizedBox(height: 10),
                Expanded(flex: 1, child: _buildKpiPanel('VITESSE', vitesse, 'KM/H', cNeonBlue)),
                const SizedBox(height: 10),
                Expanded(
                  flex: 2,
                  child: HudPanel(
                    title: 'SYSTEM STATUS',
                    child: _buildSystemStatus(battery),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  flex: 2,
                  child: HudPanel(
                    title: 'DATALINK ACTIVITY',
                    child: _buildMiniChart(chartData),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopInfo(int battery) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'WARRIORS',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 3),
            ),
            Text(
              'Uplink: STABLE // Latency: 24ms',
              style: TextStyle(fontSize: 10, color: cNeonCyan.withOpacity(0.7)),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: battery < 20 ? cNeonRed : cNeonCyan),
            color: (battery < 20 ? cNeonRed : cNeonCyan).withOpacity(0.1),
          ),
          child: Row(
            children: [
              Icon(battery < 20 ? Icons.warning_amber_rounded : Icons.bolt, color: battery < 20 ? cNeonRed : cNeonCyan, size: 16),
              const SizedBox(width: 6),
              Text(
                'PWR: $battery%',
                style: TextStyle(color: battery < 20 ? cNeonRed : cNeonCyan, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildCombinedChart(List<Map<String, dynamic>> chartData) {
    if (chartData.isEmpty) return const SizedBox();

    List<FlSpot> altSpots = [];
    List<FlSpot> speedSpots = [];

    double minY = double.infinity;
    double maxY = -double.infinity;

    for (int i = 0; i < chartData.length; i++) {
      final alt = (chartData[i]['altitude'] ?? 0.0).toDouble();
      final speed = (chartData[i]['vitesse'] ?? 0.0).toDouble();
      
      altSpots.add(FlSpot(i.toDouble(), alt));
      speedSpots.add(FlSpot(i.toDouble(), speed));

      if (alt < minY) minY = alt;
      if (alt > maxY) maxY = alt;
      if (speed < minY) minY = speed;
      if (speed > maxY) maxY = speed;
    }

    if (minY == double.infinity) minY = 0;
    if (maxY == -double.infinity) maxY = 100;
    final yP = (maxY - minY) * 0.2 + 5;
    minY = (minY - yP).clamp(0.0, double.infinity);
    maxY += yP;

    return Padding(
      padding: const EdgeInsets.only(top: 20, right: 10, bottom: 5),
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: true,
            getDrawingHorizontalLine: (val) => FlLine(color: cNeonCyan.withOpacity(0.1), strokeWidth: 1),
            getDrawingVerticalLine: (val) => FlLine(color: cNeonCyan.withOpacity(0.05), strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            show: true,
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: 5,
                getTitlesWidget: (v, m) => Text('-${(30 - v).toInt()}s', style: TextStyle(color: cNeonCyan.withOpacity(0.5), fontSize: 9)),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: (maxY - minY) / 4 > 0 ? (maxY - minY) / 4 : 10,
                getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: TextStyle(color: cNeonCyan.withOpacity(0.5), fontSize: 9)),
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          minX: 0,
          maxX: (chartData.length - 1).toDouble() > 0 ? (chartData.length - 1).toDouble() : 1,
          minY: minY,
          maxY: maxY,
          lineBarsData: [
            // Altitude Line (Blue)
            LineChartBarData(
              spots: altSpots,
              isCurved: true,
              color: cNeonBlue,
              barWidth: 2,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: cNeonBlue.withOpacity(0.3),
              ),
            ),
            // Speed Line (Cyan)
            LineChartBarData(
              spots: speedSpots,
              isCurved: true,
              color: cNeonCyan,
              barWidth: 2,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: cNeonCyan.withOpacity(0.3),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenteredMap(Map<String, dynamic> latest) {
    final lat = (latest['latitude'] ?? 0.0).toDouble();
    final lng = (latest['longitude'] ?? 0.0).toDouble();
    final position = LatLng(lat, lng);

    // Animate smoothly to new position
    if (_lastPosition != null &&
        (_lastPosition!.latitude != lat || _lastPosition!.longitude != lng)) {
      Future.microtask(() {
        _mapController.move(position, _mapController.camera.zoom);
      });
    }
    _lastPosition = position;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: position,
          initialZoom: 16.0,
        ),
        children: [
          TileLayer(
            urlTemplate:
                'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
            subdomains: const ['a', 'b', 'c', 'd'],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: position,
                width: 60,
                height: 60,
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: cNeonCyan.withOpacity(0.6),
                            blurRadius: 16,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.navigation, color: cNeonCyan, size: 32),
                    ),
                    const Text('WARRIORS', style: TextStyle(color: cNeonCyan, fontSize: 8, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiveMap(Map<String, dynamic> latest) {
    final lat = (latest['latitude'] ?? 0.0).toDouble();
    final lng = (latest['longitude'] ?? 0.0).toDouble();
    final position = LatLng(lat, lng);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: FlutterMap(
        options: MapOptions(
          initialCenter: position,
          initialZoom: 16.0,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
            subdomains: const ['a', 'b', 'c', 'd'],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: position,
                width: 50,
                height: 50,
                child: const Icon(Icons.gps_fixed, color: cNeonCyan, size: 28),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSystemStatus(int battery) {
    int lines = 10;
    int activeLines = (battery / 10).ceil();
    bool critical = battery <= 20;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('MAIN POWER CELL', style: TextStyle(color: Colors.white, fontSize: 10, letterSpacing: 1)),
            Text('${battery}%', style: TextStyle(color: critical ? cNeonRed : cNeonCyan, fontSize: 10, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: List.generate(lines, (index) {
            bool isActive = index < activeLines;
            return Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                height: 12,
                color: isActive ? (critical ? cNeonRed : cNeonCyan) : cNeonCyan.withOpacity(0.1),
              ),
            );
          }),
        ),
        const SizedBox(height: 15),
        _buildStatRow('CORE TEMP', '42°C', 0.4),
        const SizedBox(height: 5),
        _buildStatRow('ROTORS', '94%', 0.94),
        const SizedBox(height: 5),
        _buildStatRow('SIGNAL AMT', '88%', 0.88),
      ],
    );
  }

  Widget _buildStatRow(String lbl, String val, double fill) {
    return Row(
      children: [
        SizedBox(width: 70, child: Text(lbl, style: TextStyle(color: cNeonCyan.withOpacity(0.7), fontSize: 9))),
        Expanded(
          child: Stack(
            children: [
              Container(height: 4, color: cGridLine),
              FractionallySizedBox(
                widthFactor: fill,
                child: Container(height: 4, color: cNeonBlue),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(width: 30, child: Text(val, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold), textAlign: TextAlign.right)),
      ],
    );
  }

  Widget _buildKpiPanel(String title, double value, String unit, Color primaryColor) {
    return HudPanel(
      hasTitle: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, style: TextStyle(color: primaryColor.withOpacity(0.8), letterSpacing: 2, fontSize: 10)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value.toStringAsFixed(1), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(width: 4),
              Text(unit, style: TextStyle(fontSize: 12, color: primaryColor)),
            ],
          ),
        ],
      ),
    );
  }

  // A generic mini wave chart for Datastream 
  Widget _buildMiniChart(List<Map<String, dynamic>> data) {
    if (data.isEmpty) return const SizedBox();
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceEvenly,
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        maxY: 120, // arbitrary
        barGroups: List.generate(data.length > 20 ? 20 : data.length, (index) {
          final val = ((data[index]['altitude'] ?? 0) + (data[index]['vitesse'] ?? 0)).toDouble();
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: val == 0 ? 5 : val,
                color: cNeonCyan.withOpacity(0.7),
                width: 4,
                borderRadius: BorderRadius.zero,
              ),
            ],
          );
        }),
      ),
    );
  }
}

// ---------------------------------------------------------
// RADAR WIDGET
// ---------------------------------------------------------
class RadarWidget extends StatefulWidget {
  const RadarWidget({super.key});
  @override
  State<RadarWidget> createState() => _RadarWidgetState();
}

class _RadarWidgetState extends State<RadarWidget> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  
  // Random dots to represent tracking objects
  final List<Offset> _dots = List.generate(5, (_) => Offset(math.Random().nextDouble() * 2 - 1, math.Random().nextDouble() * 2 - 1));

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          painter: RadarPainter(_controller.value, _dots),
          child: const Center(),
        );
      },
    );
  }
}

class RadarPainter extends CustomPainter {
  final double sweepProgress;
  final List<Offset> dots;

  RadarPainter(this.sweepProgress, this.dots);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2.2;
    
    // Background circles
    final paintCircles = Paint()
      ..color = cNeonCyan.withOpacity(0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(center, radius * (i / 4), paintCircles);
    }
    canvas.drawCircle(center, 2, Paint()..color=cNeonCyan);

    // Crosshairs
    canvas.drawLine(Offset(center.dx - radius, center.dy), Offset(center.dx + radius, center.dy), paintCircles);
    canvas.drawLine(Offset(center.dx, center.dy - radius), Offset(center.dx, center.dy + radius), paintCircles);

    // Sweep gradient
    final sweepAngle = sweepProgress * 2 * math.pi;
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        colors: [cNeonCyan.withOpacity(0.0), cNeonCyan.withOpacity(0.5), cNeonCyan.withOpacity(0.8)],
        stops: const [0.0, 0.95, 1.0],
        transform: GradientRotation(sweepAngle - math.pi / 2),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;
    
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), sweepAngle - math.pi / 2 - math.pi / 3, math.pi / 3, true, sweepPaint);

    // Draw dots
    final dotPaint = Paint()..color = Colors.white;
    final dotGlow = Paint()
      ..color = cNeonCyan
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    for (var dot in dots) {
      final point = Offset(center.dx + dot.dx * radius * 0.8, center.dy + dot.dy * radius * 0.8);
      // Fading effect based on sweep angle
      double angleToDot = math.atan2(point.dy - center.dy, point.dx - center.dx);
      if (angleToDot < 0) angleToDot += 2 * math.pi;
      
      double angleDiff = sweepAngle - angleToDot;
      if (angleDiff < 0) angleDiff += 2 * math.pi;
      
      final opacity = math.max(0.0, 1.0 - (angleDiff / (math.pi)));
      
      dotPaint.color = Colors.white.withOpacity(opacity);
      dotGlow.color = cNeonCyan.withOpacity(opacity);
      
      canvas.drawCircle(point, 3, dotGlow);
      canvas.drawCircle(point, 2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ---------------------------------------------------------
// HUD PANEL (Chamfered Container)
// ---------------------------------------------------------
class HudPanel extends StatelessWidget {
  final Widget child;
  final String title;
  final bool hasTitle;

  const HudPanel({super.key, required this.child, this.title = '', this.hasTitle = true});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: HudPanelPainter(),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasTitle) ...[
              Text(
                title,
                style: TextStyle(
                  color: cNeonCyan.withOpacity(0.8),
                  fontSize: 10,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
            ],
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class HudPanelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cut = 15.0; // corner cut size
    
    final path = Path()
      ..moveTo(0, cut)
      ..lineTo(cut, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - cut)
      ..lineTo(size.width - cut, size.height)
      ..lineTo(0, size.height)
      ..close();

    final bgPaint = Paint()
      ..color = cBgLight.withOpacity(0.3)
      ..style = PaintingStyle.fill;
    
    final borderPaint = Paint()
      ..color = cNeonCyan.withOpacity(0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawPath(path, bgPaint);
    canvas.drawPath(path, borderPaint);

    // Decorator blocks
    final decoPaint = Paint()..color = cNeonCyan..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(0, cut, 2, 10), decoPaint);
    canvas.drawRect(Rect.fromLTWH(size.width - cut - 10, size.height - 2, 10, 2), decoPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------
// BG GRID PAINTER
// ---------------------------------------------------------
class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = cGridLine.withOpacity(0.3)
      ..strokeWidth = 1.0;

    final step = 40.0;
    for (double x = 0; x < size.width; x += step) canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    for (double y = 0; y < size.height; y += step) canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
