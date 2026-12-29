import 'package:freezed_annotation/freezed_annotation.dart';

part 'scan_models.freezed.dart';
part 'scan_models.g.dart';

@freezed
class Text2 with _$Text2 {
  const Text2._();

  const factory Text2({
    required String en,
    required String km,
  }) = _Text2;

  factory Text2.fromJson(Map<String, dynamic> json) => _$Text2FromJson(json);

  String pick(String locale) => locale == 'en' ? en : (km.isNotEmpty ? km : en);
}

@freezed
class FindingItem with _$FindingItem {
  const factory FindingItem({
    required String code,
    required int weight,
    required Text2 title,
    required Text2 detail,
    String? evidence,
  }) = _FindingItem;

  factory FindingItem.fromJson(Map<String, dynamic> json) =>
      _$FindingItemFromJson(json);
}

@freezed
class SourceItem with _$SourceItem {
  const factory SourceItem({
    required String name,
    required String status,
    @Default('') String detail,
  }) = _SourceItem;

  factory SourceItem.fromJson(Map<String, dynamic> json) =>
      _$SourceItemFromJson(json);
}

@freezed
class AiInfo with _$AiInfo {
  const factory AiInfo({
    required bool used,
    String? provider,
    String? model,
    Text2? explanation,
  }) = _AiInfo;

  factory AiInfo.fromJson(Map<String, dynamic> json) => _$AiInfoFromJson(json);
}

@freezed
class ScanResultModel with _$ScanResultModel {
  const factory ScanResultModel({
    required String id,
    required String kind,
    required String status,
    @JsonKey(name: 'analyzed_at') required String analyzedAt,
    @Default(false) bool offline,
    @JsonKey(name: 'result_token') String? resultToken,
    @JsonKey(name: 'error_code') String? errorCode,
    @JsonKey(name: 'risk_level') String? riskLevel,
    @JsonKey(name: 'risk_score') int? riskScore,
    String? confidence,
    String? category,
    Text2? summary,
    @Default([]) List<FindingItem> findings,
    @Default([]) List<Text2> recommendations,
    @Default([]) List<Text2> limitations,
    @Default({}) Map<String, dynamic> data,
    @Default([]) List<SourceItem> sources,
    AiInfo? ai,
  }) = _ScanResultModel;

  factory ScanResultModel.fromJson(Map<String, dynamic> json) =>
      _$ScanResultModelFromJson(json);
}

@freezed
class UserProfile with _$UserProfile {
  const factory UserProfile({
    required String id,
    required String email,
    @JsonKey(name: 'display_name') @Default('') String displayName,
    @Default('km') String locale,
    @Default(0) int xp,
    @JsonKey(name: 'mfa_enabled') @Default(false) bool mfaEnabled,
    @JsonKey(name: 'has_password') @Default(true) bool hasPassword,
    @Default([]) List<String> roles,
    @Default([]) List<String> permissions,
    @JsonKey(name: 'created_at') required String createdAt,
  }) = _UserProfile;

  factory UserProfile.fromJson(Map<String, dynamic> json) =>
      _$UserProfileFromJson(json);
}
