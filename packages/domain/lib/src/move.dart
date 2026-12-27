import 'package:meta/meta.dart';

import 'availability.dart';
import 'ids.dart';
import 'localized_text.dart';
import 'pokemon_type.dart';

/// Damage class. Up to Gen 3 it depended on the type, from Gen 4 on the move.
enum DamageClass {
  physical,
  special,
  status;

  static DamageClass parse(String s) => values.firstWhere(
    (c) => c.name == s,
    orElse: () => throw FormatException('Unknown damage class: $s'),
  );
}

@immutable
class Move {
  const Move({required this.id, required this.name, required this.generation});

  final MoveId id;
  final LocalizedText name;

  /// Generation in which the move was introduced.
  final int generation;
}

/// Data of a move in a version group (historical changes applied).
@immutable
class MoveGameProfile {
  const MoveGameProfile({
    required this.availability,
    required this.type,
    required this.damageClass,
    this.power,
    this.accuracy,
    this.pp,
    this.priority = 0,
  });

  final DataAvailability availability;
  final PokemonType type;
  final DamageClass damageClass;

  /// `null` = no fixed power (e.g. status moves or variable power).
  final int? power;

  /// `null` = always hits or no accuracy check.
  final int? accuracy;
  final int? pp;
  final int priority;

  bool sameValuesAs(MoveGameProfile o) =>
      type == o.type &&
      damageClass == o.damageClass &&
      power == o.power &&
      accuracy == o.accuracy &&
      pp == o.pp &&
      priority == o.priority;
}

/// How a move is learned.
enum LearnMethod {
  levelUp('level-up'),
  machine('machine'),
  egg('egg'),
  tutor('tutor'),
  other('other');

  const LearnMethod(this.key);

  final String key;

  static LearnMethod parse(String key) =>
      values.firstWhere((m) => m.key == key, orElse: () => LearnMethod.other);
}

@immutable
class LearnsetEntry {
  const LearnsetEntry({
    required this.move,
    required this.method,
    this.level,
    this.machine,
    this.methodDetail,
  });

  final MoveId move;
  final LearnMethod method;

  /// Level for [LearnMethod.levelUp]; 0 = on evolution/via the reminder.
  final int? level;

  /// Item of the machine (e.g. `tm26`) for [LearnMethod.machine].
  final ItemId? machine;

  /// Source key for [LearnMethod.other] (e.g. `form-change`).
  final String? methodDetail;
}

/// How a move works in the newest games (the source has no history of it).
@immutable
class MoveMechanics {
  const MoveMechanics({this.target, this.flags, this.effect});

  /// Source key, e.g. `all-opponents`.
  final String? target;

  /// Source keys such as `contact` or `sound`; `null` = data gap.
  final List<String>? flags;

  /// `null` = data gap.
  final MoveEffect? effect;
}

/// Numeric effects of a move; chances and shares in percent.
@immutable
class MoveEffect {
  const MoveEffect({
    this.minHits,
    this.maxHits,
    this.minTurns,
    this.maxTurns,
    this.drain = 0,
    this.healing = 0,
    this.critStage = 0,
    this.ailment,
    this.ailmentChance = 0,
    this.flinchChance = 0,
    this.statChance = 0,
    this.statChanges = const [],
  });

  final int? minHits;
  final int? maxHits;
  final int? minTurns;
  final int? maxTurns;

  /// Share of the damage dealt; negative = recoil.
  final int drain;

  /// Share of the user's maximum HP; negative = cost.
  final int healing;
  final int critStage;

  /// Source key, e.g. `paralysis`.
  final String? ailment;

  /// 0 with an [ailment]: it is the move's purpose, not a side effect.
  final int ailmentChance;
  final int flinchChance;
  final int statChance;

  /// Source key of the stat (also `accuracy`, `evasion`) and stages.
  final List<(String, int)> statChanges;

  /// Nothing beyond plain damage.
  bool get isPlain =>
      (maxHits ?? 1) <= 1 &&
      (maxTurns ?? 1) <= 1 &&
      drain == 0 &&
      healing == 0 &&
      critStage == 0 &&
      ailment == null &&
      flinchChance == 0 &&
      statChanges.isEmpty;
}
