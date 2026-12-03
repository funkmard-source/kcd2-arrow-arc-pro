# Changelog

## v1.0.1 (2026-12-03)
First official release.
- In-game Exclusive Fullscreen mouse settings panel (`ESC` -> top-left `准星设置` / `Crosshair`), no KCSE/MCM required.
- Reuses KCD2's built-in UI textures via Scaleform `Tag 1009` (no vanilla `.dds` files bundled), with a 2x live crosshair preview (Dark / Lite / Wild backgrounds) and persistent active button highlights.
- Customizable 3D impact crosshair: 5 presets, 8 colors, inner/outer lines, center dot, black outline, target/archery-target red highlight, optional distance readout.
- Real-time ballistic trajectory arc for bows, crossbows, and handgonnes (OFF / Solid / Dashed).
- Player-only, non-persistent zero aim sway (`buff__arrow_arc.xml`: `was*0, ard=0`, `is_persistent="false"`).
- Separate **ZH (`-ZH.zip`)** and **EN (`-EN.zip`)** builds matching KCD2's CJK vs. Latin font libraries, each with a zero-Python `.bat` config saver (supports shared read while KCD2 is running).

## Upstream Base
- Built upon **Arrow Arc** (`v1.0.3`, MIT License) by **inkcrow**.
