import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/theme/tokens.dart';
import '../../../experiments/catalog.dart';
import '../../../models/experiment_mode.dart';
import 'investigation_symbol.dart';

/// The experiment picker: every experiment orbits a central mass on a
/// tilted ring. Nodes at the front of the ring are larger and brighter,
/// nodes at the back smaller and dimmer, so the ring reads as 3D.
///
/// The ring turns slowly until [paused], and holds still when the system
/// asks for reduced motion.
class ExperimentOrbit extends StatefulWidget {
  const ExperimentOrbit({
    super.key,
    required this.selected,
    required this.paused,
    required this.onOpen,
  });

  final ExperimentMode selected;
  final bool paused;
  final ValueChanged<ExperimentMode> onOpen;

  /// Seconds for one full turn of the ring.
  static const double period = 80;

  @override
  State<ExperimentOrbit> createState() => _ExperimentOrbitState();
}

class _ExperimentOrbitState extends State<ExperimentOrbit>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  /// Ring rotation in radians. Starts with the first experiment at the
  /// front, bottom centre.
  double _turn = 0;

  bool get _still => widget.paused || MediaQuery.disableAnimationsOf(context);

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    setState(() => _turn += dt * 2 * math.pi / ExperimentOrbit.period);
  }

  void _sync() {
    if (!_still && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (_still && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ExperimentOrbit old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final narrow = size.width < 600;
      final labelWidth = narrow ? 92.0 : 128.0;
      final center = Offset(size.width / 2, size.height / 2);
      final rx = math.max(
        80.0,
        math.min(size.width / 2 - labelWidth / 2, 380.0),
      );
      final ry = math.max(
        80.0,
        math.min(size.height / 2 - 64, narrow ? rx * 1.3 : rx * .72),
      );

      final nodes = <({int index, Offset at, double depth})>[];
      for (var i = 0; i < experiments.length; i++) {
        // Angle pi/2 is the bottom of the ring, nearest the viewer.
        final angle =
            math.pi / 2 + _turn + i * 2 * math.pi / experiments.length;
        nodes.add((
          index: i,
          at: center + Offset(rx * math.cos(angle), ry * math.sin(angle)),
          depth: (math.sin(angle) + 1) / 2,
        ));
      }
      // Paint back to front so nearer nodes overlap farther ones.
      nodes.sort((a, b) => a.depth.compareTo(b.depth));

      return FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _OrbitPainter(center, rx, ry)),
            ),
            for (final node in nodes)
              Positioned(
                left: node.at.dx - labelWidth / 2,
                top: node.at.dy - _OrbitNode.disc / 2,
                width: labelWidth,
                child: FocusTraversalOrder(
                  order: NumericFocusOrder(node.index.toDouble()),
                  child: Semantics(
                    sortKey: OrdinalSortKey(node.index.toDouble()),
                    child: _OrbitNode(
                      item: experiments[node.index],
                      depth: node.depth,
                      selected: experiments[node.index].mode == widget.selected,
                      onTap: () => widget.onOpen(experiments[node.index].mode),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _OrbitNode extends StatefulWidget {
  const _OrbitNode({
    required this.item,
    required this.depth,
    required this.selected,
    required this.onTap,
  });

  static const double disc = 56;

  final Experiment item;
  final double depth;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_OrbitNode> createState() => _OrbitNodeState();
}

class _OrbitNodeState extends State<_OrbitNode> {
  bool _hovered = false, _focused = false;

  @override
  Widget build(BuildContext context) {
    final lit = _hovered || _focused;
    final scale = .74 + .26 * widget.depth;
    final opacity = lit ? 1.0 : .38 + .62 * widget.depth;
    final ink = widget.selected
        ? AppColors.instrumentAccentDark
        : AppColors.vellum;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: '${widget.item.label}. ${widget.item.description}',
      excludeSemantics: true,
      child: Opacity(
        opacity: opacity,
        child: Transform.scale(
          scale: lit ? scale * 1.08 : scale,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: ValueKey('select-${widget.item.mode.name}'),
                  customBorder: const CircleBorder(),
                  onTap: widget.onTap,
                  onHover: (value) => setState(() => _hovered = value),
                  onFocusChange: (value) => setState(() => _focused = value),
                  child: Container(
                    width: _OrbitNode.disc,
                    height: _OrbitNode.disc,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.graphiteRaised,
                      border: Border.all(
                        color: _focused
                            ? AppColors.vellum
                            : widget.selected
                            ? ink
                            : AppColors.vellum.withValues(alpha: .4),
                        width: _focused ? 2.5 : 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (widget.selected ? ink : AppColors.vellum)
                              .withValues(alpha: lit ? .35 : .16),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: CustomPaint(
                      size: const Size(32, 32),
                      painter: InvestigationSymbol(widget.item.mode, ink),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                widget.item.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: AppType.label.copyWith(color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The ring and the central mass the experiments orbit.
class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.center, this.rx, this.ry);
  final Offset center;
  final double rx, ry;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawOval(
      Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.vellum.withValues(alpha: .12),
    );
    final glow = Rect.fromCircle(center: center, radius: 88);
    canvas.drawCircle(
      center,
      88,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.instrumentAccentDark.withValues(alpha: .22),
            AppColors.instrumentAccentDark.withValues(alpha: 0),
          ],
        ).createShader(glow),
    );
    canvas.drawCircle(
      center,
      52,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = AppColors.vellum.withValues(alpha: .08),
    );
    final body = Rect.fromCircle(center: center, radius: 30);
    canvas.drawCircle(
      center,
      30,
      Paint()
        ..shader = const RadialGradient(
          colors: [AppColors.instrumentAccentDark, AppColors.instrumentAccent],
          stops: [.35, 1],
        ).createShader(body),
    );
    canvas.drawCircle(
      center,
      14,
      Paint()..color = AppColors.vellum.withValues(alpha: .75),
    );
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.center != center || old.rx != rx || old.ry != ry;
}
