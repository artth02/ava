import 'package:freezed_annotation/freezed_annotation.dart';

part 'keybind.freezed.dart';
part 'keybind.g.dart';

/// Input device a binding targets. Only [keyboard] is injectable in this build.
enum InputDevice {
  @JsonValue('keyboard')
  keyboard,
  @JsonValue('mouse')
  mouse,
  @JsonValue('gamepad')
  gamepad,
  @JsonValue('joystick')
  joystick,
  @JsonValue('unknown')
  unknown,
}

/// A single resolved control binding for a game action.
///
/// [keyTokens] holds the Star Citizen key notation split into ordered parts,
/// e.g. `lalt+n` -> `['lalt', 'n']`. Modifiers come first, the main key last.
/// [scancodes] is the Set-1 hardware scancode sequence the Execution Engine
/// latches; it is derived from [keyTokens] via `ScancodeMap` and is empty when
/// a token could not be mapped (the binding is then non-injectable).
@freezed
abstract class Keybind with _$Keybind {
  const Keybind._();

  @Assert('action != ""', 'action must not be empty')
  const factory Keybind({
    /// Star Citizen binding string, e.g. `v_toggle_landing_system`.
    required String action,

    /// Owning action map, e.g. `spaceship_movement`. Empty if unknown.
    @Default('') String actionMap,

    @Default(InputDevice.keyboard) InputDevice device,

    /// Raw notation as read from `actionmaps.xml`, e.g. `lalt+n`. Empty means
    /// the action exists in the map but has no bound input.
    @Default('') String rawInput,

    @Default(<String>[]) List<String> keyTokens,

    @Default(<int>[]) List<int> scancodes,

    /// Keydown hold duration in ms for "hold" bindings (self-destruct, scan
    /// ping). Null = use the standard 100ms latch (ADR-05).
    int? holdMs,
  }) = _Keybind;

  factory Keybind.fromJson(Map<String, dynamic> json) => _$KeybindFromJson(json);

  /// True when this binding can be pushed into the OS input stream.
  bool get isInjectable =>
      device == InputDevice.keyboard &&
      keyTokens.isNotEmpty &&
      scancodes.length == keyTokens.length;

  bool get isBound => rawInput.trim().isNotEmpty;
}
