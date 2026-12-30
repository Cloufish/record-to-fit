import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Plays [frames] in a loop, there and back, like a short GIF. Holds still
/// while the page is covered or the phone is set to remove animations, and has
/// a button to stop it. A single frame has no button.
class PictureLoop extends StatefulWidget {
  const PictureLoop({super.key, required this.frames, required this.height});

  final List<Widget> frames;
  final double height;

  /// How long the start and the end of the movement stay up.
  static const hold = Duration(milliseconds: 900);

  /// How long a frame in between stays up.
  static const pass = Duration(milliseconds: 350);

  @override
  State<PictureLoop> createState() => _PictureLoopState();
}

class _PictureLoopState extends State<PictureLoop> {
  int _step = 0;

  /// Null until the owner taps the button; then their choice.
  bool? _chosen;
  bool _reduceMotion = false;
  Timer? _timer;

  int get _count => widget.frames.length;
  bool get _playing => _chosen ?? !_reduceMotion;

  /// Steps run 0, 1, 2, 1 and start over.
  int get _frame => _step < _count ? _step : 2 * (_count - 1) - _step;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _schedule();
  }

  @override
  void didUpdateWidget(PictureLoop old) {
    super.didUpdateWidget(old);
    if (old.frames.length != _count) {
      _step = 0;
      _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (_count < 2 || !_playing) return;
    final atAnEnd = _frame == 0 || _frame == _count - 1;
    _timer = Timer(atAnEnd ? PictureLoop.hold : PictureLoop.pass, () {
      // A covered page has its tickers muted: hold the frame there.
      if (TickerMode.valuesOf(context).enabled) {
        setState(() => _step = (_step + 1) % (2 * (_count - 1)));
      }
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    width: double.infinity,
    child: Stack(
      children: [
        // All frames stay loaded, so none flickers when its turn comes.
        Positioned.fill(
          child: IndexedStack(
            index: _frame,
            sizing: StackFit.expand,
            children: widget.frames,
          ),
        ),
        if (_count > 1)
          Positioned(
            right: 0,
            bottom: 0,
            child: IconButton(
              tooltip: _playing ? 'Pause animation' : 'Play animation',
              icon: Icon(_playing ? Icons.pause_circle : Icons.play_circle),
              onPressed: () {
                setState(() => _chosen = !_playing);
                _schedule();
              },
            ),
          ),
      ],
    ),
  );
}
