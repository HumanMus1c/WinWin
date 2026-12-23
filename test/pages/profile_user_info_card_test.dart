import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:winwin/common/widgets/user_info_card.dart';
import 'package:winwin/http/member.dart';

import '../support/app_test_host.dart';

void main() {
  group('我的页用户信息卡片（复用用户空间卡片）', () {
    testWidgets('统计行顺序：关注 / 粉丝 / 硬币 / 获赞', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 500));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        appTestHost(
          UserInfoCard(
            mid: 12345,
            card: MemberCard(
              mid: 12345,
              name: 'WinWin',
              level: 6,
              fans: 120,
              following: 30,
              likes: MemberLikes(likeNum: 456),
              levelInfo: MemberLevelInfo(currentLevel: 6),
            ),
            cardInfo: MemberCardInfoData(
              currentLevel: 6,
              currentExp: 28800,
              nextExp: 28800,
              follower: 120,
              likeNum: 456,
            ),
            isOwner: true,
            extraStatsAfterFans: const [
              UserInfoStat(
                overrideKey: 'profile.coins',
                title: '硬币数',
                label: '硬币',
                count: 88,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('关注'), findsOneWidget);
      expect(find.text('粉丝'), findsOneWidget);
      expect(find.text('硬币'), findsOneWidget);
      expect(find.text('获赞'), findsOneWidget);

      final followingX = tester.getTopLeft(find.text('关注')).dx;
      final fansX = tester.getTopLeft(find.text('粉丝')).dx;
      final coinsX = tester.getTopLeft(find.text('硬币')).dx;
      final likesX = tester.getTopLeft(find.text('获赞')).dx;
      expect(followingX < fansX, isTrue, reason: '关注应在粉丝左侧');
      expect(fansX < coinsX, isTrue, reason: '硬币应位于粉丝右侧');
      expect(coinsX < likesX, isTrue, reason: '获赞应在硬币右侧');
    });

    test('我的页复用用户信息卡片并保留硬币（粉丝右侧）', () {
      final profile =
          File('lib/ui/profile/profile_page.dart').readAsStringSync();
      expect(profile.contains('UserInfoCard('), isTrue,
          reason: '我的页顶部应复用用户空间用户信息卡片');
      expect(profile.contains('extraStatsAfterFans'), isTrue);
      expect(profile.contains("overrideKey: 'profile.coins'"), isTrue);
      expect(profile.contains('_UserInfoSection'), isFalse,
          reason: '旧用户信息行应已移除');

      final space =
          File('lib/pages/member/member_space_page.dart').readAsStringSync();
      expect(space.contains('UserInfoCard('), isTrue,
          reason: '用户空间与我的页应共用同一用户信息卡片');
    });
  });
}
