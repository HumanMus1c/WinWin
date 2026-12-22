import 'package:flutter/widgets.dart';

import 'package:winwin/core/storage/storage.dart';
import 'package:winwin/core/storage/storage_key.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/common/widgets/p_badge.dart';
import 'package:winwin/models/common/cdn_type.dart';
import 'package:winwin/pages/setting/models/settings_model.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_typography.dart';

/// 音视频设置项列表。
///
/// 移植自 PiliPlus 的 `videoSettings`，仅保留桌面端适用项。
/// 画质/音质等枚举项统一走 [SelectModel]（行末当前值 + 锚定玻璃下拉）。
List<SettingsModel> get videoSettings => [
      SwitchModel(
        title: '开启硬解',
        subtitle: '以较低功耗播放视频，若异常卡死请关闭',
        leading: AppIcon(AppIcons.hardwareAccel()),
        setKey: SettingBoxKey.enableHA,
        defaultVal: true,
      ),
      SwitchModel(
        title: '免登录1080P',
        subtitle: '免登录查看1080P视频',
        leading: AppIcon(AppIcons.p1080()),
        setKey: SettingBoxKey.p1080,
        defaultVal: true,
      ),
      SelectModel<int>(
        title: '默认画质',
        leading: AppIcon(AppIcons.videoSetting()),
        values: _videoQualityValues,
        value: Pref.defaultVideoQa,
        onChanged: (res) async {
          await GStorage.setting.put(SettingBoxKey.defaultVideoQa, res);
        },
      ),
      SelectModel<int>(
        title: '默认音质',
        leading: AppIcon(AppIcons.defaultAudioQuality()),
        values: _audioQualityValues,
        value: Pref.defaultAudioQa,
        onChanged: (res) async {
          await GStorage.setting.put(SettingBoxKey.defaultAudioQa, res);
        },
      ),
      SelectModel<String>(
        title: '音频响度均衡',
        leading: AppIcon(AppIcons.loudnessEqualizer()),
        // 功能尚未实现：整行置灰不可点击，标题右侧挂红色「尚未实现」角标。
        enabled: false,
        titleTrailing: const PBadge(
          text: '尚未实现',
          type: PBadgeType.error,
          backgroundColor: AppColors.red,
          textColor: AppColors.white,
          fontSize: AppFontSizes.labelMedium,
          padding: EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        ),
        values: const [
          ('0', '禁用'),
          ('2', '智能响度均衡 (loudnorm) - 推荐'),
          ('1', '动态压缩 (dynaudnorm)'),
        ],
        value: Pref.audioNormalization,
        onChanged: (res) {
          Pref.audioNormalization = res;
        },
      ),
      SelectModel<CDNService>(
        title: 'CDN 服务节点',
        subtitle: '如遇缓冲频繁请尝试切换',
        leading: AppIcon(AppIcons.cdnNode()),
        values: CDNService.values.map((i) => (i, i.desc)).toList(),
        value: Pref.defaultCDNService,
        onChanged: (res) {
          Pref.defaultCDNService = res;
        },
      ),
      SelectModel<String>(
        title: '硬件解码模式',
        leading: AppIcon(AppIcons.decodeMode()),
        values: const [
          ('auto', '自动选择'),
          ('d3d11va', 'D3D11 (Windows)'),
          ('dxva2', 'DXVA2'),
          ('no', '软解'),
        ],
        value: Pref.hardwareDecoding,
        onChanged: (res) async {
          await GStorage.setting.put(SettingBoxKey.hardwareDecoding, res);
        },
      ),
      // 「视频同步模式」：mdk 内核无 mpv 式 video-sync 语义（仅 avsync.* 属性），
      // 按 CVO「免假开关」决策暂不提供（设置项隐藏，存储键保留）。见批次3复盘。
      SliderModel(
        title: '缓冲大小',
        leading: AppIcon(AppIcons.bufferSize()),
        value: Pref.bufferSize,
        min: 1,
        max: 64,
        divisions: 63,
        suffix: ' MB',
        onChanged: (v) async {
          await GStorage.setting.put(SettingBoxKey.bufferSize, v);
        },
      ),
      SliderModel(
        title: '缓冲时长',
        leading: AppIcon(AppIcons.timer()),
        value: Pref.bufferSec,
        min: 4,
        max: 60,
        divisions: 56,
        suffix: ' 秒',
        onChanged: (v) async {
          await GStorage.setting.put(SettingBoxKey.bufferSec, v);
        },
      ),
      SwitchModel(
        title: '显示在线人数',
        leading: AppIcon(AppIcons.people()),
        setKey: SettingBoxKey.enableOnlineTotal,
        defaultVal: false,
      ),
    ];

// ── 画质/音质常量 ──

const List<(int, String)> _videoQualityValues = [
  (129, 'HDR Vivid'),
  (127, '8K 超高清'),
  (126, '杜比视界'),
  (125, 'HDR 真彩'),
  (120, '4K 超清'),
  (116, '1080P 高帧率'),
  (112, '1080P+ 高码率'),
  (100, '智能修复'),
  (80, '1080P 高清'),
  (74, '720P 高帧率'),
  (64, '720P 高清'),
  (48, '480P 清晰'),
  (32, '360P 流畅'),
  (16, '360P 流畅（低码率）'),
  (6, '240P 极速'),
];

const List<(int, String)> _audioQualityValues = [
  (30251, 'Hi-Res 无损'),
  (30255, 'ATMOS 全景声'),
  (30250, '杜比环绕声'),
  (30280, '高品质'),
  (30232, '128K'),
  (30216, '64K（低流量）'),
];
