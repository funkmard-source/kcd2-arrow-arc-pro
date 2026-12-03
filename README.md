# Arrow Arc Pro — 《天国：拯救2》射箭弹道 / 准星 / 去抖动 Mod

[![Game](https://img.shields.io/badge/Game-KCD2%201.x-C9A86A?style=flat-square)](https://www.kingdomcomerpg.com/)
[![Version](https://img.shields.io/badge/Version-v1.0.1-F6E890?style=flat-square)](CHANGELOG.md)
[![UI](https://img.shields.io/badge/UI-ZH%20%2B%20EN-8A7243?style=flat-square)](#安装--install)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)

[中文说明](#中文说明) | [English](#english) | [FAQ](#常见问题--faq)

![Arrow Arc Pro UI Preview](docs/preview.png)

---

## 中文说明

适用于 **《天国：拯救2》（KCD2 1.x，实测 1.5.6）**，支持弓、弩、火枪。

### 功能
- **游戏内鼠标设置面板（无前置，独占全屏可用）**
  - 按 `ESC` 暂停后点击左上角「准星设置」打开，不需要 KCSE、MCM 或无边框窗口。
  - 直接通过 Scaleform `Tag 1009` 复用游戏原版 UI 贴图（压缩包内不含原版贴图文件）。
  - 面板固定在屏幕左侧，不遮挡系统菜单，自适应 1080p / 2K / 4K / 21:9。
  - 顶部带 **2x 准星实时预览**（暗 / 亮 / 草三种背景），开关选中即高亮，修改立刻生效。
- **自定义 3D 落点准星**
  - 内置 5 套预设、8 种颜色；可调内线（开关 / 长度 / 粗细 / 偏移 / 透明度）、黑色描边、中心点（开关 / 大小）、外线（开关 / 长度 / 偏移）。
  - 指向活体敌人、猎物或箭靶时准星变红，可选显示落点距离。
- **弹道抛物线**
  - 自动读取当前武器面板和技能加成计算弹道，支持关闭 / 实线 / 虚线，兼容其他武器数值 Mod。
- **去除瞄准抖动（仅玩家、不写进存档）**
  - 使用非持久化隐藏 Buff（`was*0, ard=0`，`is_persistent="false"`），不影响 NPC，面板内可随时开关，直接删除 Mod 文件夹即可卸载。

### 安装 / Install

在右侧 **[Releases](../../releases)** 按游戏界面语言二选一（KCD2 中文版和英文版加载的字体库不同）：

| 文件 | 适用客户端语言 |
|---|---|
| **`ArrowArcPro-v1.0.1-KCD2-ZH.zip`** | 简体中文 / 繁體中文 |
| **`ArrowArcPro-v1.0.1-KCD2-EN.zip`** | English 及其他拉丁字母语言 |

1. 解压压缩包，将 `arrow_arc` 文件夹放进游戏目录的 `Mods` 文件夹：
   ```text
   <游戏目录>/KingdomComeDeliverance2/Mods/arrow_arc/
   ├── mod.manifest
   ├── mod.cfg
   ├── 保存游戏内准星.bat   (英文版为 Save_InGame_Crosshair.bat)
   └── Data/
       └── arrow_arc.pak
   ```
2. 进游戏按 **`ESC`** 暂停，点左上角 **`准星设置`**（英文版为 **`Crosshair`**）即可调整。

### 保存配置（重启后保留）
KCD2 的 Lua 环境不能直接写本地文件，Mod 附带了一个无 Python 依赖的保存脚本：
1. 在面板调好参数后点左下角 **`保存配置`**（每次调整也会自动写入 `kcd.log`）。
2. 双击 `Mods/arrow_arc/` 里的 **`保存游戏内准星.bat`**（切出游戏或退游戏后都能直接运行；通过系统自带 PowerShell 读取 `kcd.log` 并生成 `Data/scripts/arrow_arc/live_cfg.txt`）。
3. 下次进游戏会自动加载保存的配置。

### 控制台命令（可选，需启动项 `-devmode`）
按 `~` 打开控制台：
- `aa_toggle`：总开关（抛物线 + 准星 + 去抖动）
- `aa_studio`：打开设置面板
- `aa_sway`：开关去抖动
- `aa_line` / `aa_style`：开关抛物线 / 切换实线与虚线
- `aa_mark` / `aa_dist` / `aa_target` / `aa_size`：开关准星 / 距离 / 锁敌变红 / 缩放
- `aa_save`：手动将当前配置写入 `kcd.log`
- `aa_status` / `aa_diag` / `aa_hud`：查看状态 / 环境自检 / 调试信息

### 从源码构建
需要 Python 3.8+（无第三方库依赖）：
```bash
# 构建并校验中文版 (ZH) 和英文版 (EN)
python tools/build_release.py --lang all

# 单独构建并安装到游戏目录
python tools/build_release.py --lang zh --install "D:/SteamLibrary/steamapps/common/KingdomComeDeliverance2"
```

---

## English

Archery mod for **Kingdom Come: Deliverance II** (`1.*`, tested on `1.5.6`), supporting bows, crossbows, and handgonnes.

### Features
- **In-Game Mouse Settings Panel (No Dependencies, Exclusive Fullscreen)**
  - Press `ESC` and click `Crosshair` at the top-left. No KCSE, MCM, or Borderless Windowed mode required.
  - References KCD2's built-in UI textures via Scaleform `Tag 1009` (no game textures bundled).
  - Placed on the left side so it never overlaps KCD2 menus; scales across 1080p, 1440p, 4K, and 21:9.
  - Includes a live **2x crosshair preview** (Dark / Lite / Wild backgrounds) and persistent active highlights.
- **Customizable 3D Impact Crosshair**
  - 5 presets and 8 colors; tune inner lines (toggle / length / thickness / offset / opacity), black outline, center dot, and outer lines in real time.
  - Turns red over living targets or archery targets; optional distance readout.
- **Ballistic Trajectory Arc**
  - Reads weapon power and perks directly from KCD2 RPG tables (compatible with weapon balance mods). Modes: OFF / Solid / Dashed.
- **Player-Only Zero Aim Sway (Save-Safe)**
  - Non-persistent hidden buff (`was*0, ard=0`, `is_persistent="false"`). Does not affect NPCs or saves; toggleable anytime.

### Install (English / Non-Chinese Clients)
1. Download **`ArrowArcPro-v1.0.1-KCD2-EN.zip`** from **[Releases](../../releases)** (use `-ZH.zip` for Chinese UI).
2. Extract `arrow_arc` into `<KingdomComeDeliverance2>/Mods/` so `<KCD2>/Mods/arrow_arc/Data/arrow_arc.pak` exists.
3. Load a save, press **`ESC`**, and click **`Crosshair`** at the top-left.
4. *(Optional)* To persist settings across restarts, click **`Save Config`** in-game, then double-click `Mods/arrow_arc/Save_InGame_Crosshair.bat` (works after exiting KCD2 or while Alt-Tabbed; uses built-in Windows PowerShell, no Python required).

### Console Commands & Build from Source
- Console (`-devmode`, press `~`): `aa_toggle`, `aa_studio`, `aa_sway`, `aa_line`, `aa_style`, `aa_mark`, `aa_dist`, `aa_target`, `aa_size`, `aa_save`, `aa_status`, `aa_diag`, `aa_hud`.
- Build ZH + EN packages (Python 3.8+, stdlib only):
  ```bash
  python tools/build_release.py --lang all
  ```

---

## 常见问题 / FAQ

- **Q: 中途装卸会影响存档吗？ / Safe to install or uninstall mid-save?**
  - 不会。去抖动 Buff 为非持久化（`is_persistent="false"`），删掉 `Mods/arrow_arc` 即可卸载，不留残留。
  - *Yes. The sway buff is `is_persistent="false"`. Delete `Mods/arrow_arc` to uninstall cleanly.*
- **Q: 为什么要分 `-ZH.zip` 和 `-EN.zip`？ / Why separate ZH & EN zips?**
  - KCD2 非中文客户端只加载拉丁字体，中文客户端加载中文字体；选错包会导致文字显示异常。
  - *KCD2 loads Latin-only fonts for non-Chinese clients and CJK fonts for Chinese clients. Pick the matching zip.*
- **Q: `mod.cfg` 里的 `sys_pakPriority = 0` 会影响其他 Mod 吗？ / Does `mod.cfg` affect other mods?**
  - 仅用来读取保存后的 `Data/scripts/arrow_arc/live_cfg.txt`，不影响普通 `.pak` Mod。不打算保存自定义配置的话可以删掉 `mod.cfg`。
  - *Only needed to load saved `live_cfg.txt`. It does not affect standard `.pak` mods, and can be deleted if you don't save custom configs.*
- **Q: 支持 Mod 管理器吗？ / Compatible with Vortex / Mod Managers?**
  - 支持，压缩包顶层就是标准 `arrow_arc/mod.manifest` 结构。
  - *Yes. Standard top-level `arrow_arc/` layout.*
- **Q: 双击 `.bat` 时 Windows 提示未知发布者？ / Windows warning when running the `.bat`?**
  - 未签名本地脚本的正常提示，右键用记事本就能看到完整源码（约 50 行，只读 `kcd.log` 写 `live_cfg.txt`）。
  - *Standard SmartScreen warning for unsigned `.bat` files. You can inspect the ~50-line script in Notepad.*
- **Q: 进游戏看不到左上角按钮？ / Button doesn't show up?**
  - 查看 `kcd.log` 里有没有 `[arrow_arc] ========== arrow_arc v1.0.1 loaded ==========`；如果没有，检查是不是多套了一层文件夹（应为 `Mods/arrow_arc/mod.manifest`，不是 `Mods/arrow_arc/arrow_arc/mod.manifest`）。
  - *Check `kcd.log` for `[arrow_arc] ========== arrow_arc v1.0.1 loaded ==========`. Make sure the path is `Mods/arrow_arc/mod.manifest`, not nested twice.*

---

## Credits & License
- Based on **Arrow Arc** (`v1.0.3`, MIT License) by **inkcrow**.
- Licensed under the **MIT License** — see [LICENSE](LICENSE).
