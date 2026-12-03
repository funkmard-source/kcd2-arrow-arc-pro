# Arrow Arc Pro — 《天国：拯救2》射箭弹道 · 无畏契约式原生准星面板 · 零抖动 Mod

[![Game](https://img.shields.io/badge/Game-Kingdom%20Come%3A%20Deliverance%20II-C9A86A?style=flat-square)](https://www.kingdomcomerpg.com/)
[![Version](https://img.shields.io/badge/Version-v2.7.2-F6E890?style=flat-square)](CHANGELOG.md)
[![Fullscreen UI](https://img.shields.io/badge/UI-Native%20Scaleform%20Fullscreen-2E2518?style=flat-square)](#)
[![Editions](https://img.shields.io/badge/UI%20Languages-ZH%20%2B%20EN-8A7243?style=flat-square)](#安装方法--installation)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)

[中文说明](#中文说明) | [English README](#english-readme) | [常见问题 FAQ](#常见问题--faq)

![Arrow Arc Pro Native KCD2 Filigree UI Preview](docs/preview.png)

---

## 中文说明

专为 **《天国：拯救2》（Kingdom Come: Deliverance II，支持 1.x 全版本，实测 1.5.6）** 打造的弓 / 弩 / 火枪全方位射箭优化 Mod：

### 核心特性
- **独占全屏原生鼠标调参面板（零前置！）**
  - **无需 KCSE、无需 MCM、无需无边框窗口、无需任何外部悬浮窗**，直接运行在游戏内置 DX12 Scaleform 引擎中，**100% 独占全屏原生鼠标点击调节**。
  - **直接通过 Scaleform `Tag 1009` 引用游戏本体原版中世纪 UI 美术资源**（三叉鎏金纹章花边、手绘波希米亚卷草纹、做旧金线与切角八边形画框，Mod 包内不含任何提取的本体贴图），完美融入 ESC 暂停菜单。
  - 面板位于屏幕**左侧**，与右侧 ESC 暂停/设置菜单彻底错开；全分辨率自动等比适配（1080p / 2K / 4K / 21:9 带鱼屏）。
  - 顶部内置 **2x 实时准星预览画布**（支持 **暗 / 亮 / 草** 三种背景），所有开关、色块、线型均支持**选中即常亮**的鎏金状态反馈，改动立即同步游戏内 3D 准星。
- **无畏契约（Valorant）式精细准星系统**
  - **5 套一键预设**（默认 9px 亮黄实心交叉十字、TenZ 镂空、狙击中心点、双层战术、亮绿描边）+ **8 种高对比度准星色块**。
  - 自由定制：**内线**（开关 / 长度 / 厚度 / 偏移 `0 = 实心交叉` / 透明度）、**黑色轮廓描边**、**中心点**（开关 / 大小）、**外线**（开关 / 长度 / 偏移）。
  - **智能锁敌变红**：准星指向活体敌人/猎物或箭靶时自动切换醒目高亮红，支持落点距离实时读数。
- **真实物理弹道抛物线**
  - 自动读取当前弓 / 弩 / 火枪的武器面板威力、技能与 Perk 加成计算真实初速度，实时绘制平滑预测抛物线（支持 **关 / 实线 / 虚线**），天然兼容其他武器数值平衡 Mod。
- **玩家专属「零瞄准抖动」（不污染存档、不影响 NPC）**
  - 通过非持久化隐藏 Buff（`was*0, ard=0`，`is_persistent="false"`，`buff_ui_visibility_id="0"`）仅作用于玩家本人，面板内一键开关，随时卸载无残留。

### 安装方法 / Installation

请在右侧 **[Releases](../../releases)** 按你的**游戏界面语言**二选一（因为 KCD2 英文/中文客户端加载的字体库不同）：

| 压缩包 | 适用游戏语言 |
|---|---|
| **`ArrowArcPro-v2.7.2-KCD2-ZH.zip`** | 简体中文 / 繁體中文 游戏界面 |
| **`ArrowArcPro-v2.7.2-KCD2-EN.zip`** | English / 德 / 法 / 西 / 波 / 捷等非中文游戏界面 |

1. 下载对应压缩包，将里面的整个 **`arrow_arc`** 文件夹解压复制到游戏根目录的 `Mods` 文件夹下：
   ```text
   <游戏目录>/KingdomComeDeliverance2/Mods/arrow_arc/
   ├── mod.manifest
   ├── mod.cfg
   ├── 保存游戏内准星.bat   (英文版为 Save_InGame_Crosshair.bat)
   └── Data/
       └── arrow_arc.pak
   ```
2. 启动游戏进入存档后按 **`ESC`** 暂停，点击屏幕**左上角**的原版花边按钮 **`准星设置`**（英文版为 **`Crosshair`**）即可调参。

### 永久保存你在游戏内调好的准星
由于 KCD2 Lua 沙盒限制游戏内直接写文件，本 Mod 提供**零 Python 依赖**的一键持久化脚本：
1. 在游戏内调好准星后点击面板左下角 **`保存配置`**（每次微调也会自动写快照到 `kcd.log`）。
2. 双击 `Mods/arrow_arc/` 目录内的 **`保存游戏内准星.bat`**（支持游戏运行中切出或退出游戏后运行；调用 Windows 自带 PowerShell 共享只读 `kcd.log` 并写入 `Data/scripts/arrow_arc/live_cfg.txt`）。
3. 下次启动游戏即可自动加载你保存的专属准星配置！

### 控制台命令（可选，需启动项 `-devmode`）
按 `~` 打开控制台可使用以下命令：
- `aa_toggle` — 总开关（抛物线 + 准星 + 零抖动）
- `aa_studio` — 直接呼出原生鼠标准星面板
- `aa_sway` — 开关零抖动
- `aa_line` / `aa_style` — 开关抛物线 / 切换实线与虚线
- `aa_mark` / `aa_dist` / `aa_target` / `aa_size` — 开关准星 / 距离 / 锁敌变红 / 缩放倍率
- `aa_save` — 手动将当前配置写入 `kcd.log`
- `aa_status` / `aa_diag` / `aa_hud` — 查看运行状态、自检信息或诊断 HUD

### 从源码自行构建（开发者）
仅需 Python 3.8+（**零第三方依赖**），仓库内置纯 Python Scaleform CFX v8 二进制编译器与 XML/Lua 5.1 校验器：
```bash
# 同时构建并校验中文版 (ZH) 与英文版 (EN) 发布包：
python tools/build_release.py --lang all

# 单独构建并直接安装到游戏目录：
python tools/build_release.py --lang zh --install "D:/SteamLibrary/steamapps/common/KingdomComeDeliverance2"
```

---

## English README

**Arrow Arc Pro** is an all-in-one archery enhancement mod for **Kingdom Come: Deliverance II** (supports all `1.*` versions, tested on `1.5.6`), combining real-physics ballistic trajectories, a Valorant-style customizable 3D impact crosshair, player-only zero aim sway, and a **100% native Exclusive Fullscreen Scaleform mouse settings panel** styled with official KCD2 medieval heraldic filigree.

### Key Features
- **Native Exclusive Fullscreen Mouse UI (Zero Dependencies)**
  - Runs natively inside KCD2's own DX12 Scaleform engine — **no KCSE, no MCM, no Borderless Windowed mode, no external overlay required**.
  - Directly references KCD2's official medieval filigree textures (`menu_selector_big_*`, `menu_selector_small_*`, `titleOrnament`, `tooltip_separator`, `dice_frame*`) via Scaleform `Tag 1009` (`DefineExternalImage2`) — zero redistributed vanilla textures.
  - Left-aligned (`x=40..560`) so it never overlaps KCD2's right-side pause/settings menus; scales cleanly across 1080p, 1440p, 4K, and 21:9 ultrawide monitors.
  - Built-in **live 2x crosshair preview canvas** (Dark / Light / Grass backdrops) with persistent gilded active states on all toggles and swatches.
- **Valorant-Style Parametric 3D Impact Crosshair**
  - **5 one-click presets** + **8 high-visibility color swatches**.
  - Tune Inner Lines (toggle / length / thickness / offset `0 = solid +` / opacity), black outline, center dot, and outer lines in real time.
  - Live red highlight when aiming at living targets or archery targets, plus optional impact distance readout.
- **Dynamic Real-Physics Ballistics**
  - Reads muzzle velocity, perks, and RPG parameters directly from game tables for bows, crossbows, and handgonnes (compatible with balance mods). Toggleable **OFF / Solid / Dashed** arc.
- **Player-Only Zero Aim Sway (Save-Safe)**
  - Hidden, non-persistent player-only buff (`was*0, ard=0`, `is_persistent="false"`). Zero NPC impact, zero save pollution, toggleable anytime, safe to install/uninstall mid-save.

### Quick Install (English / Non-Chinese KCD2 Clients)
1. Download **`ArrowArcPro-v2.7.2-KCD2-EN.zip`** from **[Releases](../../releases)** (use `-ZH.zip` only if your game UI language is Chinese, because KCD2 loads separate Latin vs. CJK font libraries).
2. Extract the `arrow_arc` folder into `<KingdomComeDeliverance2>/Mods/` so you have `<KCD2>/Mods/arrow_arc/Data/arrow_arc.pak`.
3. Load a save, press **`ESC`**, and click the top-left **`Crosshair`** filigree button.
4. *(Optional)* To persist your custom crosshair across restarts, click **`Save Config`** in-game, then double-click `Mods/arrow_arc/Save_InGame_Crosshair.bat` (uses built-in Windows PowerShell with shared file read — works both after exiting KCD2 and while Alt-Tabbed; no Python needed).

### Console Commands & Building from Source
- Optional console commands (`-devmode`, press `~`): `aa_toggle`, `aa_studio`, `aa_sway`, `aa_line`, `aa_style`, `aa_mark`, `aa_dist`, `aa_target`, `aa_size`, `aa_save`, `aa_status`, `aa_diag`, `aa_hud`.
- Build both ZH & EN release archives from source (Python 3.8+, zero third-party packages):
  ```bash
  python tools/build_release.py --lang all
  ```

---

## 常见问题 / FAQ

- **Q: 中途安装或卸载会损坏存档吗？ / Is it safe to install or uninstall mid-playthrough?**
  - **完全安全 / 100% safe.** 防抖 Buff 设为 `is_persistent="false"`，退出或卸载后不留任何数据在存档里；直接删除 `Mods/arrow_arc` 文件夹即可干净卸载。
  - *The zero-sway buff is `is_persistent="false"` and leaves zero data in saves. Delete `Mods/arrow_arc` at any time for a clean uninstall.*
- **Q: 为什么中文游戏和英文游戏要分开下载 `-ZH.zip` 和 `-EN.zip`？ / Why separate ZH & EN downloads?**
  - KCD2 的 `fontconfig.xml` 在非中文模式下只加载拉丁字体 `Kingdom Come Regular`（不含汉字字形），使用对应语言包可保证字体 100% 清晰无方框。
  - *KCD2 loads a Latin-only font (`Kingdom Come Regular`) in English/European UI modes and a CJK font in Chinese modes. Using the matching edition guarantees crisp text with zero missing glyphs.*
- **Q: `mod.cfg` 里的 `sys_pakPriority = 0` 会影响其他 Mod 吗？ / Does `mod.cfg` affect other mods?**
  - 仅用于确保散落文件 `Data/scripts/arrow_arc/live_cfg.txt` 生效，不影响任何正常打包的 `.pak` Mod。如不需要保存自定义配置，删掉 `mod.cfg` 也不影响游戏内面板使用。
  - *It only allows the loose `live_cfg.txt` override to be read. It does not interfere with normal `.pak` mods, and you may safely delete `mod.cfg` if you don't need saved config persistence.*
- **Q: 支持 Vortex 或 Mod 管理器吗？ / Compatible with Vortex / Mod Managers?**
  - 压缩包顶层即标准 `arrow_arc/mod.manifest` + `arrow_arc/Data/arrow_arc.pak` 结构，手动解压与主流 Mod 管理器均兼容。
  - *Yes — the release ZIP ships with the standard top-level `arrow_arc/` layout compatible with manual extraction and standard mod managers.*
- **Q: 点保存 `.bat` 脚本时 Windows 弹窗提示未知发布者？ / Windows SmartScreen warning on the `.bat` script?**
  - 属于 Windows 对本地未签名 `.bat` 脚本的常规提示，右键可用记事本检查源码（仅约 50 行纯明文读取 `kcd.log` 写 `live_cfg.txt`，支持游戏运行中或退出后直接保存），放心运行。
  - *Standard Windows prompt for unsigned `.bat` files. You can open it in Notepad to inspect the ~50-line plaintext script that reads `kcd.log` and writes `live_cfg.txt` (works both while KCD2 is open and after exit).*
- **Q: 游戏里没看到按钮怎么办？ / Button doesn't appear on the ESC pause menu?**
  - 检查 `KingdomComeDeliverance2/kcd.log` 中是否有 `[arrow_arc] ========== arrow_arc v2.7.2 loaded ==========`；如果没有，请确认路径没有多套一层文件夹（正确路径是 `Mods/arrow_arc/mod.manifest`，而不是 `Mods/arrow_arc/arrow_arc/mod.manifest`）。
  - *Check `kcd.log` for `[arrow_arc] ========== arrow_arc v2.7.2 loaded ==========`. If missing, make sure you didn't nest an extra folder (`Mods/arrow_arc/mod.manifest`, not `Mods/arrow_arc/arrow_arc/mod.manifest`).*

---

## Credits & License
- Built upon the original **Arrow Arc** (`v1.0.3`, MIT License) ballistics foundation by **inkcrow**.
- Released under the **MIT License** — see [LICENSE](LICENSE) for full terms.
