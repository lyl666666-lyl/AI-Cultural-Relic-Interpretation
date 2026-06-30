#!/bin/bash
# =============================================
# 树莓派端一键部署脚本
# 运行方式: bash setup_pi.sh
# =============================================
set -e

PROJECT_DIR="$HOME/talking-relics"
SERVICE_NAME="talking-relics"
PYTHON="python3"

echo "=========================================="
echo "  会说话的文物 - 树莓派部署脚本"
echo "=========================================="

# ---------- 1. 安装系统依赖 ----------
echo ""
echo "[1/5] 更新 apt 并安装系统依赖..."
sudo apt-get update -qq
sudo apt-get install -y -qq python3 python3-pip python3-venv

# ---------- 2. 创建虚拟环境 ----------
echo ""
echo "[2/5] 创建 Python 虚拟环境..."
cd "$PROJECT_DIR"

if [ ! -d "venv" ]; then
    $PYTHON -m venv venv
    echo "  ✅ 虚拟环境已创建: $PROJECT_DIR/venv"
else
    echo "  ℹ️  虚拟环境已存在，跳过创建"
fi

source venv/bin/activate

# ---------- 3. 安装 Python 依赖 ----------
echo ""
echo "[3/5] 安装 Python 依赖..."
pip install --upgrade pip -q
pip install requests edge-tts python-dotenv neo4j

echo "  ✅ 依赖安装完成"

# ---------- 4. 创建目录 ----------
echo ""
echo "[4/5] 初始化项目目录..."
mkdir -p "$PROJECT_DIR/output"
mkdir -p "$PROJECT_DIR/audio"
mkdir -p "$PROJECT_DIR/image"
mkdir -p "$PROJECT_DIR/images"
echo "  ✅ 目录初始化完成"

# ---------- 5. 创建 systemd 服务 ----------
echo ""
echo "[5/5] 配置 systemd 开机自启服务..."

SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

sudo tee "$SERVICE_FILE" > /dev/null <<EOF
[Unit]
Description=会说话的文物 - Talking Relics Web App
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$USER
WorkingDirectory=$PROJECT_DIR
ExecStart=$PROJECT_DIR/venv/bin/python3 $PROJECT_DIR/enhanced_backend_with_edge_tts.py
Restart=on-failure
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable "$SERVICE_NAME"
sudo systemctl restart "$SERVICE_NAME"

echo ""
echo "=========================================="
echo "  部署完成！"
echo "=========================================="
echo ""
echo "  服务状态:   sudo systemctl status $SERVICE_NAME"
echo "  查看日志:   sudo journalctl -u $SERVICE_NAME -f"
echo "  停止服务:   sudo systemctl stop $SERVICE_NAME"
echo "  重启服务:   sudo systemctl restart $SERVICE_NAME"
echo ""

# 获取本机 IP
PI_IP=$(hostname -I | awk '{print $1}')
echo "  访问地址:   http://${PI_IP}:8000"
echo ""

# 等待服务启动后检查状态
sleep 3
if systemctl is-active --quiet "$SERVICE_NAME"; then
    echo "  ✅ 服务运行中"
else
    echo "  ❌ 服务启动失败，查看日志:"
    sudo journalctl -u "$SERVICE_NAME" --no-pager -n 20
fi
