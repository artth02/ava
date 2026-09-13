// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'voice_intent.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$VoiceIntent {

/// Semantic action id, e.g. `toggle_landing_gear`. See [IntentCatalog].
 String get action;/// Optional sub-target, e.g. `shields`, `engines`, a POI name.
 String? get target;/// Free-form structured parameters (counts, directions, magnitudes).
 Map<String, Object?> get params;/// Model self-reported confidence, 0..1. Values below the profile
/// threshold are rejected by the Tactical Core.
 double get confidence;/// Original transcript this intent was derived from.
 String get sourceText;
/// Create a copy of VoiceIntent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VoiceIntentCopyWith<VoiceIntent> get copyWith => _$VoiceIntentCopyWithImpl<VoiceIntent>(this as VoiceIntent, _$identity);

  /// Serializes this VoiceIntent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as VoiceIntent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VoiceIntent&&(identical(other.action, _this.action) || other.action == _this.action)&&(identical(other.target, _this.target) || other.target == _this.target)&&const DeepCollectionEquality().equals(other.params, _this.params)&&(identical(other.confidence, _this.confidence) || other.confidence == _this.confidence)&&(identical(other.sourceText, _this.sourceText) || other.sourceText == _this.sourceText));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as VoiceIntent;
  return Object.hash(runtimeType,_this.action,_this.target,const DeepCollectionEquality().hash(_this.params),_this.confidence,_this.sourceText);
}

@override
String toString() {
  final _this = this as VoiceIntent;
  return 'VoiceIntent(action: ${_this.action}, target: ${_this.target}, params: ${_this.params}, confidence: ${_this.confidence}, sourceText: ${_this.sourceText})';
}


}

/// @nodoc
abstract mixin class $VoiceIntentCopyWith<$Res>  {
  factory $VoiceIntentCopyWith(VoiceIntent value, $Res Function(VoiceIntent) _then) = _$VoiceIntentCopyWithImpl;
@useResult
$Res call({
 String action, String? target, Map<String, Object?> params, double confidence, String sourceText
});




}
/// @nodoc
class _$VoiceIntentCopyWithImpl<$Res>
    implements $VoiceIntentCopyWith<$Res> {
  _$VoiceIntentCopyWithImpl(this._self, this._then);

  final VoiceIntent _self;
  final $Res Function(VoiceIntent) _then;

/// Create a copy of VoiceIntent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? action = null,Object? target = freezed,Object? params = null,Object? confidence = null,Object? sourceText = null,}) {
  return _then(VoiceIntent(
action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,target: freezed == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String?,params: null == params ? _self.params : params // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,confidence: null == confidence ? _self.confidence : confidence // ignore: cast_nullable_to_non_nullable
as double,sourceText: null == sourceText ? _self.sourceText : sourceText // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [VoiceIntent].
extension VoiceIntentPatterns on VoiceIntent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VoiceIntent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VoiceIntent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VoiceIntent value)  $default,){
final _that = this;
switch (_that) {
case _VoiceIntent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VoiceIntent value)?  $default,){
final _that = this;
switch (_that) {
case _VoiceIntent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String action,  String? target,  Map<String, Object?> params,  double confidence,  String sourceText)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VoiceIntent() when $default != null:
return $default(_that.action,_that.target,_that.params,_that.confidence,_that.sourceText);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String action,  String? target,  Map<String, Object?> params,  double confidence,  String sourceText)  $default,) {final _that = this;
switch (_that) {
case _VoiceIntent():
return $default(_that.action,_that.target,_that.params,_that.confidence,_that.sourceText);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String action,  String? target,  Map<String, Object?> params,  double confidence,  String sourceText)?  $default,) {final _that = this;
switch (_that) {
case _VoiceIntent() when $default != null:
return $default(_that.action,_that.target,_that.params,_that.confidence,_that.sourceText);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _VoiceIntent extends VoiceIntent {
  const _VoiceIntent({required this.action, this.target,  Map<String, Object?> params = const <String, Object?>{}, this.confidence = 0.0, this.sourceText = ''}): assert(confidence >= 0 && confidence <= 1, 'confidence must be 0..1'),assert(action != "", 'action must not be empty'),_params = params,super._();
  factory _VoiceIntent.fromJson(Map<String, dynamic> json) => _$VoiceIntentFromJson(json);

/// Semantic action id, e.g. `toggle_landing_gear`. See [IntentCatalog].
@override final  String action;
/// Optional sub-target, e.g. `shields`, `engines`, a POI name.
@override final  String? target;
/// Free-form structured parameters (counts, directions, magnitudes).
 final  Map<String, Object?> _params;
/// Free-form structured parameters (counts, directions, magnitudes).
@override@JsonKey() Map<String, Object?> get params {
  if (_params is EqualUnmodifiableMapView) return _params;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_params);
}

/// Model self-reported confidence, 0..1. Values below the profile
/// threshold are rejected by the Tactical Core.
@override@JsonKey() final  double confidence;
/// Original transcript this intent was derived from.
@override@JsonKey() final  String sourceText;

/// Create a copy of VoiceIntent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VoiceIntentCopyWith<_VoiceIntent> get copyWith => __$VoiceIntentCopyWithImpl<_VoiceIntent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$VoiceIntentToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VoiceIntent&&(identical(other.action, action) || other.action == action)&&(identical(other.target, target) || other.target == target)&&const DeepCollectionEquality().equals(other.params, _params)&&(identical(other.confidence, confidence) || other.confidence == confidence)&&(identical(other.sourceText, sourceText) || other.sourceText == sourceText));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,action,target,const DeepCollectionEquality().hash(_params),confidence,sourceText);
}

@override
String toString() {
    return 'VoiceIntent(action: $action, target: $target, params: $params, confidence: $confidence, sourceText: $sourceText)';
}


}

/// @nodoc
abstract mixin class _$VoiceIntentCopyWith<$Res> implements $VoiceIntentCopyWith<$Res> {
  factory _$VoiceIntentCopyWith(_VoiceIntent value, $Res Function(_VoiceIntent) _then) = __$VoiceIntentCopyWithImpl;
@override @useResult
$Res call({
 String action, String? target, Map<String, Object?> params, double confidence, String sourceText
});




}
/// @nodoc
class __$VoiceIntentCopyWithImpl<$Res>
    implements _$VoiceIntentCopyWith<$Res> {
  __$VoiceIntentCopyWithImpl(this._self, this._then);

  final _VoiceIntent _self;
  final $Res Function(_VoiceIntent) _then;

/// Create a copy of VoiceIntent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? action = null,Object? target = freezed,Object? params = null,Object? confidence = null,Object? sourceText = null,}) {
  return _then(_VoiceIntent(
action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,target: freezed == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String?,params: null == params ? _self._params : params // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,confidence: null == confidence ? _self.confidence : confidence // ignore: cast_nullable_to_non_nullable
as double,sourceText: null == sourceText ? _self.sourceText : sourceText // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
