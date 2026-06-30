# =============================================
# Windows 端 - 一键部署到树莓派
# 运行方式: powershell -ExecutionPolicy Bypass -File deploy_to_pi.ps1
# =============================================

param(
    [string]$PiUser = "stars",
    [string]$PiHost = "192.168.217.220",
    [string]$PiDir  = "/home/stars/talking-relics"
)

$ProjectDir = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  会说话的文物 - 一键部署到树莓派" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  目标: ${PiUser}@${PiHost}:${PiDir}" -ForegroundColor Yellow
Write-Host ""

# ---------- 检查 ssh / scp 是否可用 ----------
foreach ($cmd in @("ssh", "scp")) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
        Write-Host "❌ 未找到 $cmd，请确保已安装 OpenSSH 客户端" -ForegroundColor Red
        exit 1
    }
}

# ---------- Step 1: 在 Pi 上创建项目目录 ----------
Write-Host "[1/4] 在树莓派上创建项目目录..." -ForegroundColor Green
ssh "${PiUser}@${PiHost}" "mkdir -p ${PiDir}/output ${PiDir}/audio ${PiDir}/image ${PiDir}/images"
if ($LASTEXITCODE -ne 0) { Write-Host "❌ SSH 连接失败" -ForegroundColor Red; exit 1 }

# ---------- Step 2: 上传项目文件 ----------
Write-Host ""
Write-Host "[2/4] 上传项目文件..." -ForegroundColor Green

$filesToCopy = @(
    "enhanced_backend_with_edge_tts.py",
    "enhanced_frontend.html",
    ".env",
    "setup_pi.sh"
)

foreach ($file in $filesToCopy) {
    $src = Join-Path $ProjectDir $file
    if (Test-Path $src) {
        Write-Host "  → 上传 $file"
        scp "$src" "${PiUser}@${PiHost}:${PiDir}/"
        if ($LASTEXITCODE -ne 0) {
            Write-Host "  ❌ 上传 $file 失败" -ForegroundColor Red
            exit 1
        }
    } else {
        Write-Host "  ⚠️  文件不存在，跳过: $file" -ForegroundColor Yellow
    }
}

# 上传 output 目录中的内容（如有视频等静态资源）
$outputDir = Join-Path $ProjectDir "output"
if ((Get-ChildItem $outputDir -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) {
    Write-Host "  → 上传 output/ 目录内容..."
    scp -r "$outputDir\*" "${PiUser}@${PiHost}:${PiDir}/output/"
}

Write-Host "  ✅ 文件上传完成"

# ---------- Step 3: 赋予脚本执行权限并运行 ----------
Write-Host ""
Write-Host "[3/4] 在树莓派上执行部署脚本..." -ForegroundColor Green
ssh "${PiUser}@${PiHost}" "chmod +x ${PiDir}/setup_pi.sh && bash ${PiDir}/setup_pi.sh"
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ 部署脚本执行失败" -ForegroundColor Red
    exit 1
}

# ---------- Step 4: 验证服务状态 ----------
Write-Host ""
Write-Host "[4/4] 验证服务状态..." -ForegroundColor Green
ssh "${PiUser}@${PiHost}" "sudo systemctl status talking-relics --no-pager -l"

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  部署完成！" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  浏览器访问: http://${PiHost}:8000" -ForegroundColor Yellow
Write-Host ""
Write-Host "  常用命令 (在 Pi 上执行):" -ForegroundColor Gray
Write-Host "    查看日志:  sudo journalctl -u talking-relics -f" -ForegroundColor Gray
Write-Host "    重启服务:  sudo systemctl restart talking-relics" -ForegroundColor Gray
Write-Host "    停止服务:  sudo systemctl stop talking-relics" -ForegroundColor Gray
Write-Host ""
