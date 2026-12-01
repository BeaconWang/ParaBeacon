import 'package:flutter/material.dart';

import '../data/altitude/isa_altitude.dart';
import '../l10n/app_localizations.dart';

/// Result of [showAltitudeCalibrationDialog].
///
/// A sea-level reference pressure plus the altitude it produces for the
/// pressure the dialog was opened with, so the pair is always consistent: an
/// altimeter set to [qnhHpa] and a sensor calibrated to [altitudeM] read the
/// same height.
@immutable
class AltitudeCalibration {
  const AltitudeCalibration({required this.qnhHpa, required this.altitudeM});

  /// Sea-level reference pressure (QNH) in hPa.
  final double qnhHpa;

  /// Barometric altitude (metres AMSL).
  final double altitudeM;
}

/// Dialog shared by the internal barometer and the Bluetooth vario.
///
/// Both entry points behave identically: the user types either the sea-level
/// pressure (QNH) or the current altitude, and the other field is recalculated
/// live from [pressureHpa] — the static pressure the sensor currently reports.
/// [basis] is an optional line under the fields describing that pressure; the
/// Bluetooth path omits it because the sensor only reports an altitude.
Future<AltitudeCalibration?> showAltitudeCalibrationDialog(
  BuildContext context, {
  required AppLocalizations l10n,
  required double pressureHpa,
  required double qnhHpa,
  required double? altitudeM,
  String? basis,
}) {
  return showDialog<AltitudeCalibration>(
    context: context,
    builder: (context) => _AltitudeCalibrationDialog(
      l10n: l10n,
      pressureHpa: pressureHpa,
      qnhHpa: qnhHpa,
      altitudeM: altitudeM,
      basis: basis,
    ),
  );
}

class _AltitudeCalibrationDialog extends StatefulWidget {
  const _AltitudeCalibrationDialog({
    required this.l10n,
    required this.pressureHpa,
    required this.qnhHpa,
    required this.altitudeM,
    this.basis,
  });

  final AppLocalizations l10n;
  final double pressureHpa;
  final double qnhHpa;
  final double? altitudeM;
  final String? basis;

  @override
  State<_AltitudeCalibrationDialog> createState() =>
      _AltitudeCalibrationDialogState();
}

enum _CalibrationField { qnh, altitude }

class _AltitudeCalibrationDialogState
    extends State<_AltitudeCalibrationDialog> {
  late final TextEditingController _qnhController;
  late final TextEditingController _altitudeController;

  /// Which field the user touched last; that one is authoritative on save.
  _CalibrationField _lastEdited = _CalibrationField.qnh;

  String? _qnhError;
  String? _altitudeError;

  @override
  void initState() {
    super.initState();
    _qnhController = TextEditingController(
      text: widget.qnhHpa.toStringAsFixed(2),
    );
    final altitude =
        widget.altitudeM ??
        IsaAltitude.altitudeMeters(
          pressureHpa: widget.pressureHpa,
          qnhHpa: widget.qnhHpa,
        );
    _altitudeController = TextEditingController(
      text: altitude == null ? '' : altitude.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _qnhController.dispose();
    _altitudeController.dispose();
    super.dispose();
  }

  /// QNH typed → reflect the altitude it yields at the current pressure.
  void _onQnhChanged(String text) {
    _lastEdited = _CalibrationField.qnh;
    final value = double.tryParse(text.trim());
    if (value == null || !IsaAltitude.isPlausibleQnh(value)) return;

    final altitude = IsaAltitude.altitudeMeters(
      pressureHpa: widget.pressureHpa,
      qnhHpa: value,
    );
    if (altitude == null) return;
    setState(() {
      _qnhError = null;
      _altitudeError = null;
      _altitudeController.text = altitude.toStringAsFixed(0);
    });
  }

  /// Altitude typed → reflect the QNH that would make the altimeter read it.
  void _onAltitudeChanged(String text) {
    _lastEdited = _CalibrationField.altitude;
    final value = double.tryParse(text.trim());
    if (value == null || !value.isFinite) return;

    final qnh = IsaAltitude.qnhHpaFor(
      pressureHpa: widget.pressureHpa,
      altitudeMeters: value,
    );
    if (qnh == null || !IsaAltitude.isPlausibleQnh(qnh)) return;
    setState(() {
      _qnhError = null;
      _altitudeError = null;
      _qnhController.text = qnh.toStringAsFixed(2);
    });
  }

  void _save() {
    final l10n = widget.l10n;
    if (_lastEdited == _CalibrationField.qnh) {
      final qnh = double.tryParse(_qnhController.text.trim());
      final altitude = qnh == null || !IsaAltitude.isPlausibleQnh(qnh)
          ? null
          : IsaAltitude.altitudeMeters(
              pressureHpa: widget.pressureHpa,
              qnhHpa: qnh,
            );
      if (qnh == null || altitude == null) {
        setState(() => _qnhError = l10n.altimeterQnhManualInvalid);
        return;
      }
      Navigator.of(
        context,
      ).pop(AltitudeCalibration(qnhHpa: qnh, altitudeM: altitude));
      return;
    }

    final altitude = double.tryParse(_altitudeController.text.trim());
    final qnh = altitude == null || !altitude.isFinite
        ? null
        : IsaAltitude.qnhHpaFor(
            pressureHpa: widget.pressureHpa,
            altitudeMeters: altitude,
          );
    if (altitude == null || qnh == null || !IsaAltitude.isPlausibleQnh(qnh)) {
      setState(() => _altitudeError = l10n.sensorCalibrateInvalid);
      return;
    }
    Navigator.of(
      context,
    ).pop(AltitudeCalibration(qnhHpa: qnh, altitudeM: altitude));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(l10n.sensorCalibrateTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.sensorCalibrateDescription,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey<String>('calibration-qnh-field'),
              controller: _qnhController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.altimeterQnhManualLabel,
                suffixText: 'hPa',
                errorText: _qnhError,
                border: const OutlineInputBorder(),
              ),
              onChanged: _onQnhChanged,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('calibration-altitude-field'),
              controller: _altitudeController,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.sensorCalibrateAltitudeLabel,
                suffixText: 'm',
                errorText: _altitudeError,
                border: const OutlineInputBorder(),
              ),
              onChanged: _onAltitudeChanged,
              onSubmitted: (_) => _save(),
            ),
            if (widget.basis != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.compress,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.basis!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey<String>('calibration-save'),
          onPressed: _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
