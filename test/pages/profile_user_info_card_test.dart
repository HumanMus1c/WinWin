import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:winwin/common/widgets/user_info_card.dart';
import 'package:winwin/http/member.dart';
import 'package:winwin/theme/app_icons.dart';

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
            extraStatsAfterFans: [
              UserInfoStat(
                overrideKey: 'profile.coins',
                title: '硬币数',
                label: '硬币',
                count: 88,
                icon: AppIcons.coin(),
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

    test('四项统计图标均命中 B 站官方 BDC 图标美术', () {
      for (final (label, icon) in [
        ('获赞', AppIcons.like()),
        ('关注', AppIcons.follow()),
        ('粉丝', AppIcons.fans()),
        ('硬币', AppIcons.coin()),
      ]) {
        final vector = miuixVectorForGlyph(icon);
        expect(vector, isNotNull, reason: '$label 图标应命中官方矢量');
        expect(vector!.name.startsWith('bdc.'), isTrue,
            reason: '$label 图标应来自 BDC 官方图标层：${vector.name}');
      }
    });

    testWidgets('统计图标与数字 + 底端标签总高同等大小', (tester) async {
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
            extraStatsAfterFans: [
              UserInfoStat(
                overrideKey: 'profile.coins',
                title: '硬币数',
                label: '硬币',
                count: 88,
                icon: AppIcons.coin(),
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      for (final icon in [
        AppIcons.follow(),
        AppIcons.fans(),
        AppIcons.coin(),
        AppIcons.like(),
      ]) {
        expect(
          find.byWidgetPredicate((w) => w is AppIcon && w.icon == icon),
          findsOneWidget,
          reason: '四项统计各有一枚官方图标',
        );
      }

      final followingIcon = find.byWidgetPredicate(
        (w) => w is AppIcon && w.icon == AppIcons.follow(),
      );
      final followingIconSize = tester.getSize(followingIcon);
      final numberHeight = tester.getSize(find.text('30')).height;
      final labelHeight = tester.getSize(find.text('关注')).height;
      expect(
        followingIconSize.height,
        moreOrLessEquals(numberHeight + labelHeight, epsilon: 0.01),
        reason: '图标高度应等于数字 + 底端文本总高',
      );
      expect(
        followingIconSize.width,
        moreOrLessEquals(followingIconSize.height, epsilon: 0.01),
        reason: '图标应为正方形',
      );
    });

    test('详细卡片接口解析简介与空间标签（IP属地/学校信息）', () {
      final info = MemberCardInfoData.fromJson({
        'card': {
          'sign': '所有音乐已上传至播客电台',
          'space_tag': [
            {'title': 'IP属地：新疆'},
            {'title': '添加学校信息'},
          ],
        },
        'like_num': 11000,
      });
      expect(info.sign, '所有音乐已上传至播客电台');
      expect(
        info.spaceTags.map((e) => e.title).toList(),
        ['IP属地：新疆', '添加学校信息'],
      );

      final web = MemberSpaceData.fromWebCard({
        'card': {
          'mid': 22296019,
          'sign': '所有音乐已上传至播客电台',
          'space_tag': [
            {'title': 'IP属地：新疆'},
            {'title': '添加学校信息'},
          ],
        },
      });
      expect(web.card?.sign, '所有音乐已上传至播客电台');
      expect(
        web.card?.spaceTags.map((e) => e.title).toList(),
        ['IP属地：新疆', '添加学校信息'],
      );
    });

    test('我的页将详细卡片简介与空间标签映射进用户信息卡片', () {
      final profile =
          File('lib/ui/profile/profile_page.dart').readAsStringSync();
      expect(profile.contains('sign: _cardInfo?.sign'), isTrue);
      expect(profile.contains('spaceTags: _cardInfo?.spaceTags'), isTrue);
    });

    test('我的页并行拉取 APP 空间卡片补齐 IP属地与学校标签', () {
      final profile =
          File('lib/ui/profile/profile_page.dart').readAsStringSync();
      expect(profile.contains('MemberHttp.space(mid: mid)'), isTrue,
          reason: 'Web 卡片接口不返回 space_tag，需从 APP 空间卡片补齐');
      expect(profile.contains('spaceCard?.spaceTags'), isTrue);
    });

    testWidgets('我的页 framed 卡渲染简介、UID、IP属地与学校信息', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        appTestHost(
          UserInfoCard(
            mid: 22296019,
            card: MemberCard(
              mid: 22296019,
              name: 'CyberHuman',
              sign: '所有音乐已上传至播客电台',
              spaceTags: [
                MemberSpaceTag(title: 'IP属地：新疆'),
                MemberSpaceTag(title: '添加学校信息'),
              ],
              level: 6,
              fans: 240,
              following: 1132,
              likes: MemberLikes(likeNum: 11000),
              levelInfo: MemberLevelInfo(currentLevel: 6),
            ),
            cardInfo: MemberCardInfoData(
              currentLevel: 6,
              currentExp: 28800,
              nextExp: 28800,
              follower: 240,
              likeNum: 11000,
            ),
            isOwner: true,
            framed: true,
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('所有音乐已上传至播客电台'), findsOneWidget);
      expect(find.text('UID: 22296019'), findsOneWidget);
      expect(find.text('IP属地：新疆'), findsOneWidget);
      expect(find.text('添加学校信息'), findsOneWidget);
    });
  });
}
