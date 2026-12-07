import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../experiments/waves.dart';
import '../../state/lab_math.dart';
import '../../state/tap_tempo.dart';
import '../../state/theory_check.dart';
import '../experiment/widgets/telemetry_panel.dart';
import 'lab_widgets.dart';
import 'photo_measure.dart';

/// Standing waves: nodes marked on a photo give the wavelength, the
/// student gives the frequency, and the string's tension and mass per metre
/// predict the speed.
class WavesLab extends StatefulWidget {
  const WavesLab({super.key});

  @override
  State<WavesLab> createState() => _WavesLabState();
}

class _WavesLabState extends State<WavesLab> {
  static const _nodes = MarkRole('node', 'Nodes', many: true, short: 'Node');

  PhotoMarks _marks = const PhotoMarks();
  double? _typedWavelengthCm;
  bool _typed = false;
  double? _frequency;
  double? _hangingG;
  double? _muGPerM;
  final _tempo = TapTempo();
  final _clock = Stopwatch()..start();
  int _frequencyField = 0;

  double? get _photoWavelength =>
      wavelengthFromNodes(_marks.of(_nodes.id), _marks.pxPerM);

  double? get _wavelength => _typed
      ? (_typedWavelengthCm == null ? null : _typedWavelengthCm! / 100)
      : _photoWavelength;

  @override
  Widget build(BuildContext context) {
    final nodes = _marks.of(_nodes.id).length;
    final wavelength = _wavelength;
    final check = wavesCheck(
      frequencyHz: _frequency,
      wavelengthM: wavelength,
      tensionN: _hangingG == null ? null : _hangingG! / 1000 * standardGravity,
      muKgPerM: _muGPerM == null ? null : _muGPerM! / 1000,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabSection(
          title: 'Photo of the loops',
          hint:
              'Get steady loops, then photograph the string with a ruler '
              'beside it. Mark the ruler, then every node, ends included.',
          child: PhotoMeasure(
            roles: const [_nodes],
            marks: _marks,
            onChanged: (m) => setState(() {
              _marks = m;
              _typed = false;
            }),
          ),
        ),
        LabSection(
          title: 'Wavelength',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ReadoutRow([
                LabReadout(
                  label: 'Loops',
                  value: nodes < 2 ? null : (nodes - 1).toDouble(),
                  unit: '',
                  decimals: 0,
                ),
                LabReadout(
                  label: 'Wavelength from the photo',
                  value: _photoWavelength == null
                      ? null
                      : _photoWavelength! * 100,
                  unit: 'cm',
                  decimals: 1,
                ),
              ]),
              const SizedBox(height: AppSpace.md),
              SizedBox(
                width: 280,
                child: SyncedNumberField(
                  label: 'Wavelength used',
                  unit: 'cm',
                  value: wavelength == null ? null : wavelength * 100,
                  helper:
                      'From the photo, or type one measured with a '
                      'ruler: twice the gap between nodes.',
                  onChanged: (cm) => setState(() {
                    _typed = true;
                    _typedWavelengthCm = cm;
                  }),
                ),
              ),
            ],
          ),
        ),
        LabSection(
          title: 'Frequency',
          hint:
              'Read it off the wave driver, or tap the button once for every '
              'shake of your hand.',
          child: FieldRow([
            SyncedNumberField(
              key: ValueKey(_frequencyField),
              label: 'Frequency',
              unit: 'Hz',
              decimals: 2,
              value: _frequency,
              onChanged: (f) => setState(() => _frequency = f),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => setState(() {
                  final f = _tempo.tap(_clock.elapsedMicroseconds / 1e6);
                  if (f != null) {
                    _frequency = f;
                    _frequencyField++;
                  }
                }),
                child: Text(
                  _tempo.taps < 3
                      ? 'Tap once per shake'
                      : 'Tap once per shake (${_tempo.taps})',
                ),
              ),
            ),
          ]),
        ),
        LabSection(
          title: 'The string',
          hint:
              'The hanging mass sets the tension. Find the mass per metre '
              'by weighing a measured length of the same string.',
          child: FieldRow([
            NumberField(
              label: 'Hanging mass',
              unit: 'g',
              onChanged: (g) => setState(() => _hangingG = g),
            ),
            NumberField(
              label: 'Mass per metre of string',
              unit: 'g/m',
              onChanged: (mu) => setState(() => _muGPerM = mu),
            ),
          ]),
        ),
        LabSection(
          title: 'Result',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReadoutRow([
                LabReadout(
                  label: 'Wave speed, v = fλ',
                  value: check.measured,
                  unit: 'm/s',
                  large: true,
                ),
              ]),
              const SizedBox(height: AppSpace.md),
              TheoryCard(check: check),
            ],
          ),
        ),
      ],
    );
  }
}
