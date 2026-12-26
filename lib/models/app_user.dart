import 'package:flutter/material.dart';

/// 로그인한 사용자 프로필 (카카오 로그인 / 데모 로그인 공통 모델)
class AppUser {
  final String id;
  final String nickname;
  final String avatarEmoji;
  final int avatarColorValue; // 0xAARRGGBB
  final String provider; // 'demo-kakao' | 'kakao'

  const AppUser({
    required this.id,
    required this.nickname,
    required this.avatarEmoji,
    required this.avatarColorValue,
    required this.provider,
  });

  Color get avatarColor => Color(avatarColorValue);

  AppUser copyWith({
    String? nickname,
    String? avatarEmoji,
    int? avatarColorValue,
    String? provider,
  }) {
    return AppUser(
      id: id,
      nickname: nickname ?? this.nickname,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      avatarColorValue: avatarColorValue ?? this.avatarColorValue,
      provider: provider ?? this.provider,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'nickname': nickname,
        'avatarEmoji': avatarEmoji,
        'avatarColorValue': avatarColorValue,
        'provider': provider,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String? ?? 'user',
      nickname: json['nickname'] as String? ?? '플레이어',
      avatarEmoji: json['avatarEmoji'] as String? ?? '🏇',
      avatarColorValue: (json['avatarColorValue'] as num?)?.toInt() ?? 0xFFFEE500,
      provider: json['provider'] as String? ?? 'demo-kakao',
    );
  }
}
