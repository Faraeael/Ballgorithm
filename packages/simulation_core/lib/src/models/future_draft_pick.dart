import 'ids.dart';

/// An immutable, unmaterialized future draft pick entitlement.
///
/// Unlike [DraftPick], a future pick does not carry an `overallPick` or
/// `pickInRound` before the draft order is determined at season rollover.
final class FutureDraftPick {
  FutureDraftPick({
    required this.draftYear,
    required this.round,
    required this.originalOwnerTeamId,
    required this.currentOwnerTeamId,
  }) {
    validate();
  }

  factory FutureDraftPick.fromJson(Map<String, dynamic> json) {
    if (json.containsKey('overallPick') || json.containsKey('pickInRound')) {
      throw const FormatException(
        'FutureDraftPick cannot contain speculative overallPick or pickInRound',
      );
    }
    final draftYear = json['draftYear'];
    final round = json['round'];
    final originalOwner = json['originalOwnerTeamId'];
    final currentOwner = json['currentOwnerTeamId'];
    if (draftYear is! int ||
        round is! int ||
        originalOwner is! String ||
        currentOwner is! String) {
      throw const FormatException('Malformed FutureDraftPick JSON');
    }
    return FutureDraftPick(
      draftYear: draftYear,
      round: round,
      originalOwnerTeamId: TeamId(originalOwner),
      currentOwnerTeamId: TeamId(currentOwner),
    );
  }

  final int draftYear;
  final int round;
  final TeamId originalOwnerTeamId;
  final TeamId currentOwnerTeamId;

  /// Stable deterministic logical identity independent of current owner.
  String get logicalId =>
      'logicalPick:$draftYear:r$round:${originalOwnerTeamId.value}';

  /// Returns an updated pick transferred to [newOwnerTeamId], keeping origin immutable.
  FutureDraftPick transferTo(TeamId newOwnerTeamId) => FutureDraftPick(
    draftYear: draftYear,
    round: round,
    originalOwnerTeamId: originalOwnerTeamId,
    currentOwnerTeamId: newOwnerTeamId,
  );

  void validate({int? currentYear, Set<String>? validTeamIds}) {
    if (draftYear < 1) {
      throw FormatException('Invalid future draft year: $draftYear');
    }
    if (currentYear != null && draftYear <= currentYear) {
      throw FormatException(
        'FutureDraftPick draftYear $draftYear must exceed currentYear $currentYear',
      );
    }
    if (round != 1 && round != 2) {
      throw FormatException('Invalid future draft round: $round');
    }
    if (originalOwnerTeamId.value.trim().isEmpty ||
        currentOwnerTeamId.value.trim().isEmpty) {
      throw const FormatException(
        'FutureDraftPick requires non-empty original and current team IDs',
      );
    }
    if (validTeamIds != null &&
        (!validTeamIds.contains(originalOwnerTeamId.value) ||
            !validTeamIds.contains(currentOwnerTeamId.value))) {
      throw const FormatException(
        'FutureDraftPick references unknown franchise',
      );
    }
  }

  static int compareCanonical(FutureDraftPick a, FutureDraftPick b) {
    final byYear = a.draftYear.compareTo(b.draftYear);
    if (byYear != 0) return byYear;
    final byRound = a.round.compareTo(b.round);
    if (byRound != 0) return byRound;
    return a.originalOwnerTeamId.value.compareTo(b.originalOwnerTeamId.value);
  }

  Map<String, dynamic> toJson() => {
    'draftYear': draftYear,
    'round': round,
    'originalOwnerTeamId': originalOwnerTeamId.value,
    'currentOwnerTeamId': currentOwnerTeamId.value,
  };

  @override
  bool operator ==(Object other) =>
      other is FutureDraftPick &&
      other.draftYear == draftYear &&
      other.round == round &&
      other.originalOwnerTeamId == originalOwnerTeamId &&
      other.currentOwnerTeamId == currentOwnerTeamId;

  @override
  int get hashCode =>
      Object.hash(draftYear, round, originalOwnerTeamId, currentOwnerTeamId);
}
