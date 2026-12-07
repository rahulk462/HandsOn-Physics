import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../experiments/optics.dart';
import '../../state/lab_math.dart';
import '../experiment/widgets/telemetry_panel.dart';
import 'lab_widgets.dart';
import 'photo_measure.dart';

/// A converging lens or concave mirror: object and image distances from a
/// photo of the bench (or a ruler), checked against the thin lens
/// equation.
class OpticsLab extends StatefulWidget {
  const OpticsLab({super.key});

  @override
  State<OpticsLab> createState() => _OpticsLabState();
}

class _OpticsLabState extends State<OpticsLab> {
  static const _object = MarkRole('object', 'Object');
  static const _image = MarkRole('image', 'Image');

  bool _mirror = false;
  PhotoMarks _marks = const PhotoMarks();
  double? _typedObjectCm, _typedImageCm;
  bool _typedObject = false, _typedImage = false;
  double? _focalCm;

  MarkRole get _optic => MarkRole('optic', _mirror ? 'Mirror' : 'Lens');

  double? _photoCm(MarkRole role) {
    final m = _marks.metres(_marks.one(role.id), _marks.one(_optic.id));
    return m == null ? null : m * 100;
  }

  @override
  Widget build(BuildContext context) {
    final objectCm = _typedObject ? _typedObjectCm : _photoCm(_object);
    final imageCm = _typedImage ? _typedImageCm : _photoCm(_image);
    final focal = focalLength(objectCm, imageCm);
    final check = opticsCheck(
      objectCm: objectCm,
      imageCm: imageCm,
      focalCm: _focalCm,
    );
    final opticName = _mirror ? 'mirror' : 'lens';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabSection(
          title: 'What focuses the light',
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Converging lens')),
              ButtonSegment(value: true, label: Text('Concave mirror')),
            ],
            selected: {_mirror},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _mirror = s.first),
          ),
        ),
        LabSection(
          title: 'Photo of the bench',
          hint:
              'Focus a sharp image on the card, then photograph the bench '
              'from the side with the metre stick in view. Mark the ruler, '
              'then the object, the $opticName and the image.',
          child: PhotoMeasure(
            roles: [_object, _optic, _image],
            marks: _marks,
            onChanged: (m) => setState(() {
              _marks = m;
              _typedObject = false;
              _typedImage = false;
            }),
          ),
        ),
        LabSection(
          title: 'Distances',
          hint: 'From the photo, or type what the metre stick says.',
          child: FieldRow([
            SyncedNumberField(
              label: 'Object to $opticName, d_o',
              unit: 'cm',
              value: objectCm,
              onChanged: (v) => setState(() {
                _typedObject = true;
                _typedObjectCm = v;
              }),
            ),
            SyncedNumberField(
              label: '${_mirror ? 'Mirror' : 'Lens'} to image, d_i',
              unit: 'cm',
              value: imageCm,
              onChanged: (v) => setState(() {
                _typedImage = true;
                _typedImageCm = v;
              }),
            ),
          ]),
        ),
        LabSection(
          title: 'Focal length',
          hint: _mirror
              ? 'Focus the Sun or a faraway window with the mirror. The gap '
                    'to the sharp image is f. Or use half the radius of the '
                    'curve.'
              : 'Printed on many lenses. Or focus a faraway window onto the '
                    'card: the gap from lens to card is f.',
          child: SizedBox(
            width: 280,
            child: NumberField(
              label: 'Known focal length, f',
              unit: 'cm',
              onChanged: (f) => setState(() => _focalCm = f),
            ),
          ),
        ),
        LabSection(
          title: 'Result',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReadoutRow([
                LabReadout(
                  label: 'Focal length from your distances',
                  value: focal,
                  unit: 'cm',
                  decimals: 1,
                  large: true,
                ),
                LabReadout(
                  label: 'Magnification, −d_i / d_o',
                  value: objectCm == null || imageCm == null || objectCm == 0
                      ? null
                      : -imageCm / objectCm,
                  unit: '×',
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
