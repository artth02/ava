// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'game_profile.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$GameProfile {

 String get id; String get displayName;/// Process image name used by the FocusGuard before any injection,
/// e.g. `StarCitizen.exe`.
 String get executableName;/// Rigid system prompt that forces JSON-only intent extraction (ADR-02).
 String get llmSystemPrompt;/// Absolute path or bundled-asset key of the binding definition file.
 String get keybindSourcePath;/// Intents below this model confidence are discarded by the Tactical Core.
 double get confidenceThreshold; DiscoveryStatus get discoveryStatus;/// Resolved absolute path to the executable once discovered.
 String? get executablePath;/// Bundled asset key for the game's icon, or null to fall back to
/// [initials] in the sidebar's `GameIcon`.
 String? get iconAssetPath;/// Curated short label shown when [iconAssetPath] is unset (e.g. `'SC'`).
/// Null falls back to a generic first-letters guess from [displayName].
 String? get initials;
/// Create a copy of GameProfile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GameProfileCopyWith<GameProfile> get copyWith => _$GameProfileCopyWithImpl<GameProfile>(this as GameProfile, _$identity);

  /// Serializes this GameProfile to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as GameProfile;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GameProfile&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.executableName, _this.executableName) || other.executableName == _this.executableName)&&(identical(other.llmSystemPrompt, _this.llmSystemPrompt) || other.llmSystemPrompt == _this.llmSystemPrompt)&&(identical(other.keybindSourcePath, _this.keybindSourcePath) || other.keybindSourcePath == _this.keybindSourcePath)&&(identical(other.confidenceThreshold, _this.confidenceThreshold) || other.confidenceThreshold == _this.confidenceThreshold)&&(identical(other.discoveryStatus, _this.discoveryStatus) || other.discoveryStatus == _this.discoveryStatus)&&(identical(other.executablePath, _this.executablePath) || other.executablePath == _this.executablePath)&&(identical(other.iconAssetPath, _this.iconAssetPath) || other.iconAssetPath == _this.iconAssetPath)&&(identical(other.initials, _this.initials) || other.initials == _this.initials));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GameProfile;
  return Object.hash(runtimeType,_this.id,_this.displayName,_this.executableName,_this.llmSystemPrompt,_this.keybindSourcePath,_this.confidenceThreshold,_this.discoveryStatus,_this.executablePath,_this.iconAssetPath,_this.initials);
}

@override
String toString() {
  final _this = this as GameProfile;
  return 'GameProfile(id: ${_this.id}, displayName: ${_this.displayName}, executableName: ${_this.executableName}, llmSystemPrompt: ${_this.llmSystemPrompt}, keybindSourcePath: ${_this.keybindSourcePath}, confidenceThreshold: ${_this.confidenceThreshold}, discoveryStatus: ${_this.discoveryStatus}, executablePath: ${_this.executablePath}, iconAssetPath: ${_this.iconAssetPath}, initials: ${_this.initials})';
}


}

/// @nodoc
abstract mixin class $GameProfileCopyWith<$Res>  {
  factory $GameProfileCopyWith(GameProfile value, $Res Function(GameProfile) _then) = _$GameProfileCopyWithImpl;
@useResult
$Res call({
 String id, String displayName, String executableName, String llmSystemPrompt, String keybindSourcePath, double confidenceThreshold, DiscoveryStatus discoveryStatus, String? executablePath, String? iconAssetPath, String? initials
});




}
/// @nodoc
class _$GameProfileCopyWithImpl<$Res>
    implements $GameProfileCopyWith<$Res> {
  _$GameProfileCopyWithImpl(this._self, this._then);

  final GameProfile _self;
  final $Res Function(GameProfile) _then;

/// Create a copy of GameProfile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = null,Object? executableName = null,Object? llmSystemPrompt = null,Object? keybindSourcePath = null,Object? confidenceThreshold = null,Object? discoveryStatus = null,Object? executablePath = freezed,Object? iconAssetPath = freezed,Object? initials = freezed,}) {
  return _then(GameProfile(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,executableName: null == executableName ? _self.executableName : executableName // ignore: cast_nullable_to_non_nullable
as String,llmSystemPrompt: null == llmSystemPrompt ? _self.llmSystemPrompt : llmSystemPrompt // ignore: cast_nullable_to_non_nullable
as String,keybindSourcePath: null == keybindSourcePath ? _self.keybindSourcePath : keybindSourcePath // ignore: cast_nullable_to_non_nullable
as String,confidenceThreshold: null == confidenceThreshold ? _self.confidenceThreshold : confidenceThreshold // ignore: cast_nullable_to_non_nullable
as double,discoveryStatus: null == discoveryStatus ? _self.discoveryStatus : discoveryStatus // ignore: cast_nullable_to_non_nullable
as DiscoveryStatus,executablePath: freezed == executablePath ? _self.executablePath : executablePath // ignore: cast_nullable_to_non_nullable
as String?,iconAssetPath: freezed == iconAssetPath ? _self.iconAssetPath : iconAssetPath // ignore: cast_nullable_to_non_nullable
as String?,initials: freezed == initials ? _self.initials : initials // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [GameProfile].
extension GameProfilePatterns on GameProfile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GameProfile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GameProfile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GameProfile value)  $default,){
final _that = this;
switch (_that) {
case _GameProfile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GameProfile value)?  $default,){
final _that = this;
switch (_that) {
case _GameProfile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String displayName,  String executableName,  String llmSystemPrompt,  String keybindSourcePath,  double confidenceThreshold,  DiscoveryStatus discoveryStatus,  String? executablePath,  String? iconAssetPath,  String? initials)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GameProfile() when $default != null:
return $default(_that.id,_that.displayName,_that.executableName,_that.llmSystemPrompt,_that.keybindSourcePath,_that.confidenceThreshold,_that.discoveryStatus,_that.executablePath,_that.iconAssetPath,_that.initials);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String displayName,  String executableName,  String llmSystemPrompt,  String keybindSourcePath,  double confidenceThreshold,  DiscoveryStatus discoveryStatus,  String? executablePath,  String? iconAssetPath,  String? initials)  $default,) {final _that = this;
switch (_that) {
case _GameProfile():
return $default(_that.id,_that.displayName,_that.executableName,_that.llmSystemPrompt,_that.keybindSourcePath,_that.confidenceThreshold,_that.discoveryStatus,_that.executablePath,_that.iconAssetPath,_that.initials);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String displayName,  String executableName,  String llmSystemPrompt,  String keybindSourcePath,  double confidenceThreshold,  DiscoveryStatus discoveryStatus,  String? executablePath,  String? iconAssetPath,  String? initials)?  $default,) {final _that = this;
switch (_that) {
case _GameProfile() when $default != null:
return $default(_that.id,_that.displayName,_that.executableName,_that.llmSystemPrompt,_that.keybindSourcePath,_that.confidenceThreshold,_that.discoveryStatus,_that.executablePath,_that.iconAssetPath,_that.initials);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GameProfile extends GameProfile {
  const _GameProfile({required this.id, required this.displayName, required this.executableName, this.llmSystemPrompt = '', this.keybindSourcePath = '', this.confidenceThreshold = 0.55, this.discoveryStatus = DiscoveryStatus.unknown, this.executablePath, this.iconAssetPath, this.initials}): assert(id != "", 'id must not be empty'),assert(executableName != "", 'executableName must not be empty'),assert(confidenceThreshold >= 0 && confidenceThreshold <= 1, 'confidenceThreshold must be 0..1'),super._();
  factory _GameProfile.fromJson(Map<String, dynamic> json) => _$GameProfileFromJson(json);

@override final  String id;
@override final  String displayName;
/// Process image name used by the FocusGuard before any injection,
/// e.g. `StarCitizen.exe`.
@override final  String executableName;
/// Rigid system prompt that forces JSON-only intent extraction (ADR-02).
@override@JsonKey() final  String llmSystemPrompt;
/// Absolute path or bundled-asset key of the binding definition file.
@override@JsonKey() final  String keybindSourcePath;
/// Intents below this model confidence are discarded by the Tactical Core.
@override@JsonKey() final  double confidenceThreshold;
@override@JsonKey() final  DiscoveryStatus discoveryStatus;
/// Resolved absolute path to the executable once discovered.
@override final  String? executablePath;
/// Bundled asset key for the game's icon, or null to fall back to
/// [initials] in the sidebar's `GameIcon`.
@override final  String? iconAssetPath;
/// Curated short label shown when [iconAssetPath] is unset (e.g. `'SC'`).
/// Null falls back to a generic first-letters guess from [displayName].
@override final  String? initials;

/// Create a copy of GameProfile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GameProfileCopyWith<_GameProfile> get copyWith => __$GameProfileCopyWithImpl<_GameProfile>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GameProfileToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GameProfile&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.executableName, executableName) || other.executableName == executableName)&&(identical(other.llmSystemPrompt, llmSystemPrompt) || other.llmSystemPrompt == llmSystemPrompt)&&(identical(other.keybindSourcePath, keybindSourcePath) || other.keybindSourcePath == keybindSourcePath)&&(identical(other.confidenceThreshold, confidenceThreshold) || other.confidenceThreshold == confidenceThreshold)&&(identical(other.discoveryStatus, discoveryStatus) || other.discoveryStatus == discoveryStatus)&&(identical(other.executablePath, executablePath) || other.executablePath == executablePath)&&(identical(other.iconAssetPath, iconAssetPath) || other.iconAssetPath == iconAssetPath)&&(identical(other.initials, initials) || other.initials == initials));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,displayName,executableName,llmSystemPrompt,keybindSourcePath,confidenceThreshold,discoveryStatus,executablePath,iconAssetPath,initials);
}

@override
String toString() {
    return 'GameProfile(id: $id, displayName: $displayName, executableName: $executableName, llmSystemPrompt: $llmSystemPrompt, keybindSourcePath: $keybindSourcePath, confidenceThreshold: $confidenceThreshold, discoveryStatus: $discoveryStatus, executablePath: $executablePath, iconAssetPath: $iconAssetPath, initials: $initials)';
}


}

/// @nodoc
abstract mixin class _$GameProfileCopyWith<$Res> implements $GameProfileCopyWith<$Res> {
  factory _$GameProfileCopyWith(_GameProfile value, $Res Function(_GameProfile) _then) = __$GameProfileCopyWithImpl;
@override @useResult
$Res call({
 String id, String displayName, String executableName, String llmSystemPrompt, String keybindSourcePath, double confidenceThreshold, DiscoveryStatus discoveryStatus, String? executablePath, String? iconAssetPath, String? initials
});




}
/// @nodoc
class __$GameProfileCopyWithImpl<$Res>
    implements _$GameProfileCopyWith<$Res> {
  __$GameProfileCopyWithImpl(this._self, this._then);

  final _GameProfile _self;
  final $Res Function(_GameProfile) _then;

/// Create a copy of GameProfile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = null,Object? executableName = null,Object? llmSystemPrompt = null,Object? keybindSourcePath = null,Object? confidenceThreshold = null,Object? discoveryStatus = null,Object? executablePath = freezed,Object? iconAssetPath = freezed,Object? initials = freezed,}) {
  return _then(_GameProfile(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,executableName: null == executableName ? _self.executableName : executableName // ignore: cast_nullable_to_non_nullable
as String,llmSystemPrompt: null == llmSystemPrompt ? _self.llmSystemPrompt : llmSystemPrompt // ignore: cast_nullable_to_non_nullable
as String,keybindSourcePath: null == keybindSourcePath ? _self.keybindSourcePath : keybindSourcePath // ignore: cast_nullable_to_non_nullable
as String,confidenceThreshold: null == confidenceThreshold ? _self.confidenceThreshold : confidenceThreshold // ignore: cast_nullable_to_non_nullable
as double,discoveryStatus: null == discoveryStatus ? _self.discoveryStatus : discoveryStatus // ignore: cast_nullable_to_non_nullable
as DiscoveryStatus,executablePath: freezed == executablePath ? _self.executablePath : executablePath // ignore: cast_nullable_to_non_nullable
as String?,iconAssetPath: freezed == iconAssetPath ? _self.iconAssetPath : iconAssetPath // ignore: cast_nullable_to_non_nullable
as String?,initials: freezed == initials ? _self.initials : initials // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
