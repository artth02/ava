import 'package:freezed_annotation/freezed_annotation.dart';

part 'game_profile.freezed.dart';
part 'game_profile.g.dart';

/// Auto-discovery state of a profile's game installation.
enum DiscoveryStatus {
  /// Executable located on disk.
  discovered,

  /// Profile known but executable not found.
  missing,

  /// Not yet scanned.
  unknown,
}

/// A target game A.V.A can drive (spec §4).
///
/// Houses the focus-check executable name, the LLM behaviour prompt, and the
/// path to the game's binding definitions. The structural mapping array from
/// the spec is represented here by [keybindSourcePath] (parsed lazily by the
/// data layer) rather than an inline list.
@freezed
abstract class GameProfile with _$GameProfile {
  const GameProfile._();

  @Assert('id != ""', 'id must not be empty')
  @Assert('executableName != ""', 'executableName must not be empty')
  @Assert(
    'confidenceThreshold >= 0 && confidenceThreshold <= 1',
    'confidenceThreshold must be 0..1',
  )
  const factory GameProfile({
    required String id,
    required String displayName,

    /// Process image name used by the FocusGuard before any injection,
    /// e.g. `StarCitizen.exe`.
    required String executableName,

    /// Rigid system prompt that forces JSON-only intent extraction (ADR-02).
    @Default('') String llmSystemPrompt,

    /// Absolute path or bundled-asset key of the binding definition file.
    @Default('') String keybindSourcePath,

    /// Intents below this model confidence are discarded by the Tactical Core.
    @Default(0.55) double confidenceThreshold,

    @Default(DiscoveryStatus.unknown) DiscoveryStatus discoveryStatus,

    /// Resolved absolute path to the executable once discovered.
    String? executablePath,

    /// Bundled asset key for the game's icon, or null to fall back to
    /// [initials] in the sidebar's `GameIcon`.
    String? iconAssetPath,

    /// Curated short label shown when [iconAssetPath] is unset (e.g. `'SC'`).
    /// Null falls back to a generic first-letters guess from [displayName].
    String? initials,
  }) = _GameProfile;

  factory GameProfile.fromJson(Map<String, dynamic> json) =>
      _$GameProfileFromJson(json);

  bool get isReady => discoveryStatus == DiscoveryStatus.discovered;
}
