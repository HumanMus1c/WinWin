import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:winwin/common/widgets/level_badge.dart';
import 'package:winwin/common/widgets/user_info_card.dart';
import 'package:winwin/http/member.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/ui/adaptive/adaptive.dart';

import '../support/app_test_host.dart';

UserInfoCard _framedCard() {
  return UserInfoCard(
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
    framed: true,
    extraStatsAfterFans: [
      UserInfoStat(
        overrideKey: 'profile.coins',
        title: '硬币数',
        label: '硬币',
        count: 88,
        icon: AppIcons.coin(),
      ),
    ],
  );
}

Widget _host(double contentWidth) {
  return appTestHost(
    Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: contentWidth,
        child: AdaptiveContainer(child: _framedCard()),
      ),
    ),
  );
}

void main() {
  group('我的页主卡（framed）：经验条与四统计块自适应', () {
    testWidgets('内容宽 1152（窗口 1280）→ 统计块并排嵌入经验条右侧', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_host(1152));
      await tester.pump();

      expect(tester.takeException(), isNull);
      final expRect = tester.getRect(find.byType(LevelExpBar));
      final following = tester.getRect(find.text('关注'));
      final fans = tester.getRect(find.text('粉丝'));
      final coins = tester.getRect(find.text('硬币'));
      final likes = tester.getRect(find.text('获赞'));

      // 经验条被压缩到左侧约 32%
      expect(expRect.width, lessThan(1152 * 0.4));
      // 四统计块全部位于经验条右侧，且横向依次排列
      expect(following.left > expRect.right, isTrue);
      expect(fans.left > following.left, isTrue);
      expect(coins.left > fans.left, isTrue);
      expect(likes.left > coins.left, isTrue);
      // 同一行：统计块垂直中心落在经验条高度范围内
      final statsCenterY = (following.top + following.bottom) / 2;
      expect(
        statsCenterY > expRect.top && statsCenterY < expRect.bottom,
        isTrue,
      );
    });

    testWidgets('统计项美术对齐设计稿 v5：图标 20、数字 17 粗体、标签 11', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_host(1152));
      await tester.pump();

      final AppIcon followIcon = tester
          .widgetList<AppIcon>(find.byType(AppIcon))
          .firstWhere((AppIcon w) => w.icon == AppIcons.follow());
      expect(followIcon.size, 20);

      final Text numberText = tester.widget<Text>(find.text('30'));
      expect(numberText.style?.fontSize, 17);
      expect(numberText.style?.fontWeight, FontWeight.w700);
      expect(numberText.style?.height, 1.15);

      final Text labelText = tester.widget<Text>(find.text('关注'));
      expect(labelText.style?.fontSize, 11);
      expect(labelText.style?.height, 1.3);
    });

    testWidgets('内容宽 772（窗口 900）→ 经验条通栏在上、统计块在下', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_host(772));
      await tester.pump();

      expect(tester.takeException(), isNull);
      final expRect = tester.getRect(find.byType(LevelExpBar));
      final following = tester.getRect(find.text('关注'));
      final likes = tester.getRect(find.text('获赞'));

      expect(expRect.width, moreOrLessEquals(772 - 40, epsilon: 1));
      expect(following.top >= expRect.bottom, isTrue);
      expect(following.left < likes.left, isTrue);
    });
  });
}
