// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ship_component.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ShipComponent {

 String get slotName; ComponentType get type; int get size; String? get grade; String? get itemClass; String? get itemName;
/// Create a copy of ShipComponent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShipComponentCopyWith<ShipComponent> get copyWith => _$ShipComponentCopyWithImpl<ShipComponent>(this as ShipComponent, _$identity);

  /// Serializes this ShipComponent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ShipComponent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShipComponent&&(identical(other.slotName, _this.slotName) || other.slotName == _this.slotName)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.size, _this.size) || other.size == _this.size)&&(identical(other.grade, _this.grade) || other.grade == _this.grade)&&(identical(other.itemClass, _this.itemClass) || other.itemClass == _this.itemClass)&&(identical(other.itemName, _this.itemName) || other.itemName == _this.itemName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ShipComponent;
  return Object.hash(runtimeType,_this.slotName,_this.type,_this.size,_this.grade,_this.itemClass,_this.itemName);
}

@override
String toString() {
  final _this = this as ShipComponent;
  return 'ShipComponent(slotName: ${_this.slotName}, type: ${_this.type}, size: ${_this.size}, grade: ${_this.grade}, itemClass: ${_this.itemClass}, itemName: ${_this.itemName})';
}


}

/// @nodoc
abstract mixin class $ShipComponentCopyWith<$Res>  {
  factory $ShipComponentCopyWith(ShipComponent value, $Res Function(ShipComponent) _then) = _$ShipComponentCopyWithImpl;
@useResult
$Res call({
 String slotName, ComponentType type, int size, String? grade, String? itemClass, String? itemName
});




}
/// @nodoc
class _$ShipComponentCopyWithImpl<$Res>
    implements $ShipComponentCopyWith<$Res> {
  _$ShipComponentCopyWithImpl(this._self, this._then);

  final ShipComponent _self;
  final $Res Function(ShipComponent) _then;

/// Create a copy of ShipComponent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? slotName = null,Object? type = null,Object? size = null,Object? grade = freezed,Object? itemClass = freezed,Object? itemName = freezed,}) {
  return _then(ShipComponent(
slotName: null == slotName ? _self.slotName : slotName // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ComponentType,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as int,grade: freezed == grade ? _self.grade : grade // ignore: cast_nullable_to_non_nullable
as String?,itemClass: freezed == itemClass ? _self.itemClass : itemClass // ignore: cast_nullable_to_non_nullable
as String?,itemName: freezed == itemName ? _self.itemName : itemName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ShipComponent].
extension ShipComponentPatterns on ShipComponent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShipComponent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShipComponent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShipComponent value)  $default,){
final _that = this;
switch (_that) {
case _ShipComponent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShipComponent value)?  $default,){
final _that = this;
switch (_that) {
case _ShipComponent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String slotName,  ComponentType type,  int size,  String? grade,  String? itemClass,  String? itemName)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShipComponent() when $default != null:
return $default(_that.slotName,_that.type,_that.size,_that.grade,_that.itemClass,_that.itemName);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String slotName,  ComponentType type,  int size,  String? grade,  String? itemClass,  String? itemName)  $default,) {final _that = this;
switch (_that) {
case _ShipComponent():
return $default(_that.slotName,_that.type,_that.size,_that.grade,_that.itemClass,_that.itemName);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String slotName,  ComponentType type,  int size,  String? grade,  String? itemClass,  String? itemName)?  $default,) {final _that = this;
switch (_that) {
case _ShipComponent() when $default != null:
return $default(_that.slotName,_that.type,_that.size,_that.grade,_that.itemClass,_that.itemName);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ShipComponent extends ShipComponent {
  const _ShipComponent({required this.slotName, required this.type, required this.size, this.grade, this.itemClass, this.itemName}): assert(slotName != "", 'slotName must not be empty'),assert(size >= 0 && size <= 12, 'size must be 0..12'),super._();
  factory _ShipComponent.fromJson(Map<String, dynamic> json) => _$ShipComponentFromJson(json);

@override final  String slotName;
@override final  ComponentType type;
@override final  int size;
@override final  String? grade;
@override final  String? itemClass;
@override final  String? itemName;

/// Create a copy of ShipComponent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShipComponentCopyWith<_ShipComponent> get copyWith => __$ShipComponentCopyWithImpl<_ShipComponent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ShipComponentToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShipComponent&&(identical(other.slotName, slotName) || other.slotName == slotName)&&(identical(other.type, type) || other.type == type)&&(identical(other.size, size) || other.size == size)&&(identical(other.grade, grade) || other.grade == grade)&&(identical(other.itemClass, itemClass) || other.itemClass == itemClass)&&(identical(other.itemName, itemName) || other.itemName == itemName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,slotName,type,size,grade,itemClass,itemName);
}

@override
String toString() {
    return 'ShipComponent(slotName: $slotName, type: $type, size: $size, grade: $grade, itemClass: $itemClass, itemName: $itemName)';
}


}

/// @nodoc
abstract mixin class _$ShipComponentCopyWith<$Res> implements $ShipComponentCopyWith<$Res> {
  factory _$ShipComponentCopyWith(_ShipComponent value, $Res Function(_ShipComponent) _then) = __$ShipComponentCopyWithImpl;
@override @useResult
$Res call({
 String slotName, ComponentType type, int size, String? grade, String? itemClass, String? itemName
});




}
/// @nodoc
class __$ShipComponentCopyWithImpl<$Res>
    implements _$ShipComponentCopyWith<$Res> {
  __$ShipComponentCopyWithImpl(this._self, this._then);

  final _ShipComponent _self;
  final $Res Function(_ShipComponent) _then;

/// Create a copy of ShipComponent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? slotName = null,Object? type = null,Object? size = null,Object? grade = freezed,Object? itemClass = freezed,Object? itemName = freezed,}) {
  return _then(_ShipComponent(
slotName: null == slotName ? _self.slotName : slotName // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ComponentType,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as int,grade: freezed == grade ? _self.grade : grade // ignore: cast_nullable_to_non_nullable
as String?,itemClass: freezed == itemClass ? _self.itemClass : itemClass // ignore: cast_nullable_to_non_nullable
as String?,itemName: freezed == itemName ? _self.itemName : itemName // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
