// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'scan_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$Text2Impl _$$Text2ImplFromJson(Map<String, dynamic> json) =>
    _$Text2Impl(en: json['en'] as String, km: json['km'] as String);

Map<String, dynamic> _$$Text2ImplToJson(_$Text2Impl instance) =>
    <String, dynamic>{'en': instance.en, 'km': instance.km};

_$FindingItemImpl _$$FindingItemImplFromJson(Map<String, dynamic> json) =>
    _$FindingItemImpl(
      code: json['code'] as String,
      weight: (json['weight'] as num).toInt(),
      title: Text2.fromJson(json['title'] as Map<String, dynamic>),
      detail: Text2.fromJson(json['detail'] as Map<String, dynamic>),
      evidence: json['evidence'] as String?,
    );

Map<String, dynamic> _$$FindingItemImplToJson(_$FindingItemImpl instance) =>
    <String, dynamic>{
      'code': instance.code,
      'weight': instance.weight,
      'title': instance.title,
      'detail': instance.detail,
      'evidence': instance.evidence,
    };

_$SourceItemImpl _$$SourceItemImplFromJson(Map<String, dynamic> json) =>
    _$SourceItemImpl(
      name: json['name'] as String,
      status: json['status'] as String,
      detail: json['detail'] as String? ?? '',
    );

Map<String, dynamic> _$$SourceItemImplToJson(_$SourceItemImpl instance) =>
    <String, dynamic>{
      'name': instance.name,
      'status': instance.status,
      'detail': instance.detail,
    };

_$AiInfoImpl _$$AiInfoImplFromJson(Map<String, dynamic> json) => _$AiInfoImpl(
  used: json['used'] as bool,
  provider: json['provider'] as String?,
  model: json['model'] as String?,
  explanation: json['explanation'] == null
      ? null
      : Text2.fromJson(json['explanation'] as Map<String, dynamic>),
);

Map<String, dynamic> _$$AiInfoImplToJson(_$AiInfoImpl instance) =>
    <String, dynamic>{
      'used': instance.used,
      'provider': instance.provider,
      'model': instance.model,
      'explanation': instance.explanation,
    };

_$ScanResultModelImpl _$$ScanResultModelImplFromJson(
  Map<String, dynamic> json,
) => _$ScanResultModelImpl(
  id: json['id'] as String,
  kind: json['kind'] as String,
  status: json['status'] as String,
  analyzedAt: json['analyzed_at'] as String,
  offline: json['offline'] as bool? ?? false,
  resultToken: json['result_token'] as String?,
  errorCode: json['error_code'] as String?,
  riskLevel: json['risk_level'] as String?,
  riskScore: (json['risk_score'] as num?)?.toInt(),
  confidence: json['confidence'] as String?,
  category: json['category'] as String?,
  summary: json['summary'] == null
      ? null
      : Text2.fromJson(json['summary'] as Map<String, dynamic>),
  findings:
      (json['findings'] as List<dynamic>?)
          ?.map((e) => FindingItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  recommendations:
      (json['recommendations'] as List<dynamic>?)
          ?.map((e) => Text2.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  limitations:
      (json['limitations'] as List<dynamic>?)
          ?.map((e) => Text2.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  data: json['data'] as Map<String, dynamic>? ?? const {},
  sources:
      (json['sources'] as List<dynamic>?)
          ?.map((e) => SourceItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  ai: json['ai'] == null
      ? null
      : AiInfo.fromJson(json['ai'] as Map<String, dynamic>),
);

Map<String, dynamic> _$$ScanResultModelImplToJson(
  _$ScanResultModelImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'kind': instance.kind,
  'status': instance.status,
  'analyzed_at': instance.analyzedAt,
  'offline': instance.offline,
  'result_token': instance.resultToken,
  'error_code': instance.errorCode,
  'risk_level': instance.riskLevel,
  'risk_score': instance.riskScore,
  'confidence': instance.confidence,
  'category': instance.category,
  'summary': instance.summary,
  'findings': instance.findings,
  'recommendations': instance.recommendations,
  'limitations': instance.limitations,
  'data': instance.data,
  'sources': instance.sources,
  'ai': instance.ai,
};

_$UserProfileImpl _$$UserProfileImplFromJson(Map<String, dynamic> json) =>
    _$UserProfileImpl(
      id: json['id'] as String,
      email: json['email'] as String,
      displayName: json['display_name'] as String? ?? '',
      locale: json['locale'] as String? ?? 'km',
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      mfaEnabled: json['mfa_enabled'] as bool? ?? false,
      hasPassword: json['has_password'] as bool? ?? true,
      roles:
          (json['roles'] as List<dynamic>?)?.map((e) => e as String).toList() ??
          const [],
      permissions:
          (json['permissions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      createdAt: json['created_at'] as String,
    );

Map<String, dynamic> _$$UserProfileImplToJson(_$UserProfileImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'email': instance.email,
      'display_name': instance.displayName,
      'locale': instance.locale,
      'xp': instance.xp,
      'mfa_enabled': instance.mfaEnabled,
      'has_password': instance.hasPassword,
      'roles': instance.roles,
      'permissions': instance.permissions,
      'created_at': instance.createdAt,
    };
