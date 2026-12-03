#!/usr/bin/env python3
"""
Build, verify, and package Arrow Arc Pro v2.7.2 (BOTH ZH & EN editions) for KCD2.
Zero external Python dependencies (Python 3.8+ standard library only).

Usage:
  python tools/build_release.py                       # Build & verify ZH + EN release ZIPs
  python tools/build_release.py --lang zh --install D:/path/to/KingdomComeDeliverance2
"""
import argparse
import pathlib
import re
import shutil
import sys
import tempfile
import xml.etree.ElementTree as ET
import zipfile

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC_DIR   = REPO_ROOT / "src"
OUT_DIR   = REPO_ROOT / "release"
VERSION   = "2.7.2"

sys.path.insert(0, str(REPO_ROOT / "tools"))
import build_scaleform_ui

PAK_FILES = [
    "Libs/Tables/rpg/buff__arrow_arc.xml",
    "Libs/Tables/rpg/rpg_param__arrow_arc.xml",
    "Libs/UI/ArrowArcBtn.gfx",
    "Libs/UI/ArrowArcStudio.gfx",
    "Libs/UI/UIElements/ArrowArcBtn.xml",
    "Libs/UI/UIElements/ArrowArcStudio.xml",
    "Scripts/Mods/arrow_arc.lua",
    "Scripts/arrow_arc/config.lua",
    "Scripts/arrow_arc/core.lua",
    "Scripts/arrow_arc/sway.lua",
    "Scripts/arrow_arc/livecfg.lua",
    "Scripts/arrow_arc/aim.lua",
    "Scripts/arrow_arc/weapon.lua",
    "Scripts/arrow_arc/render.lua",
    "Scripts/arrow_arc/menu.lua",
    "Scripts/arrow_arc/studio_ui.lua",
    "Scripts/arrow_arc/commands.lua",
]


def check_lua_syntax(name: str, src: str):
    i, n = 0, len(src)
    tokens = []
    while i < n:
        c = src[i]
        if c == "-" and i + 1 < n and src[i + 1] == "-":
            if i + 3 < n and src[i + 2] == "[" and src[i + 3] == "[":
                end = src.find("]]", i + 4)
                assert end != -1, f"{name}: unclosed block comment"
                i = end + 2
            else:
                nl = src.find("\n", i + 2)
                i = n if nl == -1 else nl + 1
            continue
        if c in ('"', "'"):
            q = c; i += 1
            while i < n:
                if src[i] == "\\": i += 2; continue
                if src[i] == q: i += 1; break
                assert src[i] != "\n", f"{name}: unclosed string"
                i += 1
            continue
        if c == "[" and i + 1 < n and src[i + 1] == "[":
            end = src.find("]]", i + 2)
            assert end != -1, f"{name}: unclosed long string"
            i = end + 2; continue
        if c in "(){}[]":
            tokens.append(c); i += 1; continue
        if c.isalpha() or c == "_":
            j = i + 1
            while j < n and (src[j].isalnum() or src[j] == "_"): j += 1
            tokens.append(src[i:j]); i = j; continue
        i += 1

    pairs = {"(": ")", "{": "}", "[": "]"}
    delims, blocks = [], []
    prev = None
    for tok in tokens:
        if tok in pairs: delims.append(tok)
        elif tok in (")", "}", "]"):
            assert delims and pairs[delims[-1]] == tok, f"{name}: mismatched {tok}"
            delims.pop()
        elif tok in ("function", "if", "for", "while", "repeat"): blocks.append(tok)
        elif tok == "do":
            if not (blocks and blocks[-1] in ("for", "while")): blocks.append("do")
        elif tok == "end":
            assert blocks and blocks[-1] != "repeat", f"{name}: unexpected end"
            blocks.pop()
        elif tok == "until":
            assert blocks and blocks[-1] == "repeat", f"{name}: unexpected until"
            blocks.pop()
        assert not (tok == "goto" and prev != "."), f"{name}: Lua 5.2+ goto not supported in KCD2 Lua 5.1"
        prev = tok
    assert not delims, f"{name}: unclosed delimiters {delims}"
    assert not blocks, f"{name}: unclosed blocks {blocks}"


def build_edition(lang: str, install_dir: pathlib.Path = None):
    tag = lang.upper()
    print(f"\n=== Building Arrow Arc Pro v{VERSION} ({tag}) ===")
    with tempfile.TemporaryDirectory() as td:
        tmp_src = pathlib.Path(td) / "src"
        shutil.copytree(SRC_DIR, tmp_src)

        # Build localized Scaleform GFX + XMLs into temp tree
        build_scaleform_ui.build_all(lang=lang, out_ui=tmp_src / "Libs" / "UI")

        # Patch UI_LANG in studio_ui.lua
        sui = tmp_src / "Scripts" / "arrow_arc" / "studio_ui.lua"
        sui.write_text(sui.read_text(encoding="utf-8").replace('local UI_LANG = "zh"', f'local UI_LANG = "{lang}"'), encoding="utf-8")

        stage_root = OUT_DIR / f"stage_{lang}"
        stage = stage_root / "arrow_arc"
        if stage_root.exists():
            shutil.rmtree(stage_root)
        (stage / "Data").mkdir(parents=True, exist_ok=True)

        # Pack Data/arrow_arc.pak (KCD2 requires ZIP_STORED)
        pak_path = stage / "Data" / "arrow_arc.pak"
        with zipfile.ZipFile(pak_path, "w", compression=zipfile.ZIP_STORED) as z:
            for rel in PAK_FILES:
                fp = tmp_src / rel
                assert fp.exists(), f"Missing file: {fp}"
                z.write(fp, arcname=rel)

        shutil.copy2(SRC_DIR / "mod.manifest", stage / "mod.manifest")
        shutil.copy2(SRC_DIR / "mod.cfg",      stage / "mod.cfg")
        shutil.copy2(REPO_ROOT / "LICENSE",    stage / "LICENSE")

        if lang == "en":
            bat_name = "Save_InGame_Crosshair.bat"
            shutil.copy2(REPO_ROOT / "tools" / bat_name, stage / bat_name)
            (stage / "README_INSTALL.txt").write_text(
                f"Arrow Arc Pro v{VERSION} (English UI) - Quick Install\r\n"
                "============================================================\r\n"
                "1. Extract the 'arrow_arc' folder into your game's Mods directory:\r\n"
                "   <KingdomComeDeliverance2>\\Mods\\arrow_arc\\\r\n"
                "   (Verify it contains mod.manifest, mod.cfg, and Data\\arrow_arc.pak)\r\n\r\n"
                "2. Launch the game, load a save, press ESC, and click the top-left\r\n"
                "   'Crosshair' filigree button to open the live settings panel.\r\n\r\n"
                "3. To keep your custom crosshair across restarts:\r\n"
                "   Click 'Save Config' in-game -> exit KCD2 -> double-click\r\n"
                "   'Save_InGame_Crosshair.bat' (no Python required).\r\n",
                encoding="utf-8",
            )
        else:
            bat_name = "保存游戏内准星.bat"
            shutil.copy2(REPO_ROOT / "tools" / bat_name, stage / bat_name)
            (stage / "README_安装说明.txt").write_text(
                f"Arrow Arc Pro v{VERSION}（简体中文界面）- 快速安装说明\r\n"
                "============================================================\r\n"
                "1. 将整个 arrow_arc 文件夹解压复制到游戏目录的 Mods 文件夹内：\r\n"
                "   <KingdomComeDeliverance2>\\Mods\\arrow_arc\\\r\n"
                "   （确认路径下有 mod.manifest、mod.cfg 和 Data\\arrow_arc.pak）\r\n\r\n"
                "2. 启动游戏进入存档，按 ESC 暂停 -> 点击左上角「准星设置」打开面板。\r\n"
                "   全程鼠标点击调节，修改实时生效，面板顶部提供 2x 实时准星预览。\r\n\r\n"
                "3. 永久保存自定义准星：\r\n"
                "   在游戏内点「保存配置」-> 退出游戏 -> 双击本目录内的「保存游戏内准星.bat」\r\n"
                "   即可永久生效（纯 Windows PowerShell 实现，无需安装 Python）。\r\n",
                encoding="utf-8",
            )

        # Verify .pak
        lua_files = {}
        with zipfile.ZipFile(pak_path) as z:
            assert z.testzip() is None
            for info in z.infolist():
                assert info.compress_type == zipfile.ZIP_STORED
                raw = z.read(info.filename)
                if info.filename.endswith(".xml"):
                    ET.fromstring(raw)
                elif info.filename.endswith(".gfx"):
                    build_scaleform_ui.verify_cfx(raw, f"{info.filename} ({tag})")
                elif info.filename.endswith(".lua"):
                    txt = raw.decode("utf-8")
                    check_lua_syntax(info.filename, txt)
                    lua_files[info.filename] = txt

        w_slots = set(re.findall(r"SV\(\s*(\d+)", lua_files["Scripts/arrow_arc/weapon.lua"]))
        r_slots = set(re.findall(r"SV\(\s*(\d+)", lua_files["Scripts/arrow_arc/render.lua"]))
        assert not (w_slots & r_slots), f"SV slot collision: {w_slots & r_slots}"

        zip_path = OUT_DIR / f"ArrowArcPro-v{VERSION}-KCD2-{tag}.zip"
        with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as rz:
            for p in sorted(stage.rglob("*")):
                if p.is_file():
                    rz.write(p, arcname=p.relative_to(stage_root).as_posix())
        print(f"  [PASS] Built {zip_path.name} ({zip_path.stat().st_size:,} bytes)")

        if install_dir:
            dst = install_dir / "Mods" / "arrow_arc"
            (dst / "Data").mkdir(parents=True, exist_ok=True)
            shutil.copy2(stage / "mod.manifest", dst / "mod.manifest")
            shutil.copy2(stage / "mod.cfg",      dst / "mod.cfg")
            shutil.copy2(stage / "LICENSE",      dst / "LICENSE")
            shutil.copy2(stage / bat_name,       dst / bat_name)
            shutil.copy2(pak_path,               dst / "Data" / "arrow_arc.pak")
            print(f"  [PASS] Installed ({tag}) -> {dst}")

        shutil.rmtree(stage_root)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--lang", choices=["all", "zh", "en"], default="all")
    ap.add_argument("--install", type=pathlib.Path, default=None, help="Install into <KCD2_DIR>/Mods/arrow_arc")
    args = ap.parse_args()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    if args.lang == "all":
        build_edition("zh", args.install)
        build_edition("en", None)
    else:
        build_edition(args.lang, args.install)
