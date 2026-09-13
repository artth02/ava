// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ship_config.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ShipConfig {

 String get id; String get name; String get manufacturer;/// e.g. `Light Fighter`, `Medium Freight`, `Exploration`.
 String get role; ShipSize get size; int get crewMin; int get crewMax; List<ShipComponent> get components;
/// Create a copy of ShipConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShipConfigCopyWith<ShipConfig> get copyWith => _$ShipConfigCopyWithImpl<ShipConfig>(this as ShipConfig, _$identity);

  /// Serializes this ShipConfig to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ShipConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShipConfig&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.manufacturer, _this.manufacturer) || other.manufacturer == _this.manufacturer)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.size, _this.size) || other.size == _this.size)&&(identical(other.crewMin, _this.crewMin) || other.crewMin == _this.crewMin)&&(identical(other.crewMax, _this.crewMax) || other.crewMax == _this.crewMax)&&const DeepCollectionEquality().equals(other.components, _this.components));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ShipConfig;
  return Object.hash(runtimeType,_this.id,_this.name,_this.manufacturer,_this.role,_this.size,_this.crewMin,_this.crewMax,const DeepCollectionEquality().hash(_this.components));
}

@override
String toString() {
  final _this = this as ShipConfig;
  return 'ShipConfig(id: ${_this.id}, name: ${_this.name}, manufacturer: ${_this.manufacturer}, role: ${_this.role}, size: ${_this.size}, crewMin: ${_this.crewMin}, crewMax: ${_this.crewMax}, components: ${_this.components})';
}


}

/// @nodoc
abstract mixin class $ShipConfigCopyWith<$Res>  {
  factory $ShipConfigCopyWith(ShipConfig value, $Res Function(ShipConfig) _then) = _$ShipConfigCopyWithImpl;
@useResult
$Res call({
 String id, String name, String manufacturer, String role, ShipSize size, int crewMin, int crewMax, List<ShipComponent> components
});




}
/// @nodoc
class _$ShipConfigCopyWithImpl<$Res>
    implements $ShipConfigCopyWith<$Res> {
  _$ShipConfigCopyWithImpl(this._self, this._then);

  final ShipConfig _self;
  final $Res Function(ShipConfig) _then;

/// Create a copy of ShipConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? manufacturer = null,Object? role = null,Object? size = null,Object? crewMin = null,Object? crewMax = null,Object? components = null,}) {
  return _then(ShipConfig(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,manufacturer: null == manufacturer ? _self.manufacturer : manufacturer // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as ShipSize,crewMin: null == crewMin ? _self.crewMin : crewMin // ignore: cast_nullable_to_non_nullable
as int,crewMax: null == crewMax ? _self.crewMax : crewMax // ignore: cast_nullable_to_non_nullable
as int,components: null == components ? _self.components : components // ignore: cast_nullable_to_non_nullable
as List<ShipComponent>,
  ));
}

}


/// Adds pattern-matching-related methods to [ShipConfig].
extension ShipConfigPatterns on ShipConfig {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShipConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShipConfig() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShipConfig value)  $default,){
final _that = this;
switch (_that) {
case _ShipConfig():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShipConfig value)?  $default,){
final _that = this;
switch (_that) {
case _ShipConfig() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String manufacturer,  String role,  ShipSize size,  int crewMin,  int crewMax,  List<ShipComponent> components)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShipConfig() when $default != null:
return $default(_that.id,_that.name,_that.manufacturer,_that.role,_that.size,_that.crewMin,_that.crewMax,_that.components);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String manufacturer,  String role,  ShipSize size,  int crewMin,  int crewMax,  List<ShipComponent> components)  $default,) {final _that = this;
switch (_that) {
case _ShipConfig():
return $default(_that.id,_that.name,_that.manufacturer,_that.role,_that.size,_that.crewMin,_that.crewMax,_that.components);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String manufacturer,  String role,  ShipSize size,  int crewMin,  int crewMax,  List<ShipComponent> components)?  $default,) {final _that = this;
switch (_that) {
case _ShipConfig() when $default != null:
return $default(_that.id,_that.name,_that.manufacturer,_that.role,_that.size,_that.crewMin,_that.crewMax,_that.components);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ShipConfig extends ShipConfig {
  const _ShipConfig({required this.id, required this.name, required this.manufacturer, this.role = '', this.size = ShipSize.small, this.crewMin = 1, this.crewMax = 1,  List<ShipComponent> components = const <ShipComponent>[]}): assert(id != "", 'id must not be empty'),assert(name != "", 'name must not be empty'),assert(crewMin >= 0, 'crewMin must be >= 0'),assert(crewMax >= crewMin, 'crewMax must be >= crewMin'),_components = components,super._();
  factory _ShipConfig.fromJson(Map<String, dynamic> json) => _$ShipConfigFromJson(json);

@override final  String id;
@override final  String name;
@override final  String manufacturer;
/// e.g. `Light Fighter`, `Medium Freight`, `Exploration`.
@override@JsonKey() final  String role;
@override@JsonKey() final  ShipSize size;
@override@JsonKey() final  int crewMin;
@override@JsonKey() final  int crewMax;
 final  List<ShipComponent> _components;
@override@JsonKey() List<ShipComponent> get components {
  if (_components is EqualUnmodifiableListView) return _components;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_components);
}


/// Create a copy of ShipConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShipConfigCopyWith<_ShipConfig> get copyWith => __$ShipConfigCopyWithImpl<_ShipConfig>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ShipConfigToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShipConfig&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.manufacturer, manufacturer) || other.manufacturer == manufacturer)&&(identical(other.role, role) || other.role == role)&&(identical(other.size, size) || other.size == size)&&(identical(other.crewMin, crewMin) || other.crewMin == crewMin)&&(identical(other.crewMax, crewMax) || other.crewMax == crewMax)&&const DeepCollectionEquality().equals(other.components, _components));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,manufacturer,role,size,crewMin,crewMax,const DeepCollectionEquality().hash(_components));
}

@override
String toString() {
    return 'ShipConfig(id: $id, name: $name, manufacturer: $manufacturer, role: $role, size: $size, crewMin: $crewMin, crewMax: $crewMax, components: $components)';
}


}

/// @nodoc
abstract mixin class _$ShipConfigCopyWith<$Res> implements $ShipConfigCopyWith<$Res> {
  factory _$ShipConfigCopyWith(_ShipConfig value, $Res Function(_ShipConfig) _then) = __$ShipConfigCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String manufacturer, String role, ShipSize size, int crewMin, int crewMax, List<ShipComponent> components
});




}
/// @nodoc
class __$ShipConfigCopyWithImpl<$Res>
    implements _$ShipConfigCopyWith<$Res> {
  __$ShipConfigCopyWithImpl(this._self, this._then);

  final _ShipConfig _self;
  final $Res Function(_ShipConfig) _then;

/// Create a copy of ShipConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? manufacturer = null,Object? role = null,Object? size = null,Object? crewMin = null,Object? crewMax = null,Object? components = null,}) {
  return _then(_ShipConfig(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,manufacturer: null == manufacturer ? _self.manufacturer : manufacturer // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as ShipSize,crewMin: null == crewMin ? _self.crewMin : crewMin // ignore: cast_nullable_to_non_nullable
as int,crewMax: null == crewMax ? _self.crewMax : crewMax // ignore: cast_nullable_to_non_nullable
as int,components: null == components ? _self._components : components // ignore: cast_nullable_to_non_nullable
as List<ShipComponent>,
  ));
}


}

// dart format on
