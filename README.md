# 磁盘查看工具Pro（DiskHealthPro）

macOS 原生磁盘健康查看工具（SwiftUI），一键查看所有磁盘的 S.M.A.R.T. 全维度信息、性能测速、一键全量截图。

![platform](https://img.shields.io/badge/platform-macOS%2014%2B-blue) ![swift](https://img.shields.io/badge/Swift-SwiftUI-orange) ![license](https://img.shields.io/badge/license-MIT-green)

## 功能

- **磁盘扫描**：自动识别内置/外置所有物理磁盘（型号、序列号、固件、容量、总线协议、SSD/HDD）
- **健康总览**：健康状态、寿命剩余、工作温度、备用块剩余 四环仪表一目了然
- **S.M.A.R.T. 全维度信息**：健康信息、属性明细（ATA/SATA）、设备统计、SATA PHY 事件计数器、电源状态表、NVMe 原始值
- **性能测速**（手动触发，绝不自动运行）
  - 快速测速：顺序读写 + 4K 随机 IOPS + 小文件读写（约 2 秒，读写 300MB）
  - 全维度深度测试：多块大小顺序/随机、混合 70/30、多线程 IOPS、持续写入（缓存掉速观察）、小文件，需二次确认
- **一键全量截图**：不受窗口可见区域限制，自动展开属性表与原始报告，完整截取全部信息（含未测速状态）；默认保存到桌面，桌面不可用时可手动选择保存位置
- **桌面浮窗**：磁盘实时温度与读写速率单行显示，可任选监控的磁盘（默认自动外置优先），自动卡位屏幕左下角 Dock 左侧留白（尺寸按 Dock 条带动态适配），置于桌面层不遮挡任何窗口，清屏/点桌面即见
- **自动刷新**：可开关的 30 秒周期刷新
- **原始报告**：完整 smartctl 原文可展开查看、可选中复制

## 环境要求

- macOS 14.0+（Apple Silicon / Intel）
- `smartctl` 引擎（smartmontools）：
  - 自带方式：将 `smartctl` 放入 `DiskHealthPro.app/Contents/Resources/`
  - 或安装：`brew install smartmontools`
  - 程序会自动按 Resources → Homebrew → /usr/local → PATH 顺序查找

## 构建

```bash
./build.sh
# 产物：DiskHealthPro.app（可直接双击运行或拖入"应用程序"）
```

或手动：

```bash
swiftc -O main.swift -o DiskHealth
mkdir -p DiskHealthPro.app/Contents/MacOS
mv DiskHealth DiskHealthPro.app/Contents/MacOS/
cp Info.plist DiskHealthPro.app/Contents/
codesign --force --deep -s - DiskHealthPro.app
```

## 项目结构

```
├── main.swift        # 全部源码（SwiftUI + AppKit）
├── Info.plist        # 应用配置
├── build.sh          # 一键构建脚本
└── README.md
```

## 说明

- 测速功能**只在手动点击后执行**，深度测试有二次确认弹窗，避免不必要的磁盘写入
- 一键截图为渲染窗口内容，不写入受检磁盘
- 健康数据读取失败时（如桥接芯片不支持直通指令），仍可显示 IOKit 系统级原始值
