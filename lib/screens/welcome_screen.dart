import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/character.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/racer_art.dart';
import 'home_screen.dart';

/// 온보딩 / 로그인 화면 — "카카오로 3초 만에 시작하기" 메인 CTA
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // 이미 로그인된 상태로 돌아왔다면 바로 홈으로
    if (AuthServiceFactory.instance.isSignedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        );
      });
    }
  }

  Future<void> _startWithKakao() async {
    if (_loading) return;
    setState(() => _loading = true);
    HapticFeedback.mediumImpact();
    try {
      await AuthServiceFactory.instance.signInWithKakao();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('로그인에 실패했어요: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF43A047)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 8),
                  child: Column(
                    children: <Widget>[
                      const Text(
                        'HEY LOSER',
                        style: TextStyle(
                          fontFamily: 'BarlowCondensed',
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                          letterSpacing: 5,
                          color: AppColors.gold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        '헤이루저',
                        style: TextStyle(
                          fontFamily: 'Jua',
                          fontSize: 64,
                          height: 1.05,
                          color: Colors.white,
                          shadows: <Shadow>[
                            Shadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 5)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.22),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const Text(
                          '8인 캐릭터 경마 파티 게임 · 꼴찌가 커피 쏜다 ☕',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontFamily: 'Jua', fontSize: 15, color: Colors.white),
                        ),
                      ),
                      const SizedBox(height: 22),
                      // 8인 캐릭터 미리보기
                      SizedBox(
                        height: 66,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          itemCount: RacerCharacter.all.length,
                          separatorBuilder: (BuildContext _, int __) => const SizedBox(width: 8),
                          itemBuilder: (BuildContext _, int i) {
                            final RacerCharacter c = RacerCharacter.all[i];
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                CharacterAvatar(character: c, size: 48, showEmoji: false),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: const <Widget>[
                          _FeatureChip(text: '🎲 확률 발동 필살기'),
                          _FeatureChip(text: '🏁 실시간 순위 보드'),
                          _FeatureChip(text: '👑 1등 왕관 · HEY LOSER! 도장'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // ── 하단 로그인 카드 ──
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + MediaQuery.of(context).padding.bottom * 0.4),
                decoration: const BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Text(
                      '친구들과 바로 달려볼까요?',
                      style: TextStyle(fontFamily: 'Jua', fontSize: 18, color: AppColors.inkSoft),
                    ),
                    const SizedBox(height: 10),
                    // ★ 카카오 옐로(#FEE500) + 검정 텍스트(#191919)
                    Material(
                      color: AppColors.kakaoYellow,
                      borderRadius: BorderRadius.circular(18),
                      elevation: 0,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: _loading ? null : _startWithKakao,
                        child: Container(
                          height: 60,
                          alignment: Alignment.center,
                          child: _loading
                              ? const SizedBox(
                                  width: 26,
                                  height: 26,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: AppColors.kakaoInk,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: const <Widget>[
                                    _KakaoBubbleMark(),
                                    SizedBox(width: 10),
                                    Text(
                                      '카카오로 3초 만에 시작하기',
                                      style: TextStyle(
                                        fontFamily: 'Jua',
                                        fontSize: 20,
                                        color: AppColors.kakaoInk,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '데모 모드: 카카오 앱 키 없이도 닉네임·아바타가 자동 발급돼요 (언제든 수정 가능)',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'Jua', fontSize: 11.5, color: AppColors.inkSoft, height: 1.3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final String text;
  const _FeatureChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(text, style: const TextStyle(fontFamily: 'Jua', fontSize: 12, color: Colors.white)),
    );
  }
}

/// 카카오톡 말풍선 마크 (노란 버튼 위 검정 말풍선)
class _KakaoBubbleMark extends StatelessWidget {
  const _KakaoBubbleMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.kakaoInk,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text(
        'TALK',
        style: TextStyle(
          fontFamily: 'BarlowCondensed',
          fontWeight: FontWeight.w700,
          fontSize: 12,
          letterSpacing: 0.5,
          color: AppColors.kakaoYellow,
          height: 1.0,
        ),
      ),
    );
  }
}
