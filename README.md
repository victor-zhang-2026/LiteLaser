# LiteLaser

[English](#english) · [简体中文](#简体中文)

## English

A menu bar laser pointer for Mac presentations. Press **Option + Shift (⌥⇧)** together to light up the pointer, then release both keys. Press the pair again to clear it. Either key can go first.

![LiteLaser's red dot and fading trail over a sample presentation](docs/screenshots/presentation-en.png)

[Download LiteLaser for Apple Silicon · macOS 14+](https://github.com/victor-zhang-2026/LiteLaser/releases/latest)

1. Unzip the download, move **LiteLaser.app** to Applications and open it.
2. Allow LiteLaser in **System Settings → Privacy & Security → Input Monitoring**. Reopen the app if macOS prompts you. LiteLaser listens only for modifier changes and, while active, pointer movement.
3. Press **⌥⇧** in your presentation. The 22 pt red dot follows the system pointer, and its 9 pt trail fades over half a second. You can click, scroll and drag through the overlay. Choose **Quit LiteLaser** from its menu bar icon to exit.

The pointer is a separate overlay window. When sharing a single application window, the meeting app may omit the pointer. Check the audience view when choosing what to share.

**Build from source.** With the Xcode Command Line Tools installed, run `./Scripts/build.sh`. The app is written in Swift and AppKit and builds to `build/LiteLaser.app`.

## 简体中文

LiteLaser 是一支用于 Mac 演示的菜单栏激光笔。**同时按下 Option + Shift（⌥⇧）**即可开启，松手后继续显示；再按一次，光点和拖尾立即消失。两个键的先后顺序都可以。

![LiteLaser 在示例演示页上绘制的红点与拖尾](docs/screenshots/presentation-zh.png)

[下载 LiteLaser · Apple Silicon，macOS 14 及以上](https://github.com/victor-zhang-2026/LiteLaser/releases/latest)

1. 解压发布包，将 **LiteLaser.app** 拖入「应用程序」并打开。
2. 在「系统设置 → 隐私与安全性 → 输入监控」中允许 LiteLaser。若系统提示，请重新打开应用。LiteLaser 只监听修饰键状态，激光开启时跟踪指针位置。
3. 在演示中按 **⌥⇧**。直径 22 pt 的红点跟随系统指针，9 pt 的拖尾在半秒内淡出。底层页面照常接收点击、滚动和拖动。点击菜单栏笔迹图标，选择 **Quit LiteLaser** 即可退出。

激光绘制在独立覆盖层上。会议软件仅共享单个应用窗口时，可能会略过激光层，可从观众端确认共享效果。

**源码构建**　安装 Xcode Command Line Tools 后运行 `./Scripts/build.sh`。应用使用 Swift 和 AppKit，生成于 `build/LiteLaser.app`。
