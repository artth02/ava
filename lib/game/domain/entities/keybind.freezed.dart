// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'keybind.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Keybind {

/// Star Citizen binding string, e.g. `v_toggle_landing_system`.
 String get action;/// Owning action map, e.g. `spaceship_movement`. Empty if unknown.
 String get actionMap; InputDevice get device;/// Raw notation as read from `actionmaps.xml`, e.g. `lalt+n`. Empty means
/// the action exists in the map but has no bound input.
 String get rawInput; List<String> get keyTokens; List<int> get scancodes;/// Keydown hold duration in ms for "hold" bindings (self-destruct, scan
/// ping). Null = use the standard 100ms latch (ADR-05).
 int? get holdMs;
/// Create a copy of Keybind
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$KeybindCopyWith<Keybind> get copyWith => _$KeybindCopyWithImpl<Keybind>(this as Keybind, _$identity);

  /// Serializes this Keybind to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Keybind;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Keybind&&(identical(other.action, _this.action) || other.action == _this.action)&&(identical(other.actionMap, _this.actionMap) || other.actionMap == _this.actionMap)&&(identical(other.device, _this.device) || other.device == _this.device)&&(identical(other.rawInput, _this.rawInput) || other.rawInput == _this.rawInput)&&const DeepCollectionEquality().equals(other.keyTokens, _this.keyTokens)&&const DeepCollectionEquality().equals(other.scancodes, _this.scancodes)&&(identical(other.holdMs, _this.holdMs) || other.holdMs == _this.holdMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Keybind;
  return Object.hash(runtimeType,_this.action,_this.actionMap,_this.device,_this.rawInput,const DeepCollectionEquality().hash(_this.keyTokens),const DeepCollectionEquality().hash(_this.scancodes),_this.holdMs);
}

@override
String toString() {
  final _this = this as Keybind;
  return 'Keybind(action: ${_this.action}, actionMap: ${_this.actionMap}, device: ${_this.device}, rawInput: ${_this.rawInput}, keyTokens: ${_this.keyTokens}, scancodes: ${_this.scancodes}, holdMs: ${_this.holdMs})';
}


}

/// @nodoc
abstract mixin class $KeybindCopyWith<$Res>  {
  factory $KeybindCopyWith(Keybind value, $Res Function(Keybind) _then) = _$KeybindCopyWithImpl;
@useResult
$Res call({
 String action, String actionMap, InputDevice device, String rawInput, List<String> keyTokens, List<int> scancodes, int? holdMs
});




}
/// @nodoc
class _$KeybindCopyWithImpl<$Res>
    implements $KeybindCopyWith<$Res> {
  _$KeybindCopyWithImpl(this._self, this._then);

  final Keybind _self;
  final $Res Function(Keybind) _then;

/// Create a copy of Keybind
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? action = null,Object? actionMap = null,Object? device = null,Object? rawInput = null,Object? keyTokens = null,Object? scancodes = null,Object? holdMs = freezed,}) {
  return _then(Keybind(
action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,actionMap: null == actionMap ? _self.actionMap : actionMap // ignore: cast_nullable_to_non_nullable
as String,device: null == device ? _self.device : device // ignore: cast_nullable_to_non_nullable
as InputDevice,rawInput: null == rawInput ? _self.rawInput : rawInput // ignore: cast_nullable_to_non_nullable
as String,keyTokens: null == keyTokens ? _self.keyTokens : keyTokens // ignore: cast_nullable_to_non_nullable
as List<String>,scancodes: null == scancodes ? _self.scancodes : scancodes // ignore: cast_nullable_to_non_nullable
as List<int>,holdMs: freezed == holdMs ? _self.holdMs : holdMs // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [Keybind].
extension KeybindPatterns on Keybind {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Keybind value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Keybind() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Keybind value)  $default,){
final _that = this;
switch (_that) {
case _Keybind():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Keybind value)?  $default,){
final _that = this;
switch (_that) {
case _Keybind() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String action,  String actionMap,  InputDevice device,  String rawInput,  List<String> keyTokens,  List<int> scancodes,  int? holdMs)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Keybind() when $default != null:
return $default(_that.action,_that.actionMap,_that.device,_that.rawInput,_that.keyTokens,_that.scancodes,_that.holdMs);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String action,  String actionMap,  InputDevice device,  String rawInput,  List<String> keyTokens,  List<int> scancodes,  int? holdMs)  $default,) {final _that = this;
switch (_that) {
case _Keybind():
return $default(_that.action,_that.actionMap,_that.device,_that.rawInput,_that.keyTokens,_that.scancodes,_that.holdMs);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String action,  String actionMap,  InputDevice device,  String rawInput,  List<String> keyTokens,  List<int> scancodes,  int? holdMs)?  $default,) {final _that = this;
switch (_that) {
case _Keybind() when $default != null:
return $default(_that.action,_that.actionMap,_that.device,_that.rawInput,_that.keyTokens,_that.scancodes,_that.holdMs);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Keybind extends Keybind {
  const _Keybind({required this.action, this.actionMap = '', this.device = InputDevice.keyboard, this.rawInput = '',  List<String> keyTokens = const <String>[],  List<int> scancodes = const <int>[], this.holdMs}): assert(action != "", 'action must not be empty'),_keyTokens = keyTokens,_scancodes = scancodes,super._();
  factory _Keybind.fromJson(Map<String, dynamic> json) => _$KeybindFromJson(json);

/// Star Citizen binding string, e.g. `v_toggle_landing_system`.
@override final  String action;
/// Owning action map, e.g. `spaceship_movement`. Empty if unknown.
@override@JsonKey() final  String actionMap;
@override@JsonKey() final  InputDevice device;
/// Raw notation as read from `actionmaps.xml`, e.g. `lalt+n`. Empty means
/// the action exists in the map but has no bound input.
@override@JsonKey() final  String rawInput;
 final  List<String> _keyTokens;
@override@JsonKey() List<String> get keyTokens {
  if (_keyTokens is EqualUnmodifiableListView) return _keyTokens;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_keyTokens);
}

 final  List<int> _scancodes;
@override@JsonKey() List<int> get scancodes {
  if (_scancodes is EqualUnmodifiableListView) return _scancodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_scancodes);
}

/// Keydown hold duration in ms for "hold" bindings (self-destruct, scan
/// ping). Null = use the standard 100ms latch (ADR-05).
@override final  int? holdMs;

/// Create a copy of Keybind
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$KeybindCopyWith<_Keybind> get copyWith => __$KeybindCopyWithImpl<_Keybind>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$KeybindToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Keybind&&(identical(other.action, action) || other.action == action)&&(identical(other.actionMap, actionMap) || other.actionMap == actionMap)&&(identical(other.device, device) || other.device == device)&&(identical(other.rawInput, rawInput) || other.rawInput == rawInput)&&const DeepCollectionEquality().equals(other.keyTokens, _keyTokens)&&const DeepCollectionEquality().equals(other.scancodes, _scancodes)&&(identical(other.holdMs, holdMs) || other.holdMs == holdMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,action,actionMap,device,rawInput,const DeepCollectionEquality().hash(_keyTokens),const DeepCollectionEquality().hash(_scancodes),holdMs);
}

@override
String toString() {
    return 'Keybind(action: $action, actionMap: $actionMap, device: $device, rawInput: $rawInput, keyTokens: $keyTokens, scancodes: $scancodes, holdMs: $holdMs)';
}


}

/// @nodoc
abstract mixin class _$KeybindCopyWith<$Res> implements $KeybindCopyWith<$Res> {
  factory _$KeybindCopyWith(_Keybind value, $Res Function(_Keybind) _then) = __$KeybindCopyWithImpl;
@override @useResult
$Res call({
 String action, String actionMap, InputDevice device, String rawInput, List<String> keyTokens, List<int> scancodes, int? holdMs
});




}
/// @nodoc
class __$KeybindCopyWithImpl<$Res>
    implements _$KeybindCopyWith<$Res> {
  __$KeybindCopyWithImpl(this._self, this._then);

  final _Keybind _self;
  final $Res Function(_Keybind) _then;

/// Create a copy of Keybind
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? action = null,Object? actionMap = null,Object? device = null,Object? rawInput = null,Object? keyTokens = null,Object? scancodes = null,Object? holdMs = freezed,}) {
  return _then(_Keybind(
action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,actionMap: null == actionMap ? _self.actionMap : actionMap // ignore: cast_nullable_to_non_nullable
as String,device: null == device ? _self.device : device // ignore: cast_nullable_to_non_nullable
as InputDevice,rawInput: null == rawInput ? _self.rawInput : rawInput // ignore: cast_nullable_to_non_nullable
as String,keyTokens: null == keyTokens ? _self._keyTokens : keyTokens // ignore: cast_nullable_to_non_nullable
as List<String>,scancodes: null == scancodes ? _self._scancodes : scancodes // ignore: cast_nullable_to_non_nullable
as List<int>,holdMs: freezed == holdMs ? _self.holdMs : holdMs // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

// dart format on
