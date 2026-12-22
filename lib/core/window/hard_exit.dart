import 'dart:ffi';
import 'dart:io';

/// 硬终止当前进程（Windows `TerminateProcess`），不触发 Flutter 引擎 / D3D 析构。
///
/// 纯 `dart:ffi`，不依赖任何 Flutter 插件或主 isolate 状态，因此**主 isolate**
/// （`AppExit` 统一真退出）与**后台 isolate**（`StallWatchdog` 停摆自愈重启）
/// 都可直接调用。
///
/// Windows 上调用后立即结束进程（单实例互斥锁 / 句柄由系统回收），不走 `exit(0)`，
/// 避免运行时 / 引擎 / 显卡驱动在静态析构路径崩溃
/// （本机 AMD 驱动 `amdxx64.dll` 签名 `0xc0000409`）。
/// 其它平台回退 `exit(0)`。
void hardTerminateProcess() {
  if (Platform.isWindows) {
    final kernel32 = DynamicLibrary.open('kernel32.dll');
    final getCurrentProcess =
        kernel32.lookupFunction<IntPtr Function(), int Function()>(
      'GetCurrentProcess',
    );
    final terminateProcess = kernel32
        .lookupFunction<Int32 Function(IntPtr, Uint32), int Function(int, int)>(
      'TerminateProcess',
    );
    terminateProcess(getCurrentProcess(), 0);
  } else {
    exit(0);
  }
}
