import 'package:meta/meta.dart';

import 'ids.dart';
import 'localized_text.dart';

/// Pokédex entry of a species in one game version.
@immutable
class DexEntry {
  const DexEntry(this.version, this.text);

  final GameVersionId version;
  final LocalizedText text;
}

/// In-game description of a move or an ability in a version group.
@immutable
class GameDescription {
  const GameDescription(this.versionGroup, this.text);

  final VersionGroupId versionGroup;
  final LocalizedText text;
}
