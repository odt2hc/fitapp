#!/bin/bash
# FITAPP Quick Launcher
export PATH="$HOME/development/flutter/bin:$PATH"

echo "🚀 Đang khởi động FITAPP..."
cd "$(dirname "$0")"

# Chạy trực tiếp trên Chrome ở cổng 8080
flutter run -d chrome --web-port=8080
