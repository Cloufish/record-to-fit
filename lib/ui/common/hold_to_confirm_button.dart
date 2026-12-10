import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// How long the finger must stay down before [HoldToConfirmButton] fires.
const holdToConfirmDuration = Duration(milliseconds: 800);

/// A text button that fires only after being held for [holdToConfirmDuration].
///
/// While held, a fill sweeps across the button; lifting early rolls it back
/// and calls [onShortTap] (used to explain "hold to …"). A stray tap meant for
/// a nearby button therefore never triggers [onConfirmed].
class HoldToConfirmButton extends StatefulWidget {
  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.onShortTap,
    this.holdDuration = holdToConfirmDuration,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onConfirmed;
  final VoidCallback? onShortTap;
  final Duration holdDuration;

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: widget.holdDuration,
  )..addStatusListener(_onStatus);

  /// The pointer currently holding the button, if any.
  int? _pointer;
  bool _fired = false;

  bool get _enabled => widget.onConfirmed != null;

  @override
  void didUpdateWidget(HoldToConfirmButton old) {
    super.didUpdateWidget(old);
    _progress.duration = widget.holdDuration;
    if (!_enabled) _reset();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _pointer == null || _fired) {
      return;
    }
    _fired = true;
    HapticFeedback.heavyImpact();
    widget.onConfirmed?.call();
  }

  void _down(PointerDownEvent e) {
    if (!_enabled || _pointer != null) return;
    _pointer = e.pointer;
    _fired = false;
    HapticFeedback.selectionClick();
    _progress.forward(from: 0);
  }

  void _up(PointerUpEvent e) {
    // A confirmed hold can close the screen before the finger lifts.
    if (!mounted || e.pointer != _pointer) return;
    final early = !_fired;
    _reset();
    if (early) widget.onShortTap?.call();
  }

  void _cancel(PointerCancelEvent e) {
    if (mounted && e.pointer == _pointer) _reset();
  }

  void _reset() {
    _pointer = null;
    if (_progress.value > 0) _progress.animateBack(0, duration: _rollBack);
  }

  static const _rollBack = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = _enabled ? scheme.primary : scheme.onSurface.withAlpha(97);
    return Semantics(
      button: true,
      enabled: _enabled,
      label: '${widget.label}, press and hold',
      excludeSemantics: true,
      // Screen readers cannot hold; their long-press action confirms.
      onLongPress: widget.onConfirmed,
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _cancel,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AnimatedBuilder(
              animation: _progress,
              builder: (context, child) => CustomPaint(
                painter: _FillPainter(
                  progress: _progress.value,
                  color: scheme.primary.withAlpha(64),
                ),
                child: child,
              ),
              child: Container(
                constraints: const BoxConstraints(minWidth: 64),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: color.withAlpha(128)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  widget.label,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: color),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FillPainter extends CustomPainter {
  _FillPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * progress, size.height),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.progress != progress || old.color != color;
}
