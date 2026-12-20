#!/bin/bash
# 磁盘查看工具Pro 一键构建脚本
set -euo pipefail
cd "$(dirname "$0")"

echo "==> 编译 main.swift ..."
swiftc -O main.swift -o DiskHealth

echo "==> 打包 DiskHealthPro.app ..."
rm -rf DiskHealthPro.app
mkdir -p DiskHealthPro.app/Contents/MacOS
mv DiskHealth DiskHealthPro.app/Contents/MacOS/
cp Info.plist DiskHealthPro.app/Contents/

echo "==> 签名 ..."
codesign --force --deep -s - DiskHealthPro.app

echo "==> 完成: $(pwd)/DiskHealthPro.app"
