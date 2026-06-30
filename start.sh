#!/bin/bash
# ================================
# 会说话的文物 - 一键启动脚本
# 用法: bash start.sh
# ================================

DIR="$(cd "$(dirname "$0")" && pwd)"
LOG="$DIR/server.log"
PID_FILE="$DIR/server.pid"

echo "=============================="
echo "  会说话的文物 · 启动中..."
echo "=============================="

# --- 停止旧进程 ---
if [ -f "$PID_FILE" ]; then
    OLD_PID=$(cat "$PID_FILE")
    if kill -0 "$OLD_PID" 2>/dev/null; then
        echo "停止旧进程 (PID: $OLD_PID)..."
        kill "$OLD_PID"
        sleep 1
    fi
    rm -f "$PID_FILE"
fi
pkill -f enhanced_backend_with_edge_tts.py 2>/dev/null || true

# --- 安装依赖（仅首次，已安装则秒过）---
echo "检查 Python 依赖..."
pip3 install requests edge-tts python-dotenv neo4j -q --break-system-packages 2>/dev/null || \
pip3 install requests edge-tts python-dotenv neo4j -q 2>/dev/null || true

# --- 创建必要目录 ---
mkdir -p "$DIR/output" "$DIR/audio" "$DIR/image" "$DIR/images"

# --- 启动后端 ---
echo "启动后端服务..."
cd "$DIR"
nohup python3 enhanced_backend_with_edge_tts.py > "$LOG" 2>&1 &
echo $! > "$PID_FILE"
echo "PID: $(cat $PID_FILE)"

# --- 等待服务就绪 ---
echo -n "等待服务就绪"
for i in $(seq 1 15); do
    sleep 1
    echo -n "."
    if curl -s -o /dev/null -w "%{http_code}" http://localhost:8000 | grep -q "200"; then
        break
    fi
done
echo ""

# --- 检查结果 ---
if curl -s -o /dev/null -w "%{http_code}" http://localhost:8000 | grep -q "200"; then
    IP=$(hostname -I | awk '{print $1}')
    echo ""
    echo "=============================="
    echo "  ✅ 启动成功！"
    echo "=============================="
    echo ""
    echo "  本机访问: http://localhost:8000"
    echo "  局域网:   http://${IP}:8000"
    echo ""
    echo "  日志文件: $LOG"
    echo "  停止服务: kill \$(cat $PID_FILE)"
    echo ""

    # --- 打开浏览器 ---
    echo "正在打开浏览器..."
    # 优先用 kiosk 全屏模式（适合5寸触摸屏）
    if command -v chromium-browser &>/dev/null; then
        BROWSER="chromium-browser"
    elif command -v chromium &>/dev/null; then
        BROWSER="chromium"
    else
        BROWSER=""
    fi

    if [ -n "$BROWSER" ]; then
        # 尝试在桌面显示器上打开（DISPLAY :0）
        DISPLAY=:0 "$BROWSER" \
            --kiosk \
            --noerrdialogs \
            --disable-infobars \
            --disable-session-crashed-bubble \
            --no-first-run \
            http://localhost:8000 &>/dev/null &
        echo "✅ 浏览器已在屏幕上打开 (kiosk 全屏)"
    else
        echo "⚠️  未找到 Chromium，请手动打开: http://localhost:8000"
        echo "   安装命令: sudo apt install chromium-browser -y"
    fi

else
    echo ""
    echo "❌ 服务启动失败，最近日志："
    echo "------------------------------"
    tail -20 "$LOG"
    echo "------------------------------"
fi
