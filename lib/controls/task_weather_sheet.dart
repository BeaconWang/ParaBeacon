import 'package:flutter/material.dart';

import '../data/competition/competition_task.dart';
import '../data/weather_service.dart';
import '../data/weather_service_manager.dart';
import '../data/weather_units.dart';

/// Opens a compact weather summary for every turnpoint of [task].
Future<void> showTaskWeatherSheet(
  BuildContext context, {
  required CompetitionTask task,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => _TaskWeatherSheet(task: task),
  );
}

class _TaskWeatherSheet extends StatefulWidget {
  const _TaskWeatherSheet({required this.task});
  final CompetitionTask task;

  @override
  State<_TaskWeatherSheet> createState() => _TaskWeatherSheetState();
}

class _TaskWeatherSheetState extends State<_TaskWeatherSheet> {
  static const List<int> _leadHours = [0, 1, 2, 3, 4, 6, 8, 12];

  bool _loading = true;
  String? _error;
  List<WeatherData?> _forecasts = const [];
  DateTime? _reference;
  int _lead = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final points = widget.task.turnpoints;
    final results = await Future.wait(
      points.map((tp) async {
        try {
          return await WeatherServiceManager.instance.fetch(
            lat: tp.latitude,
            lon: tp.longitude,
            units: WeatherUnits.metric,
            forecastDays: 3,
          );
        } catch (_) {
          return null;
        }
      }),
    );
    if (!mounted) return;
    DateTime? ref;
    for (final d in results) {
      if (d != null && d.currentTime != null) {
        ref = d.currentTime;
        break;
      }
      if (d != null && d.hourly.isNotEmpty) {
        ref = d.hourly.first.time;
        break;
      }
    }
    setState(() {
      _loading = false;
      _forecasts = results;
      _reference = ref;
      _error = results.every((d) => d == null)
          ? 'Could not load weather for the task points.'
          : null;
    });
  }

  WeatherHour? _slotFor(WeatherData? data, int lead) {
    if (data == null || data.hourly.isEmpty) return null;
    final ref = _reference ?? data.currentTime;
    if (ref == null) return data.hourly.first;
    final target = ref.add(Duration(hours: lead));
    WeatherHour? best;
    var bestDelta = 1 << 60;
    for (final h in data.hourly) {
      final delta = (h.time.difference(target).inMinutes).abs();
      if (delta < bestDelta) {
        bestDelta = delta;
        best = h;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final points = widget.task.turnpoints;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, controller) {
        return ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Task weather',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (widget.task.name.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(widget.task.name, style: theme.textTheme.bodySmall),
              ),
            if (_reference != null)
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final lead in _leadHours)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(lead == 0 ? 'Now' : '+${lead}h'),
                          selected: _lead == lead,
                          onSelected: (_) => setState(() => _lead = lead),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else
              for (var i = 0; i < points.length; i++)
                _buildPointRow(points[i], i, _forecasts[i]),
          ],
        );
      },
    );
  }

  Widget _buildPointRow(Turnpoint tp, int index, WeatherData? data) {
    final slot = _slotFor(data, _lead);
    final theme = Theme.of(context);
    final wind = slot == null ? '--' : '${slot.windSpeed.round()} km/h';
    final gust = slot == null ? '--' : '${slot.windGusts.round()}';
    final temp = slot == null ? '--' : '${slot.temperature.round()}°C';
    final rain = slot == null ? '--' : '${slot.precipProbability.round()}%';
    final cape = slot?.cape == null ? '--' : '${slot!.cape!.round()}';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tp.name.trim().isEmpty ? 'Turnpoint' : tp.name,
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (slot != null)
                  Text(
                    '${slot.time.hour.toString().padLeft(2, '0')}:'
                    '${slot.time.minute.toString().padLeft(2, '0')}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (slot == null)
              Text('No forecast', style: theme.textTheme.bodySmall)
            else
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _metric(Icons.air, 'Wind $wind'),
                  _metric(Icons.speed, 'G $gust'),
                  _metric(Icons.thermostat, temp),
                  _metric(Icons.water_drop_outlined, 'Rain $rain'),
                  _metric(Icons.whatshot_outlined, 'CAPE $cape'),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _metric(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
