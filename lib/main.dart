import 'dart:ui' as ui;
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';

// ─────────────────────────────────────────
//  SOUND SERVICE  (no asset files needed)
// ─────────────────────────────────────────

/// Generates a raw PCM WAV in memory and plays it via audioplayers.
class SoundService {
  static final AudioPlayer _player = AudioPlayer();

  /// Short single beep  → warning at 3 s left
  static Future<void> playWarningBeep() => _playTone(
        frequency: 880,
        durationMs: 180,
        volume: 0.9,
      );

  /// Double beep  → phase end (round over / rest over)
  static Future<void> playPhaseEnd() async {
    await _playTone(frequency: 660, durationMs: 150, volume: 1.0);
    await Future.delayed(const Duration(milliseconds: 120));
    await _playTone(frequency: 880, durationMs: 300, volume: 1.0);
  }

  /// Triple beep  → session complete
  static Future<void> playDone() async {
    for (int i = 0; i < 3; i++) {
      await _playTone(frequency: 1047, durationMs: 200, volume: 1.0);
      await Future.delayed(const Duration(milliseconds: 100));
    }
  }

  static Future<void> _playTone({
    required double frequency,
    required int durationMs,
    required double volume,
  }) async {
    final bytes = _buildWav(frequency: frequency, durationMs: durationMs);
    await _player.setVolume(volume);
    await _player.play(BytesSource(bytes));
  }

  /// Builds a minimal mono 44100 Hz 16-bit PCM WAV in memory.
  static Uint8List _buildWav({
    required double frequency,
    required int durationMs,
    int sampleRate = 44100,
  }) {
    final numSamples = (sampleRate * durationMs / 1000).round();
    final dataSize = numSamples * 2; // 16-bit = 2 bytes per sample

    final buffer = ByteData(44 + dataSize);

    // --- RIFF header ---
    void writeStr(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    buffer.setUint32(4, 36 + dataSize, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little); // chunk size
    buffer.setUint16(20, 1, Endian.little);  // PCM
    buffer.setUint16(22, 1, Endian.little);  // mono
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little); // byte rate
    buffer.setUint16(32, 2, Endian.little);  // block align
    buffer.setUint16(34, 16, Endian.little); // bits per sample
    writeStr(36, 'data');
    buffer.setUint32(40, dataSize, Endian.little);

    // --- PCM samples (sine wave with fade-out) ---
    for (int i = 0; i < numSamples; i++) {
      final t = i / sampleRate;
      final fade = 1.0 - (i / numSamples); // linear fade out
      final sample = (sin(2 * pi * frequency * t) * fade * 32767).round();
      buffer.setInt16(44 + i * 2, sample.clamp(-32768, 32767), Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}
void main() {
  runApp(const BoxingTimerApp());
}

class BoxingTimerApp extends StatelessWidget {
  const BoxingTimerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Boxing Timer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE53935),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF121212),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: Colors.white),
        ),
      ),
      home: const SetupScreen(),
    );
  }
}

// ─────────────────────────────────────────
//  SETUP SCREEN
// ─────────────────────────────────────────
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _rounds = 7;
  int _roundMinutes = 3;
  int _roundSeconds = 0;
  int _restMinutes = 1;
  int _restSeconds = 0;

  void _navigate() {
    final roundDuration = Duration(minutes: _roundMinutes, seconds: _roundSeconds);
    final restDuration = Duration(minutes: _restMinutes, seconds: _restSeconds);

    if (roundDuration.inSeconds == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Round time must be greater than 0')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TrainingScreen(
          rounds: _rounds,
          roundDuration: roundDuration,
          restDuration: restDuration,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Header
              const _BoxingGloveIcon(),
              const SizedBox(height: 12),
              const Text(
                'BOXING TIMER',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFE53935),
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Set up your training session',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[400],
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 40),

              // Rounds
              _SectionCard(
                title: 'NUMBER OF ROUNDS',
                icon: Icons.repeat,
                child: _RoundPicker(
                  value: _rounds,
                  min: 1,
                  max: 20,
                  onChanged: (v) => setState(() => _rounds = v),
                ),
              ),
              const SizedBox(height: 20),

              // Round time
              _SectionCard(
                title: 'ROUND TIME',
                icon: Icons.sports_mma,
                accentColor: const Color(0xFFE53935),
                child: _TimePicker(
                  minutes: _roundMinutes,
                  seconds: _roundSeconds,
                  onMinutesChanged: (v) => setState(() => _roundMinutes = v),
                  onSecondsChanged: (v) => setState(() => _roundSeconds = v),
                  accentColor: const Color(0xFFE53935),
                ),
              ),
              const SizedBox(height: 20),

              // Rest time
              _SectionCard(
                title: 'REST TIME',
                icon: Icons.self_improvement,
                accentColor: const Color(0xFF00ACC1),
                child: _TimePicker(
                  minutes: _restMinutes,
                  seconds: _restSeconds,
                  onMinutesChanged: (v) => setState(() => _restMinutes = v),
                  onSecondsChanged: (v) => setState(() => _restSeconds = v),
                  accentColor: const Color(0xFF00ACC1),
                ),
              ),
              const SizedBox(height: 40),

              // Summary
              _SummaryRow(
                rounds: _rounds,
                roundDuration: Duration(minutes: _roundMinutes, seconds: _roundSeconds),
                restDuration: Duration(minutes: _restMinutes, seconds: _restSeconds),
              ),
              const SizedBox(height: 32),

              // Start Button
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: _navigate,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE53935),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 8,
                    shadowColor: const Color(0xFFE53935).withOpacity(0.5),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.play_arrow_rounded, size: 28),
                      SizedBox(width: 8),
                      Text(
                        'START TRAINING',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
//  TRAINING SCREEN
// ─────────────────────────────────────────
class TrainingScreen extends StatefulWidget {
  final int rounds;
  final Duration roundDuration;
  final Duration restDuration;

  const TrainingScreen({
    super.key,
    required this.rounds,
    required this.roundDuration,
    required this.restDuration,
  });

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

enum Phase { ready, round, rest, done }

class _TrainingScreenState extends State<TrainingScreen>
    with TickerProviderStateMixin {
  late Timer _timer;
  int _currentRound = 1;
  Phase _phase = Phase.ready;
  int _secondsLeft = 3; // 3-second countdown before first round
  bool _running = false;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulseAnimation =
        Tween<double>(begin: 1.0, end: 1.06).animate(_pulseController);
  }

  @override
  void dispose() {
    _timer.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _startTimer() {
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_secondsLeft > 1) {
        setState(() => _secondsLeft--);
        // Warning beeps at 3, 2, 1 seconds left (only during round/rest)
        if (_secondsLeft <= 3 && (_phase == Phase.round || _phase == Phase.rest)) {
          HapticFeedback.mediumImpact();
          SoundService.playWarningBeep();
        }
      } else {
        _advancePhase();
      }
    });
  }

  void _pauseTimer() {
    _timer.cancel();
    setState(() => _running = false);
  }

  void _advancePhase() {
    setState(() {
      switch (_phase) {
        case Phase.ready:
          _phase = Phase.round;
          _secondsLeft = widget.roundDuration.inSeconds;
          SoundService.playPhaseEnd();
          HapticFeedback.heavyImpact();
          break;
        case Phase.round:
          if (_currentRound >= widget.rounds) {
            _phase = Phase.done;
            _timer.cancel();
            _running = false;
            SoundService.playDone();
            HapticFeedback.heavyImpact();
          } else if (widget.restDuration.inSeconds > 0) {
            _phase = Phase.rest;
            _secondsLeft = widget.restDuration.inSeconds;
            SoundService.playPhaseEnd();
            HapticFeedback.heavyImpact();
          } else {
            _currentRound++;
            _phase = Phase.round;
            _secondsLeft = widget.roundDuration.inSeconds;
            SoundService.playPhaseEnd();
            HapticFeedback.heavyImpact();
          }
          break;
        case Phase.rest:
          _currentRound++;
          _phase = Phase.round;
          _secondsLeft = widget.roundDuration.inSeconds;
          SoundService.playPhaseEnd();
          HapticFeedback.heavyImpact();
          break;
        case Phase.done:
          break;
      }
    });
  }

  void _reset() {
    _timer.cancel();
    setState(() {
      _phase = Phase.ready;
      _currentRound = 1;
      _secondsLeft = 3;
      _running = false;
    });
  }

  String get _phaseLabel {
    switch (_phase) {
      case Phase.ready:
        return 'GET READY';
      case Phase.round:
        return 'ROUND $_currentRound';
      case Phase.rest:
        return 'REST';
      case Phase.done:
        return 'DONE!';
    }
  }

  Color get _phaseColor {
    switch (_phase) {
      case Phase.ready:
        return const Color(0xFFFFC107);
      case Phase.round:
        return const Color(0xFFE53935);
      case Phase.rest:
        return const Color(0xFF00ACC1);
      case Phase.done:
        return const Color(0xFF66BB6A);
    }
  }

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  double get _progress {
    if (_phase == Phase.ready) return _secondsLeft / 3;
    if (_phase == Phase.round) {
      return _secondsLeft / widget.roundDuration.inSeconds;
    }
    if (_phase == Phase.rest) {
      return _secondsLeft / widget.restDuration.inSeconds;
    }
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () {
            _timer.cancel();
            Navigator.pop(context);
          },
        ),
        title: Text(
          'TRAINING SESSION',
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 14,
            letterSpacing: 2,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Round progress dots
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: _RoundDots(
                total: widget.rounds,
                current: _currentRound,
                phase: _phase,
              ),
            ),

            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Phase Label
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      _phaseLabel,
                      key: ValueKey(_phaseLabel),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _phaseColor,
                        letterSpacing: 6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Big circular timer
                  ScaleTransition(
                    scale: _running && _phase == Phase.round
                        ? _pulseAnimation
                        : const AlwaysStoppedAnimation(1.0),
                    child: _CircularTimer(
                      progress: _phase == Phase.done ? 1.0 : _progress,
                      color: _phaseColor,
                      child: _phase == Phase.done
                          ? const Icon(Icons.emoji_events,
                              size: 72, color: Color(0xFF66BB6A))
                          : Text(
                              _phase == Phase.ready
                                  ? _secondsLeft.toString()
                                  : _formatTime(_secondsLeft),
                              style: const TextStyle(
                                fontSize: 64,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 48),

                  // Controls
                  if (_phase != Phase.done) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Reset
                        _CircleButton(
                          icon: Icons.refresh_rounded,
                          color: Colors.grey[800]!,
                          onTap: _reset,
                          size: 56,
                        ),
                        const SizedBox(width: 24),
                        // Play/Pause
                        _CircleButton(
                          icon: _running
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: _phaseColor,
                          onTap: _running ? _pauseTimer : _startTimer,
                          size: 80,
                        ),
                        const SizedBox(width: 24),
                        // Skip
                        _CircleButton(
                          icon: Icons.skip_next_rounded,
                          color: Colors.grey[800]!,
                          onTap: () {
                            if (_running) _timer.cancel();
                            _advancePhase();
                            if (_running && _phase != Phase.done) {
                              _startTimer();
                            }
                          },
                          size: 56,
                        ),
                      ],
                    ),
                  ] else ...[
                    Column(
                      children: [
                        const Text(
                          'Great work, Champion! 🥊',
                          style: TextStyle(
                            fontSize: 20,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _reset,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('TRAIN AGAIN'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE53935),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 32, vertical: 14),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Bottom info bar
            if (_phase == Phase.round || _phase == Phase.rest)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _InfoChip(
                      label: 'ROUND',
                      value: '$_currentRound / ${widget.rounds}',
                      color: const Color(0xFFE53935),
                    ),
                    _InfoChip(
                      label: 'NEXT',
                      value: _phase == Phase.round
                          ? (_currentRound < widget.rounds ? 'REST' : 'FINISH')
                          : 'ROUND ${_currentRound + 1}',
                      color: const Color(0xFF00ACC1),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────
//  WIDGETS
// ─────────────────────────────────────────

class _BoxingGloveIcon extends StatelessWidget {
  const _BoxingGloveIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: const Color(0xFFE53935).withOpacity(0.15),
        shape: BoxShape.circle,
      ),
      child: const Center(
        child: Text('🥊', style: TextStyle(fontSize: 36)),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Color accentColor;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.accentColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 18),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _RoundPicker extends StatelessWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _RoundPicker({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _StepButton(
          icon: Icons.remove,
          onTap: value > min ? () => onChanged(value - 1) : null,
        ),
        const SizedBox(width: 24),
        Text(
          '$value',
          style: const TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value == 1 ? 'round' : 'rounds',
          style: TextStyle(color: Colors.grey[500], fontSize: 16),
        ),
        const SizedBox(width: 24),
        _StepButton(
          icon: Icons.add,
          onTap: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

class _TimePicker extends StatelessWidget {
  final int minutes;
  final int seconds;
  final ValueChanged<int> onMinutesChanged;
  final ValueChanged<int> onSecondsChanged;
  final Color accentColor;

  const _TimePicker({
    required this.minutes,
    required this.seconds,
    required this.onMinutesChanged,
    required this.onSecondsChanged,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _TimeUnit(
          label: 'MIN',
          value: minutes,
          max: 59,
          onChanged: onMinutesChanged,
          accentColor: accentColor,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            ':',
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.bold,
              color: accentColor,
            ),
          ),
        ),
        _TimeUnit(
          label: 'SEC',
          value: seconds,
          max: 59,
          onChanged: onSecondsChanged,
          accentColor: accentColor,
        ),
      ],
    );
  }
}

class _TimeUnit extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;
  final Color accentColor;

  const _TimeUnit({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _StepButton(
          icon: Icons.keyboard_arrow_up,
          onTap: value < max ? () => onChanged(value + 1) : null,
          color: accentColor,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            value.toString().padLeft(2, '0'),
            style: const TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
        _StepButton(
          icon: Icons.keyboard_arrow_down,
          onTap: value > 0 ? () => onChanged(value - 1) : null,
          color: accentColor,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: accentColor.withOpacity(0.7),
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;

  const _StepButton({
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: onTap != null
              ? color.withOpacity(0.15)
              : Colors.white.withOpacity(0.04),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: onTap != null ? color : Colors.grey[700],
          size: 22,
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final int rounds;
  final Duration roundDuration;
  final Duration restDuration;

  const _SummaryRow({
    required this.rounds,
    required this.roundDuration,
    required this.restDuration,
  });

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    if (m == 0) return '${s}s';
    if (s == 0) return '${m}m';
    return '${m}m ${s}s';
  }

  int get _totalSeconds =>
      rounds * roundDuration.inSeconds + (rounds - 1) * restDuration.inSeconds;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _SummaryItem(
              label: 'ROUNDS', value: '$rounds', icon: Icons.repeat_rounded),
          _SummaryItem(
              label: 'ROUND', value: _fmt(roundDuration), icon: Icons.timer),
          _SummaryItem(
              label: 'REST',
              value: restDuration.inSeconds == 0 ? 'None' : _fmt(restDuration),
              icon: Icons.self_improvement),
          _SummaryItem(
              label: 'TOTAL',
              value: _fmt(Duration(seconds: _totalSeconds)),
              icon: Icons.av_timer),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _SummaryItem(
      {required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.grey[500], size: 16),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 10,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}

class _CircularTimer extends StatelessWidget {
  final double progress;
  final Color color;
  final Widget child;

  const _CircularTimer({
    required this.progress,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 10,
              backgroundColor: Colors.white.withOpacity(0.08),
              valueColor: AlwaysStoppedAnimation<Color>(color),
              strokeCap: StrokeCap.round,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _RoundDots extends StatelessWidget {
  final int total;
  final int current;
  final Phase phase;

  const _RoundDots(
      {required this.total, required this.current, required this.phase});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(total, (i) {
        final roundNum = i + 1;
        Color color;
        if (phase == Phase.done || roundNum < current) {
          color = const Color(0xFF66BB6A);
        } else if (roundNum == current && phase == Phase.round) {
          color = const Color(0xFFE53935);
        } else if (roundNum == current && phase == Phase.rest) {
          color = const Color(0xFF00ACC1);
        } else {
          color = Colors.white.withOpacity(0.15);
        }
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: total > 10 ? 10 : 14,
          height: total > 10 ? 10 : 14,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final double size;

  const _CircleButton({
    required this.icon,
    required this.color,
    required this.onTap,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 16,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.5),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _InfoChip(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}