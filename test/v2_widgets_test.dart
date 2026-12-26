import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hey_loser/models/character.dart';
import 'package:hey_loser/widgets/cutscene_overlay.dart';
import 'package:hey_loser/widgets/racer_art.dart';

void main() {
  testWidgets('CharacterAvatar 는 v2 3D 실사 캐릭터 webp 에셋을 사용한다', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CharacterAvatar(character: RacerCharacter.all[2], size: 64, showEmoji: false),
          ),
        ),
      ),
    );
    final Iterable<Image> images = tester.widgetList<Image>(find.byType(Image));
    final bool usesV2Asset = images.any((Image i) {
      final ImageProvider<Object> p = i.image;
      return p is AssetImage && p.assetName == 'assets/v2/chars/sittungba.webp';
    });
    expect(usesV2Asset, isTrue);
  });

  testWidgets('CutsceneOverlay 는 영상 플러그인이 없는 환경에서도 크래시 없이 fallback 후 onDone 을 호출한다',
      (WidgetTester tester) async {
    bool done = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CutsceneOverlay(
            character: RacerCharacter.all[0],
            nickname: '테스터',
            skillTitle: '펄럭펄럭 비행!',
            maxSeconds: 1.0,
            onDone: () => done = true,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('펄럭펄럭 비행!'), findsWidgets);
    expect(find.text('건너뛰기'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(done, isTrue);
  });
}
