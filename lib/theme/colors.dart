import 'package:flutter/widgets.dart';

// 应用级品牌色与演示封面渐变。
//
// 主题角色色（HyperOS 调色板）已迁入 `TeakPalette`；
// 数据语义色见 `AppDataColors`；绝对色（黑/白/透明度）见 `AppColors`。

// ── Bilibili Brand ──
const Color biliPink = Color(0xFFFA7298);

/// B 站播放器品牌蓝（进度条滑块 / 倍速高亮），对标 BiliPai 播放控件主色。
const Color biliBlue = Color(0xFF00AEEC);

// ── Cover Placeholder Gradients ──
class GradientPair {
  final Color start;
  final Color end;
  const GradientPair(this.start, this.end);
}

const List<GradientPair> coverGradients = [
  GradientPair(Color(0xFF6C5CE7), Color(0xFFA36EE8)),
  GradientPair(Color(0xFFE17055), Color(0xFFFDCB6E)),
  GradientPair(Color(0xFF00B894), Color(0xFF55EFC4)),
  GradientPair(Color(0xFF0984E3), Color(0xFF74B9FF)),
  GradientPair(Color(0xFFE84393), Color(0xFFFD79A8)),
  GradientPair(Color(0xFFFAB1A0), Color(0xFFE17055)),
  GradientPair(Color(0xFF2D3436), Color(0xFF636E72)),
  GradientPair(Color(0xFF00CEC9), Color(0xFF55EFC4)),
];
