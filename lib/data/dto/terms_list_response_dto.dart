import 'package:json_annotation/json_annotation.dart';

part 'terms_list_response_dto.g.dart';

@JsonSerializable(explicitToJson: true)
class TermsListResponseDto {
  final List<TermsItemDto>? terms;

  TermsListResponseDto({this.terms});

  factory TermsListResponseDto.fromJson(Map<String, dynamic> json) =>
      _$TermsListResponseDtoFromJson(json);
  Map<String, dynamic> toJson() => _$TermsListResponseDtoToJson(this);
}

@JsonSerializable()
class TermsItemDto {
  final int? id;
  final String? title;
  final bool? required;
  final String? contentPath;

  TermsItemDto({this.id, this.title, this.required, this.contentPath});

  factory TermsItemDto.fromJson(Map<String, dynamic> json) =>
      _$TermsItemDtoFromJson(json);
  Map<String, dynamic> toJson() => _$TermsItemDtoToJson(this);
}
