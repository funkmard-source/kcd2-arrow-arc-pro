# Changelog

## v2.7.2 (2026-12-03)
- Added dual-language release packaging: **ZH (`-ZH.zip`)** for Chinese game fontlibs and **EN (`-EN.zip`)** for English/European Latin game fontlibs (zero missing CJK glyph boxes on non-Chinese KCD2 clients!).
- Fixed Scaleform GFx 3.3 TextField frame-swap drop by tinting a single persistent `DefineEditText` via `CXFORMWITHALPHA` across all button states (Up / Hover / Down / Active).
- Removed redundant middle ON/OFF status text; all toggle buttons, trajectory modes, preview backdrops, and color swatches now show persistent gilded active highlights.
- Fixed exact RGB->Hex precision for preset colors (e.g. `#00FF55`) and removed per-pause log noise.
- Unified all panel rows onto a clean 2-column layout anchored on the left (`x=40..560`).

## v2.7.0 (2026-12-03)
- Upgraded the native Scaleform UI to directly render Warhorse Studios' own medieval heraldic filigree textures (`menu_selector_big_*`, `menu_selector_small_*`, `titleOrnament`, `tooltip_separator`, `menu_hint_line`, `photomode_menu_background`, `dice_frame*`) via Scaleform `Tag 1009` (`DefineExternalImage2`) — zero redistributed game textures.

## v2.6.0 – v2.6.3 (2026-12-02)
- Built a pure Python SWF8 / Scaleform CFX v8 compiler (`tools/build_scaleform_ui.py`) generating a 100% native Exclusive Fullscreen mouse-clickable crosshair studio panel (`ESC` pause menu -> `准星设置` / `Crosshair`) with a live 2x crosshair preview canvas.

## v2.0.0 – v2.3.0 (2026-12-02)
- Added Valorant-style parametric 3D impact crosshair renderer (inner/outer lines, center dot, black outline, 8 colors, 5 presets, live target red highlight, smooth 2m parabolic curve, zero per-frame allocations).
- Added player-only, non-persistent zero aim sway (`buff__arrow_arc.xml`: `was*0, ard=0`, `is_persistent="false"`, `buff_ui_visibility_id="0"`).

## v1.0.3 (Upstream by inkcrow)
- Original `Arrow Arc` ballistics foundation reading weapon muzzle velocity & perks dynamically from KCD2 RPG tables.
