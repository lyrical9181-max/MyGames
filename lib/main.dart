import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/welcome_screen.dart';
import 'services/invite_service.dart';
import 'services/media_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  // 딥링크(heyloser://room?id=XXXX) 초기 링크/실행 중 링크 수신 준비
  InviteService.instance.initialize();
  // v2.0 중계 음성 플레이어 초기화 (실패해도 앱 시작에는 영향 없음)
  HeyLoserMedia.init();
  runApp(const HeyLoserApp());
}

class HeyLoserApp extends StatelessWidget {
  const HeyLoserApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '헤이루저',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const WelcomeScreen(),
    );
  }
}
