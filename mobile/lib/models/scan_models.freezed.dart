// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'scan_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
  'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models',
);

Text2 _$Text2FromJson(Map<String, dynamic> json) {
  return _Text2.fromJson(json);
}

/// @nodoc
mixin _$Text2 {
  String get en => throw _privateConstructorUsedError;
  String get km => throw _privateConstructorUsedError;

  /// Serializes this Text2 to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of Text2
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $Text2CopyWith<Text2> get copyWith => throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $Text2CopyWith<$Res> {
  factory $Text2CopyWith(Text2 value, $Res Function(Text2) then) =
      _$Text2CopyWithImpl<$Res, Text2>;
  @useResult
  $Res call({String en, String km});
}

/// @nodoc
class _$Text2CopyWithImpl<$Res, $Val extends Text2>
    implements $Text2CopyWith<$Res> {
  _$Text2CopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of Text2
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? en = null, Object? km = null}) {
    return _then(
      _value.copyWith(
            en: null == en
                ? _value.en
                : en // ignore: cast_nullable_to_non_nullable
                      as String,
            km: null == km
                ? _value.km
                : km // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$Text2ImplCopyWith<$Res> implements $Text2CopyWith<$Res> {
  factory _$$Text2ImplCopyWith(
    _$Text2Impl value,
    $Res Function(_$Text2Impl) then,
  ) = __$$Text2ImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({String en, String km});
}

/// @nodoc
class __$$Text2ImplCopyWithImpl<$Res>
    extends _$Text2CopyWithImpl<$Res, _$Text2Impl>
    implements _$$Text2ImplCopyWith<$Res> {
  __$$Text2ImplCopyWithImpl(
    _$Text2Impl _value,
    $Res Function(_$Text2Impl) _then,
  ) : super(_value, _then);

  /// Create a copy of Text2
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? en = null, Object? km = null}) {
    return _then(
      _$Text2Impl(
        en: null == en
            ? _value.en
            : en // ignore: cast_nullable_to_non_nullable
                  as String,
        km: null == km
            ? _value.km
            : km // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$Text2Impl extends _Text2 {
  const _$Text2Impl({required this.en, required this.km}) : super._();

  factory _$Text2Impl.fromJson(Map<String, dynamic> json) =>
      _$$Text2ImplFromJson(json);

  @override
  final String en;
  @override
  final String km;

  @override
  String toString() {
    return 'Text2(en: $en, km: $km)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$Text2Impl &&
            (identical(other.en, en) || other.en == en) &&
            (identical(other.km, km) || other.km == km));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, en, km);

  /// Create a copy of Text2
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$Text2ImplCopyWith<_$Text2Impl> get copyWith =>
      __$$Text2ImplCopyWithImpl<_$Text2Impl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$Text2ImplToJson(this);
  }
}

abstract class _Text2 extends Text2 {
  const factory _Text2({required final String en, required final String km}) =
      _$Text2Impl;
  const _Text2._() : super._();

  factory _Text2.fromJson(Map<String, dynamic> json) = _$Text2Impl.fromJson;

  @override
  String get en;
  @override
  String get km;

  /// Create a copy of Text2
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$Text2ImplCopyWith<_$Text2Impl> get copyWith =>
      throw _privateConstructorUsedError;
}

FindingItem _$FindingItemFromJson(Map<String, dynamic> json) {
  return _FindingItem.fromJson(json);
}

/// @nodoc
mixin _$FindingItem {
  String get code => throw _privateConstructorUsedError;
  int get weight => throw _privateConstructorUsedError;
  Text2 get title => throw _privateConstructorUsedError;
  Text2 get detail => throw _privateConstructorUsedError;
  String? get evidence => throw _privateConstructorUsedError;

  /// Serializes this FindingItem to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of FindingItem
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $FindingItemCopyWith<FindingItem> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $FindingItemCopyWith<$Res> {
  factory $FindingItemCopyWith(
    FindingItem value,
    $Res Function(FindingItem) then,
  ) = _$FindingItemCopyWithImpl<$Res, FindingItem>;
  @useResult
  $Res call({
    String code,
    int weight,
    Text2 title,
    Text2 detail,
    String? evidence,
  });

  $Text2CopyWith<$Res> get title;
  $Text2CopyWith<$Res> get detail;
}

/// @nodoc
class _$FindingItemCopyWithImpl<$Res, $Val extends FindingItem>
    implements $FindingItemCopyWith<$Res> {
  _$FindingItemCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of FindingItem
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? code = null,
    Object? weight = null,
    Object? title = null,
    Object? detail = null,
    Object? evidence = freezed,
  }) {
    return _then(
      _value.copyWith(
            code: null == code
                ? _value.code
                : code // ignore: cast_nullable_to_non_nullable
                      as String,
            weight: null == weight
                ? _value.weight
                : weight // ignore: cast_nullable_to_non_nullable
                      as int,
            title: null == title
                ? _value.title
                : title // ignore: cast_nullable_to_non_nullable
                      as Text2,
            detail: null == detail
                ? _value.detail
                : detail // ignore: cast_nullable_to_non_nullable
                      as Text2,
            evidence: freezed == evidence
                ? _value.evidence
                : evidence // ignore: cast_nullable_to_non_nullable
                      as String?,
          )
          as $Val,
    );
  }

  /// Create a copy of FindingItem
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Text2CopyWith<$Res> get title {
    return $Text2CopyWith<$Res>(_value.title, (value) {
      return _then(_value.copyWith(title: value) as $Val);
    });
  }

  /// Create a copy of FindingItem
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Text2CopyWith<$Res> get detail {
    return $Text2CopyWith<$Res>(_value.detail, (value) {
      return _then(_value.copyWith(detail: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$FindingItemImplCopyWith<$Res>
    implements $FindingItemCopyWith<$Res> {
  factory _$$FindingItemImplCopyWith(
    _$FindingItemImpl value,
    $Res Function(_$FindingItemImpl) then,
  ) = __$$FindingItemImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String code,
    int weight,
    Text2 title,
    Text2 detail,
    String? evidence,
  });

  @override
  $Text2CopyWith<$Res> get title;
  @override
  $Text2CopyWith<$Res> get detail;
}

/// @nodoc
class __$$FindingItemImplCopyWithImpl<$Res>
    extends _$FindingItemCopyWithImpl<$Res, _$FindingItemImpl>
    implements _$$FindingItemImplCopyWith<$Res> {
  __$$FindingItemImplCopyWithImpl(
    _$FindingItemImpl _value,
    $Res Function(_$FindingItemImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of FindingItem
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? code = null,
    Object? weight = null,
    Object? title = null,
    Object? detail = null,
    Object? evidence = freezed,
  }) {
    return _then(
      _$FindingItemImpl(
        code: null == code
            ? _value.code
            : code // ignore: cast_nullable_to_non_nullable
                  as String,
        weight: null == weight
            ? _value.weight
            : weight // ignore: cast_nullable_to_non_nullable
                  as int,
        title: null == title
            ? _value.title
            : title // ignore: cast_nullable_to_non_nullable
                  as Text2,
        detail: null == detail
            ? _value.detail
            : detail // ignore: cast_nullable_to_non_nullable
                  as Text2,
        evidence: freezed == evidence
            ? _value.evidence
            : evidence // ignore: cast_nullable_to_non_nullable
                  as String?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$FindingItemImpl implements _FindingItem {
  const _$FindingItemImpl({
    required this.code,
    required this.weight,
    required this.title,
    required this.detail,
    this.evidence,
  });

  factory _$FindingItemImpl.fromJson(Map<String, dynamic> json) =>
      _$$FindingItemImplFromJson(json);

  @override
  final String code;
  @override
  final int weight;
  @override
  final Text2 title;
  @override
  final Text2 detail;
  @override
  final String? evidence;

  @override
  String toString() {
    return 'FindingItem(code: $code, weight: $weight, title: $title, detail: $detail, evidence: $evidence)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$FindingItemImpl &&
            (identical(other.code, code) || other.code == code) &&
            (identical(other.weight, weight) || other.weight == weight) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.detail, detail) || other.detail == detail) &&
            (identical(other.evidence, evidence) ||
                other.evidence == evidence));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode =>
      Object.hash(runtimeType, code, weight, title, detail, evidence);

  /// Create a copy of FindingItem
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$FindingItemImplCopyWith<_$FindingItemImpl> get copyWith =>
      __$$FindingItemImplCopyWithImpl<_$FindingItemImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$FindingItemImplToJson(this);
  }
}

abstract class _FindingItem implements FindingItem {
  const factory _FindingItem({
    required final String code,
    required final int weight,
    required final Text2 title,
    required final Text2 detail,
    final String? evidence,
  }) = _$FindingItemImpl;

  factory _FindingItem.fromJson(Map<String, dynamic> json) =
      _$FindingItemImpl.fromJson;

  @override
  String get code;
  @override
  int get weight;
  @override
  Text2 get title;
  @override
  Text2 get detail;
  @override
  String? get evidence;

  /// Create a copy of FindingItem
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$FindingItemImplCopyWith<_$FindingItemImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

SourceItem _$SourceItemFromJson(Map<String, dynamic> json) {
  return _SourceItem.fromJson(json);
}

/// @nodoc
mixin _$SourceItem {
  String get name => throw _privateConstructorUsedError;
  String get status => throw _privateConstructorUsedError;
  String get detail => throw _privateConstructorUsedError;

  /// Serializes this SourceItem to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of SourceItem
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $SourceItemCopyWith<SourceItem> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $SourceItemCopyWith<$Res> {
  factory $SourceItemCopyWith(
    SourceItem value,
    $Res Function(SourceItem) then,
  ) = _$SourceItemCopyWithImpl<$Res, SourceItem>;
  @useResult
  $Res call({String name, String status, String detail});
}

/// @nodoc
class _$SourceItemCopyWithImpl<$Res, $Val extends SourceItem>
    implements $SourceItemCopyWith<$Res> {
  _$SourceItemCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of SourceItem
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? name = null,
    Object? status = null,
    Object? detail = null,
  }) {
    return _then(
      _value.copyWith(
            name: null == name
                ? _value.name
                : name // ignore: cast_nullable_to_non_nullable
                      as String,
            status: null == status
                ? _value.status
                : status // ignore: cast_nullable_to_non_nullable
                      as String,
            detail: null == detail
                ? _value.detail
                : detail // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$SourceItemImplCopyWith<$Res>
    implements $SourceItemCopyWith<$Res> {
  factory _$$SourceItemImplCopyWith(
    _$SourceItemImpl value,
    $Res Function(_$SourceItemImpl) then,
  ) = __$$SourceItemImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({String name, String status, String detail});
}

/// @nodoc
class __$$SourceItemImplCopyWithImpl<$Res>
    extends _$SourceItemCopyWithImpl<$Res, _$SourceItemImpl>
    implements _$$SourceItemImplCopyWith<$Res> {
  __$$SourceItemImplCopyWithImpl(
    _$SourceItemImpl _value,
    $Res Function(_$SourceItemImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of SourceItem
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? name = null,
    Object? status = null,
    Object? detail = null,
  }) {
    return _then(
      _$SourceItemImpl(
        name: null == name
            ? _value.name
            : name // ignore: cast_nullable_to_non_nullable
                  as String,
        status: null == status
            ? _value.status
            : status // ignore: cast_nullable_to_non_nullable
                  as String,
        detail: null == detail
            ? _value.detail
            : detail // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$SourceItemImpl implements _SourceItem {
  const _$SourceItemImpl({
    required this.name,
    required this.status,
    this.detail = '',
  });

  factory _$SourceItemImpl.fromJson(Map<String, dynamic> json) =>
      _$$SourceItemImplFromJson(json);

  @override
  final String name;
  @override
  final String status;
  @override
  @JsonKey()
  final String detail;

  @override
  String toString() {
    return 'SourceItem(name: $name, status: $status, detail: $detail)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$SourceItemImpl &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.status, status) || other.status == status) &&
            (identical(other.detail, detail) || other.detail == detail));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, name, status, detail);

  /// Create a copy of SourceItem
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$SourceItemImplCopyWith<_$SourceItemImpl> get copyWith =>
      __$$SourceItemImplCopyWithImpl<_$SourceItemImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$SourceItemImplToJson(this);
  }
}

abstract class _SourceItem implements SourceItem {
  const factory _SourceItem({
    required final String name,
    required final String status,
    final String detail,
  }) = _$SourceItemImpl;

  factory _SourceItem.fromJson(Map<String, dynamic> json) =
      _$SourceItemImpl.fromJson;

  @override
  String get name;
  @override
  String get status;
  @override
  String get detail;

  /// Create a copy of SourceItem
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$SourceItemImplCopyWith<_$SourceItemImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

AiInfo _$AiInfoFromJson(Map<String, dynamic> json) {
  return _AiInfo.fromJson(json);
}

/// @nodoc
mixin _$AiInfo {
  bool get used => throw _privateConstructorUsedError;
  String? get provider => throw _privateConstructorUsedError;
  String? get model => throw _privateConstructorUsedError;
  Text2? get explanation => throw _privateConstructorUsedError;

  /// Serializes this AiInfo to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AiInfo
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AiInfoCopyWith<AiInfo> get copyWith => throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AiInfoCopyWith<$Res> {
  factory $AiInfoCopyWith(AiInfo value, $Res Function(AiInfo) then) =
      _$AiInfoCopyWithImpl<$Res, AiInfo>;
  @useResult
  $Res call({bool used, String? provider, String? model, Text2? explanation});

  $Text2CopyWith<$Res>? get explanation;
}

/// @nodoc
class _$AiInfoCopyWithImpl<$Res, $Val extends AiInfo>
    implements $AiInfoCopyWith<$Res> {
  _$AiInfoCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AiInfo
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? used = null,
    Object? provider = freezed,
    Object? model = freezed,
    Object? explanation = freezed,
  }) {
    return _then(
      _value.copyWith(
            used: null == used
                ? _value.used
                : used // ignore: cast_nullable_to_non_nullable
                      as bool,
            provider: freezed == provider
                ? _value.provider
                : provider // ignore: cast_nullable_to_non_nullable
                      as String?,
            model: freezed == model
                ? _value.model
                : model // ignore: cast_nullable_to_non_nullable
                      as String?,
            explanation: freezed == explanation
                ? _value.explanation
                : explanation // ignore: cast_nullable_to_non_nullable
                      as Text2?,
          )
          as $Val,
    );
  }

  /// Create a copy of AiInfo
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Text2CopyWith<$Res>? get explanation {
    if (_value.explanation == null) {
      return null;
    }

    return $Text2CopyWith<$Res>(_value.explanation!, (value) {
      return _then(_value.copyWith(explanation: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$AiInfoImplCopyWith<$Res> implements $AiInfoCopyWith<$Res> {
  factory _$$AiInfoImplCopyWith(
    _$AiInfoImpl value,
    $Res Function(_$AiInfoImpl) then,
  ) = __$$AiInfoImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({bool used, String? provider, String? model, Text2? explanation});

  @override
  $Text2CopyWith<$Res>? get explanation;
}

/// @nodoc
class __$$AiInfoImplCopyWithImpl<$Res>
    extends _$AiInfoCopyWithImpl<$Res, _$AiInfoImpl>
    implements _$$AiInfoImplCopyWith<$Res> {
  __$$AiInfoImplCopyWithImpl(
    _$AiInfoImpl _value,
    $Res Function(_$AiInfoImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AiInfo
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? used = null,
    Object? provider = freezed,
    Object? model = freezed,
    Object? explanation = freezed,
  }) {
    return _then(
      _$AiInfoImpl(
        used: null == used
            ? _value.used
            : used // ignore: cast_nullable_to_non_nullable
                  as bool,
        provider: freezed == provider
            ? _value.provider
            : provider // ignore: cast_nullable_to_non_nullable
                  as String?,
        model: freezed == model
            ? _value.model
            : model // ignore: cast_nullable_to_non_nullable
                  as String?,
        explanation: freezed == explanation
            ? _value.explanation
            : explanation // ignore: cast_nullable_to_non_nullable
                  as Text2?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AiInfoImpl implements _AiInfo {
  const _$AiInfoImpl({
    required this.used,
    this.provider,
    this.model,
    this.explanation,
  });

  factory _$AiInfoImpl.fromJson(Map<String, dynamic> json) =>
      _$$AiInfoImplFromJson(json);

  @override
  final bool used;
  @override
  final String? provider;
  @override
  final String? model;
  @override
  final Text2? explanation;

  @override
  String toString() {
    return 'AiInfo(used: $used, provider: $provider, model: $model, explanation: $explanation)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AiInfoImpl &&
            (identical(other.used, used) || other.used == used) &&
            (identical(other.provider, provider) ||
                other.provider == provider) &&
            (identical(other.model, model) || other.model == model) &&
            (identical(other.explanation, explanation) ||
                other.explanation == explanation));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode =>
      Object.hash(runtimeType, used, provider, model, explanation);

  /// Create a copy of AiInfo
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AiInfoImplCopyWith<_$AiInfoImpl> get copyWith =>
      __$$AiInfoImplCopyWithImpl<_$AiInfoImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AiInfoImplToJson(this);
  }
}

abstract class _AiInfo implements AiInfo {
  const factory _AiInfo({
    required final bool used,
    final String? provider,
    final String? model,
    final Text2? explanation,
  }) = _$AiInfoImpl;

  factory _AiInfo.fromJson(Map<String, dynamic> json) = _$AiInfoImpl.fromJson;

  @override
  bool get used;
  @override
  String? get provider;
  @override
  String? get model;
  @override
  Text2? get explanation;

  /// Create a copy of AiInfo
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AiInfoImplCopyWith<_$AiInfoImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

ScanResultModel _$ScanResultModelFromJson(Map<String, dynamic> json) {
  return _ScanResultModel.fromJson(json);
}

/// @nodoc
mixin _$ScanResultModel {
  String get id => throw _privateConstructorUsedError;
  String get kind => throw _privateConstructorUsedError;
  String get status => throw _privateConstructorUsedError;
  @JsonKey(name: 'analyzed_at')
  String get analyzedAt => throw _privateConstructorUsedError;
  bool get offline => throw _privateConstructorUsedError;
  @JsonKey(name: 'result_token')
  String? get resultToken => throw _privateConstructorUsedError;
  @JsonKey(name: 'error_code')
  String? get errorCode => throw _privateConstructorUsedError;
  @JsonKey(name: 'risk_level')
  String? get riskLevel => throw _privateConstructorUsedError;
  @JsonKey(name: 'risk_score')
  int? get riskScore => throw _privateConstructorUsedError;
  String? get confidence => throw _privateConstructorUsedError;
  String? get category => throw _privateConstructorUsedError;
  Text2? get summary => throw _privateConstructorUsedError;
  List<FindingItem> get findings => throw _privateConstructorUsedError;
  List<Text2> get recommendations => throw _privateConstructorUsedError;
  List<Text2> get limitations => throw _privateConstructorUsedError;
  Map<String, dynamic> get data => throw _privateConstructorUsedError;
  List<SourceItem> get sources => throw _privateConstructorUsedError;
  AiInfo? get ai => throw _privateConstructorUsedError;

  /// Serializes this ScanResultModel to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of ScanResultModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ScanResultModelCopyWith<ScanResultModel> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ScanResultModelCopyWith<$Res> {
  factory $ScanResultModelCopyWith(
    ScanResultModel value,
    $Res Function(ScanResultModel) then,
  ) = _$ScanResultModelCopyWithImpl<$Res, ScanResultModel>;
  @useResult
  $Res call({
    String id,
    String kind,
    String status,
    @JsonKey(name: 'analyzed_at') String analyzedAt,
    bool offline,
    @JsonKey(name: 'result_token') String? resultToken,
    @JsonKey(name: 'error_code') String? errorCode,
    @JsonKey(name: 'risk_level') String? riskLevel,
    @JsonKey(name: 'risk_score') int? riskScore,
    String? confidence,
    String? category,
    Text2? summary,
    List<FindingItem> findings,
    List<Text2> recommendations,
    List<Text2> limitations,
    Map<String, dynamic> data,
    List<SourceItem> sources,
    AiInfo? ai,
  });

  $Text2CopyWith<$Res>? get summary;
  $AiInfoCopyWith<$Res>? get ai;
}

/// @nodoc
class _$ScanResultModelCopyWithImpl<$Res, $Val extends ScanResultModel>
    implements $ScanResultModelCopyWith<$Res> {
  _$ScanResultModelCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of ScanResultModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? kind = null,
    Object? status = null,
    Object? analyzedAt = null,
    Object? offline = null,
    Object? resultToken = freezed,
    Object? errorCode = freezed,
    Object? riskLevel = freezed,
    Object? riskScore = freezed,
    Object? confidence = freezed,
    Object? category = freezed,
    Object? summary = freezed,
    Object? findings = null,
    Object? recommendations = null,
    Object? limitations = null,
    Object? data = null,
    Object? sources = null,
    Object? ai = freezed,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as String,
            kind: null == kind
                ? _value.kind
                : kind // ignore: cast_nullable_to_non_nullable
                      as String,
            status: null == status
                ? _value.status
                : status // ignore: cast_nullable_to_non_nullable
                      as String,
            analyzedAt: null == analyzedAt
                ? _value.analyzedAt
                : analyzedAt // ignore: cast_nullable_to_non_nullable
                      as String,
            offline: null == offline
                ? _value.offline
                : offline // ignore: cast_nullable_to_non_nullable
                      as bool,
            resultToken: freezed == resultToken
                ? _value.resultToken
                : resultToken // ignore: cast_nullable_to_non_nullable
                      as String?,
            errorCode: freezed == errorCode
                ? _value.errorCode
                : errorCode // ignore: cast_nullable_to_non_nullable
                      as String?,
            riskLevel: freezed == riskLevel
                ? _value.riskLevel
                : riskLevel // ignore: cast_nullable_to_non_nullable
                      as String?,
            riskScore: freezed == riskScore
                ? _value.riskScore
                : riskScore // ignore: cast_nullable_to_non_nullable
                      as int?,
            confidence: freezed == confidence
                ? _value.confidence
                : confidence // ignore: cast_nullable_to_non_nullable
                      as String?,
            category: freezed == category
                ? _value.category
                : category // ignore: cast_nullable_to_non_nullable
                      as String?,
            summary: freezed == summary
                ? _value.summary
                : summary // ignore: cast_nullable_to_non_nullable
                      as Text2?,
            findings: null == findings
                ? _value.findings
                : findings // ignore: cast_nullable_to_non_nullable
                      as List<FindingItem>,
            recommendations: null == recommendations
                ? _value.recommendations
                : recommendations // ignore: cast_nullable_to_non_nullable
                      as List<Text2>,
            limitations: null == limitations
                ? _value.limitations
                : limitations // ignore: cast_nullable_to_non_nullable
                      as List<Text2>,
            data: null == data
                ? _value.data
                : data // ignore: cast_nullable_to_non_nullable
                      as Map<String, dynamic>,
            sources: null == sources
                ? _value.sources
                : sources // ignore: cast_nullable_to_non_nullable
                      as List<SourceItem>,
            ai: freezed == ai
                ? _value.ai
                : ai // ignore: cast_nullable_to_non_nullable
                      as AiInfo?,
          )
          as $Val,
    );
  }

  /// Create a copy of ScanResultModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $Text2CopyWith<$Res>? get summary {
    if (_value.summary == null) {
      return null;
    }

    return $Text2CopyWith<$Res>(_value.summary!, (value) {
      return _then(_value.copyWith(summary: value) as $Val);
    });
  }

  /// Create a copy of ScanResultModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $AiInfoCopyWith<$Res>? get ai {
    if (_value.ai == null) {
      return null;
    }

    return $AiInfoCopyWith<$Res>(_value.ai!, (value) {
      return _then(_value.copyWith(ai: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$ScanResultModelImplCopyWith<$Res>
    implements $ScanResultModelCopyWith<$Res> {
  factory _$$ScanResultModelImplCopyWith(
    _$ScanResultModelImpl value,
    $Res Function(_$ScanResultModelImpl) then,
  ) = __$$ScanResultModelImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String id,
    String kind,
    String status,
    @JsonKey(name: 'analyzed_at') String analyzedAt,
    bool offline,
    @JsonKey(name: 'result_token') String? resultToken,
    @JsonKey(name: 'error_code') String? errorCode,
    @JsonKey(name: 'risk_level') String? riskLevel,
    @JsonKey(name: 'risk_score') int? riskScore,
    String? confidence,
    String? category,
    Text2? summary,
    List<FindingItem> findings,
    List<Text2> recommendations,
    List<Text2> limitations,
    Map<String, dynamic> data,
    List<SourceItem> sources,
    AiInfo? ai,
  });

  @override
  $Text2CopyWith<$Res>? get summary;
  @override
  $AiInfoCopyWith<$Res>? get ai;
}

/// @nodoc
class __$$ScanResultModelImplCopyWithImpl<$Res>
    extends _$ScanResultModelCopyWithImpl<$Res, _$ScanResultModelImpl>
    implements _$$ScanResultModelImplCopyWith<$Res> {
  __$$ScanResultModelImplCopyWithImpl(
    _$ScanResultModelImpl _value,
    $Res Function(_$ScanResultModelImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of ScanResultModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? kind = null,
    Object? status = null,
    Object? analyzedAt = null,
    Object? offline = null,
    Object? resultToken = freezed,
    Object? errorCode = freezed,
    Object? riskLevel = freezed,
    Object? riskScore = freezed,
    Object? confidence = freezed,
    Object? category = freezed,
    Object? summary = freezed,
    Object? findings = null,
    Object? recommendations = null,
    Object? limitations = null,
    Object? data = null,
    Object? sources = null,
    Object? ai = freezed,
  }) {
    return _then(
      _$ScanResultModelImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as String,
        kind: null == kind
            ? _value.kind
            : kind // ignore: cast_nullable_to_non_nullable
                  as String,
        status: null == status
            ? _value.status
            : status // ignore: cast_nullable_to_non_nullable
                  as String,
        analyzedAt: null == analyzedAt
            ? _value.analyzedAt
            : analyzedAt // ignore: cast_nullable_to_non_nullable
                  as String,
        offline: null == offline
            ? _value.offline
            : offline // ignore: cast_nullable_to_non_nullable
                  as bool,
        resultToken: freezed == resultToken
            ? _value.resultToken
            : resultToken // ignore: cast_nullable_to_non_nullable
                  as String?,
        errorCode: freezed == errorCode
            ? _value.errorCode
            : errorCode // ignore: cast_nullable_to_non_nullable
                  as String?,
        riskLevel: freezed == riskLevel
            ? _value.riskLevel
            : riskLevel // ignore: cast_nullable_to_non_nullable
                  as String?,
        riskScore: freezed == riskScore
            ? _value.riskScore
            : riskScore // ignore: cast_nullable_to_non_nullable
                  as int?,
        confidence: freezed == confidence
            ? _value.confidence
            : confidence // ignore: cast_nullable_to_non_nullable
                  as String?,
        category: freezed == category
            ? _value.category
            : category // ignore: cast_nullable_to_non_nullable
                  as String?,
        summary: freezed == summary
            ? _value.summary
            : summary // ignore: cast_nullable_to_non_nullable
                  as Text2?,
        findings: null == findings
            ? _value._findings
            : findings // ignore: cast_nullable_to_non_nullable
                  as List<FindingItem>,
        recommendations: null == recommendations
            ? _value._recommendations
            : recommendations // ignore: cast_nullable_to_non_nullable
                  as List<Text2>,
        limitations: null == limitations
            ? _value._limitations
            : limitations // ignore: cast_nullable_to_non_nullable
                  as List<Text2>,
        data: null == data
            ? _value._data
            : data // ignore: cast_nullable_to_non_nullable
                  as Map<String, dynamic>,
        sources: null == sources
            ? _value._sources
            : sources // ignore: cast_nullable_to_non_nullable
                  as List<SourceItem>,
        ai: freezed == ai
            ? _value.ai
            : ai // ignore: cast_nullable_to_non_nullable
                  as AiInfo?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$ScanResultModelImpl implements _ScanResultModel {
  const _$ScanResultModelImpl({
    required this.id,
    required this.kind,
    required this.status,
    @JsonKey(name: 'analyzed_at') required this.analyzedAt,
    this.offline = false,
    @JsonKey(name: 'result_token') this.resultToken,
    @JsonKey(name: 'error_code') this.errorCode,
    @JsonKey(name: 'risk_level') this.riskLevel,
    @JsonKey(name: 'risk_score') this.riskScore,
    this.confidence,
    this.category,
    this.summary,
    final List<FindingItem> findings = const [],
    final List<Text2> recommendations = const [],
    final List<Text2> limitations = const [],
    final Map<String, dynamic> data = const {},
    final List<SourceItem> sources = const [],
    this.ai,
  }) : _findings = findings,
       _recommendations = recommendations,
       _limitations = limitations,
       _data = data,
       _sources = sources;

  factory _$ScanResultModelImpl.fromJson(Map<String, dynamic> json) =>
      _$$ScanResultModelImplFromJson(json);

  @override
  final String id;
  @override
  final String kind;
  @override
  final String status;
  @override
  @JsonKey(name: 'analyzed_at')
  final String analyzedAt;
  @override
  @JsonKey()
  final bool offline;
  @override
  @JsonKey(name: 'result_token')
  final String? resultToken;
  @override
  @JsonKey(name: 'error_code')
  final String? errorCode;
  @override
  @JsonKey(name: 'risk_level')
  final String? riskLevel;
  @override
  @JsonKey(name: 'risk_score')
  final int? riskScore;
  @override
  final String? confidence;
  @override
  final String? category;
  @override
  final Text2? summary;
  final List<FindingItem> _findings;
  @override
  @JsonKey()
  List<FindingItem> get findings {
    if (_findings is EqualUnmodifiableListView) return _findings;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_findings);
  }

  final List<Text2> _recommendations;
  @override
  @JsonKey()
  List<Text2> get recommendations {
    if (_recommendations is EqualUnmodifiableListView) return _recommendations;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_recommendations);
  }

  final List<Text2> _limitations;
  @override
  @JsonKey()
  List<Text2> get limitations {
    if (_limitations is EqualUnmodifiableListView) return _limitations;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_limitations);
  }

  final Map<String, dynamic> _data;
  @override
  @JsonKey()
  Map<String, dynamic> get data {
    if (_data is EqualUnmodifiableMapView) return _data;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_data);
  }

  final List<SourceItem> _sources;
  @override
  @JsonKey()
  List<SourceItem> get sources {
    if (_sources is EqualUnmodifiableListView) return _sources;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_sources);
  }

  @override
  final AiInfo? ai;

  @override
  String toString() {
    return 'ScanResultModel(id: $id, kind: $kind, status: $status, analyzedAt: $analyzedAt, offline: $offline, resultToken: $resultToken, errorCode: $errorCode, riskLevel: $riskLevel, riskScore: $riskScore, confidence: $confidence, category: $category, summary: $summary, findings: $findings, recommendations: $recommendations, limitations: $limitations, data: $data, sources: $sources, ai: $ai)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ScanResultModelImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.kind, kind) || other.kind == kind) &&
            (identical(other.status, status) || other.status == status) &&
            (identical(other.analyzedAt, analyzedAt) ||
                other.analyzedAt == analyzedAt) &&
            (identical(other.offline, offline) || other.offline == offline) &&
            (identical(other.resultToken, resultToken) ||
                other.resultToken == resultToken) &&
            (identical(other.errorCode, errorCode) ||
                other.errorCode == errorCode) &&
            (identical(other.riskLevel, riskLevel) ||
                other.riskLevel == riskLevel) &&
            (identical(other.riskScore, riskScore) ||
                other.riskScore == riskScore) &&
            (identical(other.confidence, confidence) ||
                other.confidence == confidence) &&
            (identical(other.category, category) ||
                other.category == category) &&
            (identical(other.summary, summary) || other.summary == summary) &&
            const DeepCollectionEquality().equals(other._findings, _findings) &&
            const DeepCollectionEquality().equals(
              other._recommendations,
              _recommendations,
            ) &&
            const DeepCollectionEquality().equals(
              other._limitations,
              _limitations,
            ) &&
            const DeepCollectionEquality().equals(other._data, _data) &&
            const DeepCollectionEquality().equals(other._sources, _sources) &&
            (identical(other.ai, ai) || other.ai == ai));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    id,
    kind,
    status,
    analyzedAt,
    offline,
    resultToken,
    errorCode,
    riskLevel,
    riskScore,
    confidence,
    category,
    summary,
    const DeepCollectionEquality().hash(_findings),
    const DeepCollectionEquality().hash(_recommendations),
    const DeepCollectionEquality().hash(_limitations),
    const DeepCollectionEquality().hash(_data),
    const DeepCollectionEquality().hash(_sources),
    ai,
  );

  /// Create a copy of ScanResultModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ScanResultModelImplCopyWith<_$ScanResultModelImpl> get copyWith =>
      __$$ScanResultModelImplCopyWithImpl<_$ScanResultModelImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$ScanResultModelImplToJson(this);
  }
}

abstract class _ScanResultModel implements ScanResultModel {
  const factory _ScanResultModel({
    required final String id,
    required final String kind,
    required final String status,
    @JsonKey(name: 'analyzed_at') required final String analyzedAt,
    final bool offline,
    @JsonKey(name: 'result_token') final String? resultToken,
    @JsonKey(name: 'error_code') final String? errorCode,
    @JsonKey(name: 'risk_level') final String? riskLevel,
    @JsonKey(name: 'risk_score') final int? riskScore,
    final String? confidence,
    final String? category,
    final Text2? summary,
    final List<FindingItem> findings,
    final List<Text2> recommendations,
    final List<Text2> limitations,
    final Map<String, dynamic> data,
    final List<SourceItem> sources,
    final AiInfo? ai,
  }) = _$ScanResultModelImpl;

  factory _ScanResultModel.fromJson(Map<String, dynamic> json) =
      _$ScanResultModelImpl.fromJson;

  @override
  String get id;
  @override
  String get kind;
  @override
  String get status;
  @override
  @JsonKey(name: 'analyzed_at')
  String get analyzedAt;
  @override
  bool get offline;
  @override
  @JsonKey(name: 'result_token')
  String? get resultToken;
  @override
  @JsonKey(name: 'error_code')
  String? get errorCode;
  @override
  @JsonKey(name: 'risk_level')
  String? get riskLevel;
  @override
  @JsonKey(name: 'risk_score')
  int? get riskScore;
  @override
  String? get confidence;
  @override
  String? get category;
  @override
  Text2? get summary;
  @override
  List<FindingItem> get findings;
  @override
  List<Text2> get recommendations;
  @override
  List<Text2> get limitations;
  @override
  Map<String, dynamic> get data;
  @override
  List<SourceItem> get sources;
  @override
  AiInfo? get ai;

  /// Create a copy of ScanResultModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ScanResultModelImplCopyWith<_$ScanResultModelImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

UserProfile _$UserProfileFromJson(Map<String, dynamic> json) {
  return _UserProfile.fromJson(json);
}

/// @nodoc
mixin _$UserProfile {
  String get id => throw _privateConstructorUsedError;
  String get email => throw _privateConstructorUsedError;
  @JsonKey(name: 'display_name')
  String get displayName => throw _privateConstructorUsedError;
  String get locale => throw _privateConstructorUsedError;
  int get xp => throw _privateConstructorUsedError;
  @JsonKey(name: 'mfa_enabled')
  bool get mfaEnabled => throw _privateConstructorUsedError;
  @JsonKey(name: 'has_password')
  bool get hasPassword => throw _privateConstructorUsedError;
  List<String> get roles => throw _privateConstructorUsedError;
  List<String> get permissions => throw _privateConstructorUsedError;
  @JsonKey(name: 'created_at')
  String get createdAt => throw _privateConstructorUsedError;

  /// Serializes this UserProfile to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserProfile
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserProfileCopyWith<UserProfile> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserProfileCopyWith<$Res> {
  factory $UserProfileCopyWith(
    UserProfile value,
    $Res Function(UserProfile) then,
  ) = _$UserProfileCopyWithImpl<$Res, UserProfile>;
  @useResult
  $Res call({
    String id,
    String email,
    @JsonKey(name: 'display_name') String displayName,
    String locale,
    int xp,
    @JsonKey(name: 'mfa_enabled') bool mfaEnabled,
    @JsonKey(name: 'has_password') bool hasPassword,
    List<String> roles,
    List<String> permissions,
    @JsonKey(name: 'created_at') String createdAt,
  });
}

/// @nodoc
class _$UserProfileCopyWithImpl<$Res, $Val extends UserProfile>
    implements $UserProfileCopyWith<$Res> {
  _$UserProfileCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserProfile
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? email = null,
    Object? displayName = null,
    Object? locale = null,
    Object? xp = null,
    Object? mfaEnabled = null,
    Object? hasPassword = null,
    Object? roles = null,
    Object? permissions = null,
    Object? createdAt = null,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as String,
            email: null == email
                ? _value.email
                : email // ignore: cast_nullable_to_non_nullable
                      as String,
            displayName: null == displayName
                ? _value.displayName
                : displayName // ignore: cast_nullable_to_non_nullable
                      as String,
            locale: null == locale
                ? _value.locale
                : locale // ignore: cast_nullable_to_non_nullable
                      as String,
            xp: null == xp
                ? _value.xp
                : xp // ignore: cast_nullable_to_non_nullable
                      as int,
            mfaEnabled: null == mfaEnabled
                ? _value.mfaEnabled
                : mfaEnabled // ignore: cast_nullable_to_non_nullable
                      as bool,
            hasPassword: null == hasPassword
                ? _value.hasPassword
                : hasPassword // ignore: cast_nullable_to_non_nullable
                      as bool,
            roles: null == roles
                ? _value.roles
                : roles // ignore: cast_nullable_to_non_nullable
                      as List<String>,
            permissions: null == permissions
                ? _value.permissions
                : permissions // ignore: cast_nullable_to_non_nullable
                      as List<String>,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$UserProfileImplCopyWith<$Res>
    implements $UserProfileCopyWith<$Res> {
  factory _$$UserProfileImplCopyWith(
    _$UserProfileImpl value,
    $Res Function(_$UserProfileImpl) then,
  ) = __$$UserProfileImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String id,
    String email,
    @JsonKey(name: 'display_name') String displayName,
    String locale,
    int xp,
    @JsonKey(name: 'mfa_enabled') bool mfaEnabled,
    @JsonKey(name: 'has_password') bool hasPassword,
    List<String> roles,
    List<String> permissions,
    @JsonKey(name: 'created_at') String createdAt,
  });
}

/// @nodoc
class __$$UserProfileImplCopyWithImpl<$Res>
    extends _$UserProfileCopyWithImpl<$Res, _$UserProfileImpl>
    implements _$$UserProfileImplCopyWith<$Res> {
  __$$UserProfileImplCopyWithImpl(
    _$UserProfileImpl _value,
    $Res Function(_$UserProfileImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserProfile
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? email = null,
    Object? displayName = null,
    Object? locale = null,
    Object? xp = null,
    Object? mfaEnabled = null,
    Object? hasPassword = null,
    Object? roles = null,
    Object? permissions = null,
    Object? createdAt = null,
  }) {
    return _then(
      _$UserProfileImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as String,
        email: null == email
            ? _value.email
            : email // ignore: cast_nullable_to_non_nullable
                  as String,
        displayName: null == displayName
            ? _value.displayName
            : displayName // ignore: cast_nullable_to_non_nullable
                  as String,
        locale: null == locale
            ? _value.locale
            : locale // ignore: cast_nullable_to_non_nullable
                  as String,
        xp: null == xp
            ? _value.xp
            : xp // ignore: cast_nullable_to_non_nullable
                  as int,
        mfaEnabled: null == mfaEnabled
            ? _value.mfaEnabled
            : mfaEnabled // ignore: cast_nullable_to_non_nullable
                  as bool,
        hasPassword: null == hasPassword
            ? _value.hasPassword
            : hasPassword // ignore: cast_nullable_to_non_nullable
                  as bool,
        roles: null == roles
            ? _value._roles
            : roles // ignore: cast_nullable_to_non_nullable
                  as List<String>,
        permissions: null == permissions
            ? _value._permissions
            : permissions // ignore: cast_nullable_to_non_nullable
                  as List<String>,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserProfileImpl implements _UserProfile {
  const _$UserProfileImpl({
    required this.id,
    required this.email,
    @JsonKey(name: 'display_name') this.displayName = '',
    this.locale = 'km',
    this.xp = 0,
    @JsonKey(name: 'mfa_enabled') this.mfaEnabled = false,
    @JsonKey(name: 'has_password') this.hasPassword = true,
    final List<String> roles = const [],
    final List<String> permissions = const [],
    @JsonKey(name: 'created_at') required this.createdAt,
  }) : _roles = roles,
       _permissions = permissions;

  factory _$UserProfileImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserProfileImplFromJson(json);

  @override
  final String id;
  @override
  final String email;
  @override
  @JsonKey(name: 'display_name')
  final String displayName;
  @override
  @JsonKey()
  final String locale;
  @override
  @JsonKey()
  final int xp;
  @override
  @JsonKey(name: 'mfa_enabled')
  final bool mfaEnabled;
  @override
  @JsonKey(name: 'has_password')
  final bool hasPassword;
  final List<String> _roles;
  @override
  @JsonKey()
  List<String> get roles {
    if (_roles is EqualUnmodifiableListView) return _roles;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_roles);
  }

  final List<String> _permissions;
  @override
  @JsonKey()
  List<String> get permissions {
    if (_permissions is EqualUnmodifiableListView) return _permissions;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_permissions);
  }

  @override
  @JsonKey(name: 'created_at')
  final String createdAt;

  @override
  String toString() {
    return 'UserProfile(id: $id, email: $email, displayName: $displayName, locale: $locale, xp: $xp, mfaEnabled: $mfaEnabled, hasPassword: $hasPassword, roles: $roles, permissions: $permissions, createdAt: $createdAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserProfileImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.email, email) || other.email == email) &&
            (identical(other.displayName, displayName) ||
                other.displayName == displayName) &&
            (identical(other.locale, locale) || other.locale == locale) &&
            (identical(other.xp, xp) || other.xp == xp) &&
            (identical(other.mfaEnabled, mfaEnabled) ||
                other.mfaEnabled == mfaEnabled) &&
            (identical(other.hasPassword, hasPassword) ||
                other.hasPassword == hasPassword) &&
            const DeepCollectionEquality().equals(other._roles, _roles) &&
            const DeepCollectionEquality().equals(
              other._permissions,
              _permissions,
            ) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    id,
    email,
    displayName,
    locale,
    xp,
    mfaEnabled,
    hasPassword,
    const DeepCollectionEquality().hash(_roles),
    const DeepCollectionEquality().hash(_permissions),
    createdAt,
  );

  /// Create a copy of UserProfile
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserProfileImplCopyWith<_$UserProfileImpl> get copyWith =>
      __$$UserProfileImplCopyWithImpl<_$UserProfileImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$UserProfileImplToJson(this);
  }
}

abstract class _UserProfile implements UserProfile {
  const factory _UserProfile({
    required final String id,
    required final String email,
    @JsonKey(name: 'display_name') final String displayName,
    final String locale,
    final int xp,
    @JsonKey(name: 'mfa_enabled') final bool mfaEnabled,
    @JsonKey(name: 'has_password') final bool hasPassword,
    final List<String> roles,
    final List<String> permissions,
    @JsonKey(name: 'created_at') required final String createdAt,
  }) = _$UserProfileImpl;

  factory _UserProfile.fromJson(Map<String, dynamic> json) =
      _$UserProfileImpl.fromJson;

  @override
  String get id;
  @override
  String get email;
  @override
  @JsonKey(name: 'display_name')
  String get displayName;
  @override
  String get locale;
  @override
  int get xp;
  @override
  @JsonKey(name: 'mfa_enabled')
  bool get mfaEnabled;
  @override
  @JsonKey(name: 'has_password')
  bool get hasPassword;
  @override
  List<String> get roles;
  @override
  List<String> get permissions;
  @override
  @JsonKey(name: 'created_at')
  String get createdAt;

  /// Create a copy of UserProfile
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserProfileImplCopyWith<_$UserProfileImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
