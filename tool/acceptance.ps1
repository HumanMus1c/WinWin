# 阶段验收门禁（HyperOS 迁移）
#
# 一条命令跑完四道闸门，输出可直接贴进复盘：
#   ① dart analyze（全工程 0 issue）
#   ② 无头验收：test/acceptance/stage<阶段>_*_test.dart（源码语义 + widget 渲染）
#   ③ 实机验收：integration_test/acceptance/stage<阶段>_*_test.dart -d windows
#      （真实窗口 + 真实 GPU/着色器；断言走 widget 树，不做截图比对）
#   ④ 会话日志审计：runtime.log 中本会话的 [E]/[F] 行
#
# 用法：
#   pwsh -File tool/acceptance.ps1 -Stage 3a
#   pwsh -File tool/acceptance.ps1 -Stage 3a -SkipIntegration
#   pwsh -File tool/acceptance.ps1 -Stage 0 -SkipHeadless   # 补测历史阶段（仅有实机用例）
param(
    [Parameter(Mandatory = $true)][string]$Stage,
    [switch]$SkipIntegration,
    [switch]$SkipHeadless
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

$sessionStart = Get-Date
Write-Host "== 阶段 $Stage 验收开始 $($sessionStart.ToString('yyyy-MM-dd HH:mm:ss')) ==" -ForegroundColor Cyan

# ① 静态检查 -------------------------------------------------------------
Write-Host '-- ① dart analyze --' -ForegroundColor Yellow
dart analyze
if ($LASTEXITCODE -ne 0) { throw 'dart analyze 失败' }

# ② 无头验收 -------------------------------------------------------------
if ($SkipHeadless) {
    Write-Host '-- ② 无头验收：按参数跳过（补测阶段） --' -ForegroundColor DarkYellow
} else {
    $headless = @(Get-ChildItem "test/acceptance/stage$Stage*_test.dart" -ErrorAction SilentlyContinue)
    if ($headless.Count -eq 0) { throw "缺少无头验收用例：test/acceptance/stage$Stage*_test.dart" }
    Write-Host "-- ② 无头验收：$($headless.Count) 个文件 --" -ForegroundColor Yellow
    flutter test @($headless | ForEach-Object { $_.FullName })
    if ($LASTEXITCODE -ne 0) { throw '无头验收失败' }
}

# ③ 实机验收 -------------------------------------------------------------
if (-not $SkipIntegration) {
    $real = @(Get-ChildItem "integration_test/acceptance/stage$Stage*_test.dart" -ErrorAction SilentlyContinue)
    if ($real.Count -eq 0) { throw "缺少实机验收用例：integration_test/acceptance/stage$Stage*_test.dart" }

    Write-Host "-- ③ 实机验收（真实 Windows 窗口） --" -ForegroundColor Yellow
    # 释放 WebView2Loader.dll / 窗口占用，避免构建与上一轮进程互锁。
    Get-Process winwin -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500

    $log = "build/acceptance_stage$Stage.log"
    flutter test @($real | ForEach-Object { $_.FullName }) -d windows *> $log
    if ($LASTEXITCODE -ne 0) {
        Write-Host "实机验收失败，详见 $log（尾部）：" -ForegroundColor Red
        Get-Content $log -Tail 40
        throw '实机验收失败'
    }
    Write-Host "实机日志：$log" -ForegroundColor DarkGray
    Get-Content $log | Select-String -Pattern '^\[ACCEPT\]' | ForEach-Object { Write-Host $_.Line }
}

# ④ 会话日志审计 ---------------------------------------------------------
Write-Host '-- ④ 会话日志审计（runtime.log） --' -ForegroundColor Yellow
$logPath = 'D:\Documents\logs\runtime.log'
if (-not (Test-Path $logPath)) {
    Write-Host "未找到 $logPath，跳过日志审计" -ForegroundColor DarkYellow
} else {
    $pattern = '^(\d{4}-\d{2}-\d{2}T[\d:.]+)'
    $errors = @()
    foreach ($line in (Get-Content $logPath -Tail 4000)) {
        if ($line -notmatch $pattern) { continue }
        $ts = [datetime]::MinValue
        if (-not [datetime]::TryParse($matches[1], [ref]$ts)) { continue }
        if ($ts -lt $sessionStart) { continue }
        if ($line -match '\[E\]|\[F\]|\[ERROR\]') { $errors += $line }
    }

    if ($errors.Count -eq 0) {
        Write-Host '本会话 runtime.log 无 [E]/[F] 记录' -ForegroundColor Green
    } else {
        Write-Host "本会话发现 $($errors.Count) 条错误：" -ForegroundColor Red
        $errors | Select-Object -First 20 | ForEach-Object { Write-Host $_ }
        throw '会话日志存在错误，请先定因修复再进入下一阶段'
    }
}

Write-Host "== 阶段 $Stage 验收通过 ==" -ForegroundColor Green
