import 'dart:async';
import 'dart:math' as math;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:teak_ui/teak_ui.dart';

import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/models/common/country_code.dart';
import 'package:winwin/core/account/account.dart';
import 'package:winwin/core/account/account_service.dart';
import 'package:winwin/core/account/accounts.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/login.dart';
import 'package:winwin/models/common/account_type.dart';
import 'package:winwin/pages/login/geetest_webview_dialog.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tab_view.dart' show kAppTabBreakpoint;
import 'package:winwin/ui/components/app_tooltip.dart';
import 'package:winwin/theme/app_typography.dart';

/// 登录页（移植自 PiliPlus `lib/pages/login/`）。
///
/// 与 PiliPlus 登录途径一致，提供 4 种登录方式：
///   1. 密码登录（含 RSA 加密 stub + 极验风控）
///   2. 短信验证码登录（含极验风控）
///   3. 扫码登录（TV 端二维码，扫码失败自动刷新 + 手动刷新按钮）
///   4. Cookie 登录
///
/// 不引入 GetX / flutter_smart_dialog / pretty_qr_code：
///   - 用 [Navigator] 替代 GetX 路由
///   - 用 [SnackBar] 替代 SmartDialog.showToast
///   - QR 用在线图片服务渲染
///
/// 极验验证码通过 [GeetestWebviewDialog]（flutter_inappwebview）实现，
/// 密码登录与短信发送遇到风控（code=-105 / recaptcha_url）会弹出滑块验证，
/// 验证通过后递归重试原请求（与 PiliPlus `getCaptcha + 回调` 模式一致）。
///
/// 已知限制（与 PiliPlus 对齐时的 stub）：
///   - RSA 密码加密未实现（需引入 `encrypt` 包），密码以 salt+plaintext 发送
///   - 密码登录返回 status==2（需安全中心手机号验证）的完整流程未实现
/// 登录页双形态入口：
/// - 宽屏（≥ [kAppTabBreakpoint]）：非全屏覆盖页的居中弹窗；
/// - 窄屏：全屏覆盖页（fullscreenDialog，页面转场 + 壳层返回键）。
Future<void> showLoginPage(BuildContext context) async {
  final bool wide = MediaQuery.sizeOf(context).width >= kAppTabBreakpoint;
  if (wide) {
    await showAppDialog<void>(
      context: context,
      builder: (_) => const _LoginDialogPage(),
    );
    return;
  }
  await Navigator.of(context).push(
    AppRoute<void>(
      builder: (_) => const LoginPage(),
      fullscreenDialog: true,
    ),
  );
}

/// 登录页（窄屏全屏形态）。
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) => const AppScaffold(body: _LoginContent());
}

/// 登录弹窗形态（宽屏）：居中浮层卡片，内容与全屏页同构。
class _LoginDialogPage extends StatelessWidget {
  const _LoginDialogPage();

  /// 卡片尺寸上限（小窗按可用空间收缩，内容自身滚动）。
  static const double _maxWidth = 460;
  static const double _maxHeight = 620;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final Size screen = MediaQuery.sizeOf(context);
    final double width = math.min(_maxWidth, screen.width - 48);
    final double height = math.min(_maxHeight, screen.height - 64);
    // HyperOS 4 弹窗面：超椭圆大圆角 + 页面同源容器面 + 投影。
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(28),
    );
    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: Center(
        child: SizedBox(
          key: const Key('login-dialog-card'),
          width: width,
          height: height,
          child: PhysicalShape(
            clipper: ShapeBorderClipper(shape: shape),
            color: cs.surfaceContainer,
            shadowColor: cs.scrim,
            elevation: 24,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                // 标题行：登录 + 关闭（弹窗形态无壳层返回键，自备关闭入口）。
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '登录',
                          style: tokens.ink.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TeakIconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: AppTooltip(
                          message: '关闭',
                          child: AppIcon(AppIcons.clear(), size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
                const Expanded(child: _LoginContent()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 登录内容（双形态共用）：分段切换 + 懒加载 tab 内容。
class _LoginContent extends StatefulWidget {
  const _LoginContent();

  @override
  State<_LoginContent> createState() => _LoginContentState();
}

class _LoginContentState extends State<_LoginContent> {
  /// 当前选中的登录方式索引。
  int _currentTab = 0;

  /// 已访问过的 tab 集合（用于懒初始化 + 状态保留）。
  /// QR tab 在首次访问前不会开始轮询，与原 TabBarView 行为一致。
  final Set<int> _visited = {0};

  void _toast(String msg) {
    if (!mounted) return;
    showToast(context, msg, duration: const Duration(seconds: 2));
  }

  /// 登录成功后统一处理：写入账号 → 激活 buvid → 拉取用户信息 → 关闭页面。
  ///
  /// 注意：onLoginMain() 现在由 Accounts.set() 内部调用（移植自 PiliPlus），
  /// 不需要在此处单独调用。Accounts.set() 会先激活 buvid3，再调 onLoginMain()。
  Future<void> _setAccount(
    Map<String, dynamic> tokenInfo,
    List cookieInfo,
  ) async {
    try {
      final account = LoginAccount(
        BiliCookieJarHelper.fromList(cookieInfo),
        tokenInfo['access_token'] as String?,
        tokenInfo['refresh_token'] as String?,
        {AccountType.main},
      );
      await account.onChange();
      // Accounts.set 会依次执行：保存 → 激活 buvid → onLoginMain（拉取用户信息）
      await Accounts.set(AccountType.main, account);
      _toast('登录成功');
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _toast('登录成功但设置账号失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── 风格自适应分段控件：切换 4 种登录方式 ──
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Style.lg,
            Style.sm,
            Style.lg,
            Style.md,
          ),
          child: AppSegmentedControl<int>(
            segments: const [
              (0, '密码'),
              (1, '短信'),
              (2, '扫码'),
              (3, 'Cookie'),
            ],
            value: _currentTab,
            onChanged: (v) => setState(() {
              _currentTab = v;
              _visited.add(v);
            }),
          ),
        ),
        const TeakHorizontalDivider(),
        // ── 内容区：懒加载 + 状态保留 ──
        Expanded(
          child: IndexedStack(
            index: _currentTab,
            children: [
              if (_visited.contains(0))
                _PasswordLoginTab(
                  onToast: _toast,
                  onSetAccount: _setAccount,
                )
              else
                const SizedBox.shrink(),
              if (_visited.contains(1))
                _SmsLoginTab(
                  onToast: _toast,
                  onSetAccount: _setAccount,
                )
              else
                const SizedBox.shrink(),
              if (_visited.contains(2))
                _QRLoginTab(
                  onToast: _toast,
                  onSetAccount: _setAccount,
                )
              else
                const SizedBox.shrink(),
              if (_visited.contains(3))
                _CookieLoginTab(
                  onToast: _toast,
                )
              else
                const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────────
// 1. 密码登录
// ───────────────────────────────────────────────────────────────

class _PasswordLoginTab extends StatefulWidget {
  final void Function(String) onToast;
  final Future<void> Function(Map<String, dynamic>, List) onSetAccount;

  const _PasswordLoginTab({required this.onToast, required this.onSetAccount});

  @override
  State<_PasswordLoginTab> createState() => _PasswordLoginTabState();
}

class _PasswordLoginTabState extends State<_PasswordLoginTab> {
  final TextEditingController _usernameCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _showPassword = false;
  bool _loading = false;

  /// 极验验证码暂存：从 recaptcha_url 解析的 token，与验证成功后的
  /// {validate, seccode, challenge}。重试登录时一并提交以通过风控。
  String? _recaptchaToken;
  String? _geeValidate;
  String? _geeSeccode;
  String? _geeChallenge;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final username = _usernameCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (username.isEmpty || password.isEmpty) {
      widget.onToast('用户名或密码不能为空');
      return;
    }
    setState(() => _loading = true);
    try {
      // 1. 获取 web key（RSA 公钥 + salt）。
      final webKeyRes = await LoginHttp.getWebKey();
      if (webKeyRes['status'] != true) {
        widget.onToast(webKeyRes['msg']?.toString() ?? '获取公钥失败');
        return;
      }
      final salt = webKeyRes['data']['hash'] as String;
      final key = webKeyRes['data']['key'] as String;

      // 2. 调用密码登录接口（RSA 加密为 stub，见 login.dart 注释）。
      final res = await LoginHttp.loginByPwd(
        username: username,
        password: password,
        key: key,
        salt: salt,
        geeChallenge: _geeChallenge,
        geeSeccode: _geeSeccode,
        geeValidate: _geeValidate,
        recaptchaToken: _recaptchaToken,
      );

      if (res['status'] == true) {
        final data = res['data'] as Map<String, dynamic>?;
        if (data == null) {
          widget.onToast('登录异常，接口未返回数据：${res["msg"]}');
          return;
        }
        // status==2 表示风控需要短信验证（PiliPlus 在此弹安全中心对话框）。
        if (data['status'] == 2) {
          widget.onToast(
            '本次登录环境存在风险，需手机号验证。安全中心流程暂未实现，请改用扫码或 Cookie 登录。',
          );
          return;
        }
        final tokenInfo = data['token_info'] as Map<String, dynamic>?;
        final cookieInfo = data['cookie_info'] as Map<String, dynamic>?;
        if (tokenInfo == null || cookieInfo == null) {
          widget.onToast('登录异常，接口未返回身份信息，可能因账号风控');
          return;
        }
        await widget.onSetAccount(
          tokenInfo,
          cookieInfo['cookies'] as List,
        );
      } else {
        // 处理错误码：-105 表示需要极验验证码。
        final code = res['code'];
        if (code == -105) {
          // 从返回数据中解析 recaptcha_url，提取 gee_gt / gee_challenge / token。
          final dataMap = res['data'] as Map<String, dynamic>?;
          final captureUrl = dataMap?['url'] as String?;
          if (captureUrl == null || captureUrl.isEmpty) {
            widget.onToast('需要极验验证码，但接口未返回验证地址');
            return;
          }
          final captureUri = Uri.parse(captureUrl);
          _recaptchaToken = captureUri.queryParameters['recaptcha_token'];
          final geeGt = captureUri.queryParameters['gee_gt'];
          final geeChallenge = captureUri.queryParameters['gee_challenge'];
          if (geeGt == null || geeGt.isEmpty ||
              geeChallenge == null || geeChallenge.isEmpty) {
            widget.onToast('极验参数缺失，请改用扫码或 Cookie 登录');
            return;
          }
          if (!mounted) return;
          // 弹出极验 webview，等待用户完成滑块验证。
          final result = await GeetestWebviewDialog.show(
            context,
            geeGt,
            geeChallenge,
          );
          if (result == null) {
            widget.onToast('已取消验证码');
            return;
          }
          _geeValidate = result['geetest_validate'] as String?;
          _geeSeccode = result['geetest_seccode'] as String?;
          _geeChallenge = result['geetest_challenge'] as String?;
          if (_geeValidate == null || _geeSeccode == null) {
            widget.onToast('验证码结果异常，请重试');
            return;
          }
          // 极验通过后递归调用 _login 重新提交登录请求。
          widget.onToast('验证成功，正在登录...');
          await _login();
        } else {
          widget.onToast(res['msg']?.toString() ?? '登录失败');
        }
      }
    } catch (e) {
      widget.onToast('登录失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Style.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Style.md),
          Text('使用账号密码登录',
              style: tokens.ink,
              textAlign: TextAlign.center),
          const SizedBox(height: Style.lg),
          AppTextField(
            controller: _usernameCtrl,
            label: '账号',
            hint: '邮箱/手机号',
            prefix: AppIcon(AppIcons.accountField()),
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          ),
          const SizedBox(height: Style.md),
          AppTextField(
            controller: _passwordCtrl,
            label: '密码',
            obscureText: !_showPassword,
            keyboardType: TextInputType.visiblePassword,
            prefix: AppIcon(AppIcons.passwordField()),
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
            // 密码可见性切换：输入框末端眼睛按钮（HyperOS 输入框口径）。
            suffix: AppTooltip(
              message: _showPassword ? '隐藏密码' : '显示密码',
              child: TeakIconButton(
                onPressed: () =>
                    setState(() => _showPassword = !_showPassword),
                minWidth: 28,
                minHeight: 28,
                cornerRadius: 14,
                child: AppIcon(
                  _showPassword ? AppIcons.eyeOff() : AppIcons.eye(),
                  size: 20,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: Style.md),
          AppPrimaryButton(
            onPressed: _loading ? null : _login,
            expanded: true,
            child: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: AppProgressIndicator(
                        strokeWidth: 2, color: AppColors.white),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(AppIcons.loginSubmit(), size: 18, color: AppColors.white),
                      SizedBox(width: 8),
                      Text('登录'),
                    ],
                  ),
          ),
          const SizedBox(height: Style.lg),
          Text(
            '根据 bilibili 官方登录接口规范，密码将在本地加盐、加密后传输。\n'
            '盐与公钥均由官方提供；以 RSA/ECB/PKCS1Padding 方式加密。\n'
            '账号密码仅用于该登录接口，不予保存；本地仅存储登录凭证。\n'
            '当前 RSA 加密为 stub，密码登录可能因风控失败；遇到风控时会弹出极验滑块验证。',
            textAlign: TextAlign.center,
            style: tokens.ink.copyWith(
              color: cs.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────
// 2. 短信验证码登录
// ───────────────────────────────────────────────────────────────

class _SmsLoginTab extends StatefulWidget {
  final void Function(String) onToast;
  final Future<void> Function(Map<String, dynamic>, List) onSetAccount;

  const _SmsLoginTab({required this.onToast, required this.onSetAccount});

  @override
  State<_SmsLoginTab> createState() => _SmsLoginTabState();
}

class _SmsLoginTabState extends State<_SmsLoginTab> {
  final TextEditingController _telCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  CountryCode _country = BiliCountryCodes.common.first;
  String _captchaKey = '';
  int _cooldown = 0;
  Timer? _cooldownTimer;
  bool _loading = false;
  bool _sending = false;

  /// 极验验证码暂存：从 recaptcha_url 解析的 token，与验证成功后的
  /// {validate, seccode, challenge}。重试 sendSms 时一并提交以通过风控。
  /// 参考 PiliPlus `LoginPageController.sendSmsCode` 的递归重试模式。
  String? _recaptchaToken;
  String? _geeValidate;
  String? _geeSeccode;
  String? _geeChallenge;

  @override
  void dispose() {
    _telCtrl.dispose();
    _codeCtrl.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  /// 校验极验参数是否齐全（gt/challenge/token 三者均非空）。
  /// 与 PiliPlus `isGeeArgumentValid` 逻辑一致。
  bool _isGeeArgumentValid(String? gt, String? challenge) {
    return gt != null &&
        gt.isNotEmpty &&
        challenge != null &&
        challenge.isNotEmpty &&
        _recaptchaToken != null &&
        _recaptchaToken!.isNotEmpty;
  }

  Future<void> _sendSms() async {
    final tel = _telCtrl.text.trim();
    if (tel.isEmpty) {
      widget.onToast('手机号不能为空');
      return;
    }
    setState(() => _sending = true);
    try {
      final res = await LoginHttp.sendSmsCode(
        cid: '${_country.dialCode}',
        tel: tel,
        geeChallenge: _geeChallenge,
        geeSeccode: _geeSeccode,
        geeValidate: _geeValidate,
        recaptchaToken: _recaptchaToken,
      );
      if (res['status'] == true) {
        widget.onToast('发送成功');
        _captchaKey = res['data']['captcha_key'] as String? ?? '';
        _cooldown = 60;
        _cooldownTimer?.cancel();
        _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
          setState(() => _cooldown = 60 - t.tick);
          if (_cooldown <= 0) t.cancel();
        });
      } else {
        // code==0 但 recaptcha_url 非空，或 code==-105：需要极验验证码。
        // 参考 PiliPlus sendSmsCode 的处理：解析 recaptcha_url → 弹极验 → 递归重试。
        final code = res['code'];
        if (code == 0 || code == -105) {
          final dataMap = res['data'] as Map<String, dynamic>?;
          final captureUrl = dataMap?['recaptcha_url'] as String?;
          String? geeGt;
          String? geeChallenge;
          if (captureUrl != null && captureUrl.isNotEmpty) {
            final captureUri = Uri.parse(captureUrl);
            _recaptchaToken =
                captureUri.queryParameters['recaptcha_token'];
            geeGt = captureUri.queryParameters['gee_gt'];
            geeChallenge = captureUri.queryParameters['gee_challenge'];
          }

          // 若 recaptcha_url 缺失或参数不全，回退到 preCapture 接口获取。
          if (!_isGeeArgumentValid(geeGt, geeChallenge)) {
            final preCaptureRes = await LoginHttp.preCapture();
            if (preCaptureRes['status'] != true ||
                preCaptureRes['data'] == null) {
              widget.onToast(
                '获取验证码失败，请改用扫码或 Cookie 登录\n'
                '(${preCaptureRes['code']}) ${preCaptureRes['msg']}',
              );
              return;
            }
            final preData =
                preCaptureRes['data'] as Map<String, dynamic>;
            geeGt = preData['gee_gt'] as String?;
            geeChallenge = preData['gee_challenge'] as String?;
            _recaptchaToken = preData['recaptcha_token'] as String?;
          }

          if (!_isGeeArgumentValid(geeGt, geeChallenge)) {
            widget.onToast('获取验证码失败，请改用扫码或 Cookie 登录');
            return;
          }

          if (!mounted) return;
          // 弹出极验 webview，等待用户完成滑块验证。
          final result = await GeetestWebviewDialog.show(
            context,
            geeGt!,
            geeChallenge!,
          );
          if (result == null) {
            widget.onToast('已取消验证码');
            return;
          }
          _geeValidate = result['geetest_validate'] as String?;
          _geeSeccode = result['geetest_seccode'] as String?;
          _geeChallenge = result['geetest_challenge'] as String?;
          if (_geeValidate == null || _geeSeccode == null) {
            widget.onToast('验证码结果异常，请重试');
            return;
          }
          // 极验通过后递归调用 _sendSms 重新提交发送验证码请求。
          widget.onToast('验证成功，正在发送短信...');
          await _sendSms();
        } else {
          widget.onToast(res['msg']?.toString() ?? '发送失败');
        }
      }
    } catch (e) {
      widget.onToast('发送失败：$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _login() async {
    final tel = _telCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    if (tel.isEmpty) {
      widget.onToast('手机号不能为空');
      return;
    }
    if (_captchaKey.isEmpty) {
      widget.onToast('请先获取验证码');
      return;
    }
    if (code.isEmpty) {
      widget.onToast('验证码不能为空');
      return;
    }
    setState(() => _loading = true);
    try {
      // 短信登录需要 web key 用于 dt 字段 RSA 加密（stub）。
      final webKeyRes = await LoginHttp.getWebKey();
      if (webKeyRes['status'] != true) {
        widget.onToast(webKeyRes['msg']?.toString() ?? '获取公钥失败');
        return;
      }
      final key = webKeyRes['data']['key'] as String;

      final res = await LoginHttp.loginBySms(
        tel: tel,
        code: code,
        captchaKey: _captchaKey,
        cid: '${_country.dialCode}',
        key: key,
      );
      if (res['status'] == true) {
        final data = res['data'] as Map<String, dynamic>;
        await widget.onSetAccount(
          data['token_info'] as Map<String, dynamic>,
          (data['cookie_info'] as Map<String, dynamic>)['cookies'] as List,
        );
      } else {
        widget.onToast(res['msg']?.toString() ?? '登录失败');
      }
    } catch (e) {
      widget.onToast('登录失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 官方国家码 → 下拉条目（选中态按服务端 id 判定，避免重码歧义）。
  TeakDropdownItem _countryItem(CountryCode country) {
    return TeakDropdownItem(
      text: '${country.name}  +${country.dialCode}',
      selected: country.id == _country.id,
      onClick: () => setState(() => _country = country),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Style.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Style.md),
          Text('使用手机短信验证码登录',
              style: tokens.ink,
              textAlign: TextAlign.center),
          const SizedBox(height: Style.lg),
          // 手机号：冠码选择器以「输入框内胶囊按钮」形态作为 prefix
          AppTextField(
            controller: _telCtrl,
            label: '手机号',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            prefix: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(AppIcons.call(), color: cs.onSurfaceVariant),
                const SizedBox(width: 8),
                TeakDropdownMenu(
                  title: '选择国际冠码',
                  searchHint: '搜索国家/地区或冠码',
                  maxWidth: 360,
                  // 触发器与「获取验证码 / 显示密码」同口径：28dp 子胶囊，
                  // 由 TeakButton 提供按压/悬停/键盘反馈。
                  triggerBuilder: (_, toggle) => AppTooltip(
                    message:
                        '选择国际冠码，当前为${_country.name} +${_country.dialCode}',
                    child: TeakButton(
                      onPressed: toggle,
                      minHeight: 28,
                      cornerRadius: 14,
                      insideMargin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '+${_country.dialCode}',
                            style: const TextStyle(
                              fontSize: AppFontSizes.titleSmall,
                            ),
                          ),
                          const SizedBox(width: 2),
                          AppIcon(AppIcons.countryArrow(), size: 16),
                        ],
                      ),
                    ),
                  ),
                  entries: [
                    TeakDropdownEntry(
                      items: [
                        for (final country in BiliCountryCodes.common)
                          _countryItem(country),
                      ],
                    ),
                    TeakDropdownEntry(
                      items: [
                        for (final country in BiliCountryCodes.others)
                          _countryItem(country),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Style.md),
          // 验证码：获取按钮作为 suffix 内嵌入自适应输入框
          AppTextField(
            controller: _codeCtrl,
            label: '验证码',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            prefix: AppIcon(AppIcons.smsCodeField()),
            suffix: TeakButton(
              onPressed: (_cooldown > 0 || _sending) ? null : _sendSms,
              // 紧凑胶囊：与输入框文本区同高（28dp），避免后缀把整行撑高。
              minHeight: 28,
              cornerRadius: 14,
              insideMargin:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: AppProgressIndicator(strokeWidth: 2),
                        )
                      : AppIcon(AppIcons.send(), size: 16),
                  const SizedBox(width: 4),
                  Text(
                    _cooldown > 0 ? '等待$_cooldown秒' : '获取验证码',
                    style: const TextStyle(fontSize: AppFontSizes.titleSmall),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Style.lg),
          AppPrimaryButton(
            onPressed: _loading ? null : _login,
            expanded: true,
            child: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: AppProgressIndicator(
                        strokeWidth: 2, color: AppColors.white),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(AppIcons.loginSubmit(), size: 18, color: AppColors.white),
                      SizedBox(width: 8),
                      Text('登录'),
                    ],
                  ),
          ),
          const SizedBox(height: Style.lg),
          Text(
            '手机号仅用于 bilibili 官方发送验证码与登录接口，不予保存；\n'
            '本地仅存储登录凭证。\n'
            '遇到风控时会弹出极验滑块验证，验证通过后自动重试。',
            textAlign: TextAlign.center,
            style: tokens.ink.copyWith(
              color: cs.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────
// 3. 扫码登录（TV 端 QR）
// ───────────────────────────────────────────────────────────────

class _QRLoginTab extends StatefulWidget {
  final void Function(String) onToast;
  final Future<void> Function(Map<String, dynamic>, List) onSetAccount;

  const _QRLoginTab({required this.onToast, required this.onSetAccount});

  @override
  State<_QRLoginTab> createState() => _QRLoginTabState();
}

class _QRLoginTabState extends State<_QRLoginTab> {
  String? _qrUrl;
  String _status = '正在获取二维码...';
  Timer? _pollTimer;
  int _leftTime = 180;
  bool _loading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _refreshQR();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshQR() async {
    if (_refreshing) return;
    _refreshing = true;
    setState(() {
      _loading = true;
      _status = '正在获取二维码...';
      _leftTime = 180;
    });
    _pollTimer?.cancel();

    final res = await LoginHttp.getHDcode();
    if (!mounted) {
      _refreshing = false;
      return;
    }

    switch (res) {
      case Success(:final response):
        setState(() {
          _qrUrl = response.url;
          _loading = false;
          _status = '请使用哔哩哔哩手机端扫码';
        });
        _startPolling(response.authCode);
      case Error(:final errMsg):
        setState(() {
          _loading = false;
          _status = '获取失败：${errMsg ?? '未知错误'}';
        });
      case Loading():
        // getHDcode 不会返回 Loading，仅为满足 sealed exhaustiveness 检查。
        setState(() {
          _loading = false;
          _status = '加载中...';
        });
    }
    _refreshing = false;
  }

  void _startPolling(String authCode) {
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
      _leftTime--;
      if (_leftTime <= 0) {
        t.cancel();
        if (mounted) setState(() => _status = '二维码已过期，请刷新');
        return;
      }

      final result = await LoginHttp.codePoll(authCode);
      if (!mounted) return;

      final code = result['code'];
      // 0=成功 86090=待确认 86038=过期 86039=未扫描
      if (result['status'] == true) {
        t.cancel();
        setState(() => _status = '登录成功');
        // TV QR 返回的 data 本身即为 tokenInfo（含 access_token/refresh_token
        // 顶层字段），cookie_info.cookies 为 cookie 列表。
        // 与 PiliPlus setAccount(value['data'], value['data']['cookie_info']['cookies']) 一致。
        final data = result['data'] as Map<String, dynamic>;
        final cookieInfo = data['cookie_info'] as Map<String, dynamic>;
        await widget.onSetAccount(
          data,
          cookieInfo['cookies'] as List,
        );
      } else if (code == 86090) {
        setState(() => _status = '扫描成功，请在手机端确认');
      } else if (code == 86038) {
        t.cancel();
        setState(() => _status = '二维码已过期，请刷新');
      } else if (code == 86039) {
        // 未扫描，保持当前状态（仅在首次设置时更新文案）
        if (_status == '正在获取二维码...' || _status == '请使用哔哩哔哩手机端扫码') {
          setState(() => _status = '请使用哔哩哔哩手机端扫码');
        }
      } else {
        // 其他 code（如 86092 用户取消确认 / 86091 已扫码但取消 等）：
        // 被扫码但登录失败 → 自动刷新获取新二维码。
        widget.onToast('扫码登录失败（code=$code），正在刷新二维码...');
        t.cancel();
        _refreshQR();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Style.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_loading)
              AppProgressIndicator(color: cs.primary)
            else if (_qrUrl != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
                ),
                child: Image.network(
                  'https://api.qrserver.com/v1/create-qr-code/?size=240x240&data=${Uri.encodeComponent(_qrUrl!)}',
                  width: 240,
                  height: 240,
                  cacheWidth: 480,
                  cacheHeight: 480,
                  errorBuilder: (_, _, _) => SizedBox(
                    width: 240,
                    height: 240,
                    child: Center(
                      child: AppIcon(AppIcons.qrPlaceholder(),
                          size: 120, color: AppColors.grey),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: Style.lg),
            Text(
              _status,
              style: TeakTheme.of(context).ink,
              textAlign: TextAlign.center,
            ),
            if (_leftTime > 0 && !_loading)
              Padding(
                padding: const EdgeInsets.only(top: Style.xs),
                child: Text(
                  '剩余 ${_leftTime}s',
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: AppFontSizes.bodySmall,
                  ),
                ),
              ),
            const SizedBox(height: Style.lg),
            // 始终显示手动刷新按钮（加载中除外），便于用户在扫码失败/过期时主动刷新。
            if (!_loading)
              AppPrimaryButton(
                onPressed: _refreshQR,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(AppIcons.refresh(), size: 18, color: AppColors.white),
                    SizedBox(width: 8),
                    Text('刷新二维码'),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────
// 4. Cookie 登录
// ───────────────────────────────────────────────────────────────

class _CookieLoginTab extends StatefulWidget {
  final void Function(String) onToast;

  const _CookieLoginTab({required this.onToast});

  @override
  State<_CookieLoginTab> createState() => _CookieLoginTabState();
}

class _CookieLoginTabState extends State<_CookieLoginTab> {
  final TextEditingController _cookieCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _cookieCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final cookieText = _cookieCtrl.text.trim();
    if (cookieText.isEmpty) {
      widget.onToast('Cookie 不能为空');
      return;
    }
    setState(() => _loading = true);
    try {
      // 解析 cookie 字符串（支持 "key=value; key2=value2" 格式）。
      final cookieMap = <String, String>{};
      for (final part in cookieText.split(RegExp(r'[;\n]'))) {
        final p = part.trim();
        if (p.isEmpty) continue;
        final eq = p.indexOf('=');
        if (eq > 0) {
          cookieMap[p.substring(0, eq).trim()] = p.substring(eq + 1).trim();
        }
      }

      if (cookieMap['DedeUserID'] == null || cookieMap['bili_jct'] == null) {
        widget.onToast('Cookie 缺少 DedeUserID 或 bili_jct');
        return;
      }

      // 构造 cookie jar。
      final jar = DefaultCookieJar(ignoreExpires: true);
      jar.domainCookies['bilibili.com'] = {
        '/': {
          for (final entry in cookieMap.entries)
            entry.key: SerializableCookie(
              Cookie(entry.key, entry.value)..setBiliDomain(),
            ),
        },
      };

      // Accounts.set 会依次执行：保存 → 激活 buvid → onLoginMain（拉取用户信息）
      // onLoginMain 失败时会自动删除账号。
      final account = LoginAccount(jar, null, null, {AccountType.main});
      await Accounts.set(AccountType.main, account);

      if (AccountService().isLogin) {
        widget.onToast('登录成功');
        if (mounted) Navigator.of(context).pop();
      } else {
        widget.onToast('Cookie 无效或已过期');
      }
    } catch (e) {
      widget.onToast('登录失败：$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Style.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Style.md),
          Text(
            '使用 Cookie 登录',
            style: TeakTheme.of(context).ink,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Style.sm),
          Text(
            '从浏览器获取 bilibili.com 的 Cookie，需包含 DedeUserID 和 bili_jct。\n'
            '使用 App 端 Api 实现的功能将不可用。',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cs.primary,
              fontSize: AppFontSizes.bodyMedium,
            ),
          ),
          const SizedBox(height: Style.lg),
          AppTextField(
            controller: _cookieCtrl,
            label: 'Cookie',
            minLines: 1,
            maxLines: 8,
            prefix: AppIcon(AppIcons.cookieField()),
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          ),
          const SizedBox(height: Style.lg),
          AppPrimaryButton(
            onPressed: _loading ? null : _login,
            expanded: true,
            child: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: AppProgressIndicator(
                        strokeWidth: 2, color: AppColors.white),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(AppIcons.loginSubmit(), size: 18, color: AppColors.white),
                      SizedBox(width: 8),
                      Text('登录'),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
