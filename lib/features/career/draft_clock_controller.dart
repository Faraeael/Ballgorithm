import 'dart:async';

import 'package:flutter/foundation.dart';

enum DraftClockStatus { disabled, running, paused, expired }

/// Immutable token identifying the exact active pick a clock instance belongs to.
@immutable
final class DraftClockPickToken {
  const DraftClockPickToken({
    required this.careerId,
    required this.draftYear,
    required this.overallPick,
    required this.round,
    required this.ownerTeamId,
  });

  final String careerId;
  final int draftYear;
  final int overallPick;
  final int round;
  final String ownerTeamId;

  @override
  bool operator ==(Object other) =>
      other is DraftClockPickToken &&
      other.careerId == careerId &&
      other.draftYear == draftYear &&
      other.overallPick == overallPick &&
      other.round == round &&
      other.ownerTeamId == ownerTeamId;

  @override
  int get hashCode =>
      Object.hash(careerId, draftYear, overallPick, round, ownerTeamId);
}

typedef PeriodicTimerFactory =
    Timer Function(Duration period, void Function(Timer timer) callback);

/// Session-local optional Draft Night countdown controller (UX-06B T04).
///
/// Policy:
/// - Optional; defaults to disabled (`enabled = false`) for existing careers.
/// - Round 1: 120 seconds. Round 2: 60 seconds.
/// - On timeout: automatically pauses in [DraftClockStatus.expired] and prompts
///   the GM; NEVER automatically drafts a player.
/// - Lifecycle-safe: pauses on backgrounding or navigation without silent resume,
///   resets on active-pick or ownership change, guards against stale callbacks,
///   and never feeds wall-clock time into simulation RNG.
class DraftClockController extends ChangeNotifier {
  DraftClockController({
    bool initiallyEnabled = false,
    PeriodicTimerFactory? timerFactory,
  }) : _enabled = initiallyEnabled,
       _timerFactory = timerFactory ?? Timer.periodic;

  static const int round1DurationSeconds = 120;
  static const int round2DurationSeconds = 60;

  static int durationForRound(int round) =>
      round <= 1 ? round1DurationSeconds : round2DurationSeconds;

  final PeriodicTimerFactory _timerFactory;

  bool _enabled;
  bool _disposed = false;
  DraftClockPickToken? _activeToken;
  int _remainingSeconds = round1DurationSeconds;
  DraftClockStatus _status = DraftClockStatus.disabled;
  String? _pauseReason;
  Timer? _timer;
  int _generation = 0;

  bool get enabled => _enabled;
  DraftClockPickToken? get activeToken => _activeToken;
  int get remainingSeconds => _remainingSeconds;
  DraftClockStatus get status => _status;
  String? get pauseReason => _pauseReason;
  bool get isRunning => _status == DraftClockStatus.running;
  bool get isPaused => _status == DraftClockStatus.paused;
  bool get isExpired => _status == DraftClockStatus.expired;

  String get formattedRemaining {
    final minutes = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Synchronizes the clock with the authoritative active draft pick.
  ///
  /// Any change to career, year, pick number, or pick owner cancels the prior
  /// timer and resets remaining time to the round's approved duration.
  void syncActivePick({
    required String careerId,
    required int draftYear,
    required int? overallPick,
    required int? round,
    required String? ownerTeamId,
    required bool draftCompleted,
  }) {
    if (_disposed) return;
    if (draftCompleted ||
        overallPick == null ||
        round == null ||
        ownerTeamId == null) {
      _cancelTimer();
      _activeToken = null;
      _pauseReason = null;
      _status = _enabled ? DraftClockStatus.paused : DraftClockStatus.disabled;
      notifyListeners();
      return;
    }

    final nextToken = DraftClockPickToken(
      careerId: careerId,
      draftYear: draftYear,
      overallPick: overallPick,
      round: round,
      ownerTeamId: ownerTeamId,
    );
    if (_activeToken == nextToken) return;

    _cancelTimer();
    _activeToken = nextToken;
    _remainingSeconds = durationForRound(round);
    _pauseReason = null;
    if (!_enabled) {
      _status = DraftClockStatus.disabled;
    } else {
      _startTimer(nextToken);
    }
    notifyListeners();
  }

  void setEnabled(bool value) {
    if (_disposed || _enabled == value) return;
    _enabled = value;
    _cancelTimer();
    _pauseReason = null;
    if (!_enabled) {
      _status = DraftClockStatus.disabled;
    } else if (_activeToken != null) {
      _remainingSeconds = durationForRound(_activeToken!.round);
      _startTimer(_activeToken!);
    } else {
      _status = DraftClockStatus.paused;
    }
    notifyListeners();
  }

  void pause({String? reason}) {
    if (_disposed || !_enabled) return;
    if (_status == DraftClockStatus.expired) return;
    _cancelTimer();
    _pauseReason = reason;
    _status = DraftClockStatus.paused;
    notifyListeners();
  }

  /// Pauses for lifecycle interruption (backgrounding or route navigation).
  /// Never silently resumes.
  void pauseForInterruption(String reason) {
    if (_disposed || !_enabled || _status != DraftClockStatus.running) return;
    _cancelTimer();
    _pauseReason = reason;
    _status = DraftClockStatus.paused;
    notifyListeners();
  }

  void resume() {
    if (_disposed || !_enabled || _activeToken == null) return;
    if (_status == DraftClockStatus.expired || _remainingSeconds <= 0) return;
    _pauseReason = null;
    _startTimer(_activeToken!);
    notifyListeners();
  }

  /// Explicit GM action after timeout: replenishes round time and resumes.
  void replenishAndResume() {
    if (_disposed || _activeToken == null) return;
    _enabled = true;
    _pauseReason = null;
    _remainingSeconds = durationForRound(_activeToken!.round);
    _startTimer(_activeToken!);
    notifyListeners();
  }

  /// Explicit GM action after timeout: disables clock to continue untimed.
  void continueWithoutClock() {
    if (_disposed) return;
    _enabled = false;
    _pauseReason = null;
    _cancelTimer();
    _status = DraftClockStatus.disabled;
    notifyListeners();
  }

  void _startTimer(DraftClockPickToken token) {
    _cancelTimer();
    final gen = ++_generation;
    _status = DraftClockStatus.running;
    _timer = _timerFactory(const Duration(seconds: 1), (timer) {
      // Stale-callback guard: ignore if disposed, superseded, or pick changed.
      if (_disposed ||
          gen != _generation ||
          !_enabled ||
          _status != DraftClockStatus.running ||
          _activeToken != token) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        _remainingSeconds = 0;
        _cancelTimer();
        _status = DraftClockStatus.expired;
        _pauseReason = 'Time expired — clock paused without auto-drafting.';
        notifyListeners();
        return;
      }
      _remainingSeconds--;
      notifyListeners();
    });
  }

  void _cancelTimer() {
    _generation++;
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelTimer();
    super.dispose();
  }
}
