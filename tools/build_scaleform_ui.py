#!/usr/bin/env python3
"""
Generate native KCD2 Scaleform GFx 3.3.94 (CFX v8 / SWF8) UI elements for Arrow Arc Pro v2.7.2:
  1. Libs/UI/ArrowArcBtn.gfx + Libs/UI/UIElements/ArrowArcBtn.xml
     - Top-left ESC pause menu button ('准星设置') using Warhorse Studios' native
       3-piece gilded heraldic filigree banner (menu_selector_big_left/middle/right.dds).
  2. Libs/UI/ArrowArcStudio.gfx + Libs/UI/UIElements/ArrowArcStudio.xml
     - Left-side native KCD2 medieval dark-gold crosshair settings panel featuring:
       * Persistent active-state highlighting on ALL toggles ('关'/'开'), trajectory selector
         ('关'/'实线'/'虚线'), preview backdrop ('暗'/'亮'/'草'), and 8 color swatches —
         active option stays illuminated in full KCD2 gilded filigree (Frame 4/5) with zero
         redundant separate status text!
       * Razor-sharp 2-column layout (OX+248..OX+500 aligned across every single control row).
       * Official Warhorse Studios DDS textures via Tag 1009 (titleOrnament, tooltip_separator,
         menu_hint_line, photomode_menu_background, menu_selector_*, dice_frame*).
"""
import pathlib
import struct
import zlib

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_UI = REPO_ROOT / "src" / "Libs" / "UI"
OUT_ELEM = OUT_UI / "UIElements"

SWATCH_HEXES = [
    "#FFF014", "#00FFFF", "#00FF55", "#FFFFFF",
    "#FF3829", "#FF4FD8", "#FF9900", "#A8FF00",
]

# Native KCD2 Medieval Obsidian & Antique-Gold Palette
COL_PANEL_BG    = "#0D0B09"
COL_ROW_ALT     = "#1B1611"
COL_VAL_BG      = "#090806"
COL_FRAME       = "#735E38"
COL_DIVIDER     = "#473A24"
COL_GOLD        = "#F6E890"
COL_GOLD_MUTE   = "#C9A86A"
COL_IVORY       = "#EAE2D0"
COL_INACTIVE    = "#B5AC9B"
COL_MUTED       = "#9E9480"
COL_INK_DARK    = "#140F0A"

KCD2_TEXTURES = {
    "big_l":    (77,   128, "Textures/menu_selector_big_left",          "Textures/menu_selector_big_left.dds"),
    "big_m":    (72,   128, "Textures/menu_selector_big_middle",        "Textures/menu_selector_big_middle.dds"),
    "big_r":    (78,   128, "Textures/menu_selector_big_right",         "Textures/menu_selector_big_right.dds"),
    "sml_l":    (77,    94, "Textures/menu_selector_small_fancy_left",  "Textures/menu_selector_small_fancy_left.dds"),
    "sml_m":    (72,    94, "Textures/menu_selector_small_middle",      "Textures/menu_selector_small_middle.dds"),
    "sml_r":    (40,    94, "Textures/menu_selector_small_simple_right","Textures/menu_selector_small_simple_right.dds"),
    "sep":      (512,   11, "Textures/tooltip_separator",               "Textures/tooltip_separator.dds"),
    "hline":    (1024,  16, "Textures/menu_hint_line",                  "Textures/menu_hint_line.dds"),
    "pm_bg":    (512, 1024, "Textures/photomode_menu_background",       "Textures/photomode_menu_background.dds"),
    "title_o":  (125,   64, "Textures/Dynamic/titleOrnament",           "Textures/Dynamic/titleOrnament.dds"),
    "dice_w":   (64,    64, "Textures/Dynamic/dice_frame",              "Textures/Dynamic/dice_frame.dds"),
    "dice_y":   (64,    64, "Textures/Dynamic/dice_frame_yellow",       "Textures/Dynamic/dice_frame_yellow.dds"),
}

# CXFORMWITHALPHA multipliers (256 = 1.0)
CX_FULL       = (256, 256, 256, 256)
CX_IDLE_BIG   = (212, 190, 146,  72)  # ~28% bronze silhouette on big action buttons
CX_IDLE_SML   = (206, 184, 140,  56)  # ~22% bronze silhouette on normal small buttons
CX_TOG_OFF    = (188, 168, 130,  40)  # ~16% clearly inactive toggle silhouette
CX_TOG_HOVER  = (236, 214, 166, 148)  # ~58% warm hover preview on inactive toggle
CX_DOWN_GOLD  = (232, 210, 164, 256)  # warm pressed gold
CX_DIM_FRAME  = (210, 200, 182, 150)  # subtle inactive octagonal frame
CX_HOV_FRAME  = (256, 248, 224, 256)  # bright hovered octagonal frame
CX_BG_SOFT    = (256, 256, 256, 150)
CX_SEP_SOFT   = (240, 224, 184, 215)
CX_HIDDEN     = (256, 256, 256,   0)  # alpha=0 (clean hide without Remove/Replace)


def hex_cx(hex_str: str, alpha_256: int = 256) -> tuple:
    """Convert '#RRGGBB' to CXFORMWITHALPHA multiplier tuple for tinting #FFFFFF text/shapes."""
    h = hex_str.lstrip("#")
    r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    return (256 if r == 255 else r, 256 if g == 255 else g, 256 if b == 255 else b, alpha_256)


# ---------------------------------------------------------------------------
# Low-level SWF8 Bit, Tag & AS2 Bytecode Writers
# ---------------------------------------------------------------------------
class BitWriter:
    def __init__(self):
        self._buf = bytearray()
        self._cur = 0
        self._nbits = 0

    def write_ub(self, val: int, nbits: int):
        for i in range(nbits - 1, -1, -1):
            bit = (val >> i) & 1
            self._cur = (self._cur << 1) | bit
            self._nbits += 1
            if self._nbits == 8:
                self._buf.append(self._cur)
                self._cur = 0
                self._nbits = 0

    def write_sb(self, val: int, nbits: int):
        if val < 0:
            val = (1 << nbits) + val
        self.write_ub(val, nbits)

    def align(self):
        if self._nbits > 0:
            self._cur <<= (8 - self._nbits)
            self._buf.append(self._cur)
            self._cur = 0
            self._nbits = 0

    def bytes(self) -> bytes:
        self.align()
        return bytes(self._buf)


def sb_bits(*vals) -> int:
    m = max(abs(v) for v in vals) if vals else 0
    if m == 0:
        return 1
    b = m.bit_length() + 1
    for v in vals:
        while not (-(1 << (b - 1)) <= v <= (1 << (b - 1)) - 1):
            b += 1
    return b


def encode_rect(x1_px: float, x2_px: float, y1_px: float, y2_px: float) -> bytes:
    x1, x2 = int(round(x1_px * 20)), int(round(x2_px * 20))
    y1, y2 = int(round(y1_px * 20)), int(round(y2_px * 20))
    nb = sb_bits(x1, x2, y1, y2)
    bw = BitWriter()
    bw.write_ub(nb, 5)
    bw.write_sb(x1, nb)
    bw.write_sb(x2, nb)
    bw.write_sb(y1, nb)
    bw.write_sb(y2, nb)
    return bw.bytes()


def encode_matrix(tx_px: float = 0.0, ty_px: float = 0.0,
                  sx: float = None, sy: float = None) -> bytes:
    tx, ty = int(round(tx_px * 20)), int(round(ty_px * 20))
    bw = BitWriter()
    if sx is not None and sy is not None:
        sxi = int(round(sx * 65536.0))
        syi = int(round(sy * 65536.0))
        snb = sb_bits(sxi, syi)
        bw.write_ub(1, 1)
        bw.write_ub(snb, 5)
        bw.write_sb(sxi, snb)
        bw.write_sb(syi, snb)
    else:
        bw.write_ub(0, 1)
    bw.write_ub(0, 1)
    if tx == 0 and ty == 0:
        bw.write_ub(0, 5)
    else:
        nb = sb_bits(tx, ty)
        bw.write_ub(nb, 5)
        bw.write_sb(tx, nb)
        bw.write_sb(ty, nb)
    return bw.bytes()


def encode_cxform_alpha(rgba_mult: tuple) -> bytes:
    r, g, b, a = rgba_mult
    nb = sb_bits(r, g, b, a)
    bw = BitWriter()
    bw.write_ub(0, 1)  # HasAddTerms = 0
    bw.write_ub(1, 1)  # HasMultTerms = 1
    bw.write_ub(nb, 4)
    bw.write_sb(r, nb)
    bw.write_sb(g, nb)
    bw.write_sb(b, nb)
    bw.write_sb(a, nb)
    return bw.bytes()


def make_tag(code: int, payload: bytes) -> bytes:
    n = len(payload)
    if n < 63 and code not in (2, 12, 22, 32, 34, 37, 39, 56, 71, 1009):
        return struct.pack("<H", (code << 6) | n) + payload
    return struct.pack("<HI", (code << 6) | 0x3F, n) + payload


def hex_rgba(hex_str: str, alpha: int = 255):
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def tag_exporter_info(swf_name: str) -> bytes:
    name_b = swf_name.encode("ascii")
    payload = struct.pack("<HIHBB", 0x036F, 0x00000000, 0x000E, 0, len(name_b)) + name_b + struct.pack("<H", 0)
    return make_tag(1000, payload)


def tag_file_attributes() -> bytes:
    return make_tag(69, struct.pack("<I", 0))


def tag_bg_color(r: int, g: int, b: int) -> bytes:
    return make_tag(9, bytes([r, g, b]))


def tag_import_default_font(font_id: int) -> bytes:
    payload = b"gfxfontlib.gfx\x00\x01\x00" + struct.pack("<HH", 1, font_id) + b"DefaultFont\x00"
    return make_tag(71, payload)


def tag_external_image2(char_id: int, target_w: int, target_h: int,
                        export_name: str, file_name: str) -> bytes:
    en_b = export_name.encode("ascii")
    fn_b = file_name.encode("ascii")
    payload = (
        struct.pack("<IHHHB", char_id, 0x000E, target_w, target_h, len(en_b))
        + en_b + bytes([len(fn_b)]) + fn_b + b"\x00"
    )
    return make_tag(1009, payload)


def tag_export_asset(char_id: int, export_name: str) -> bytes:
    return make_tag(56, struct.pack("<HH", 1, char_id) + export_name.encode("ascii") + b"\x00")


def _encode_clockwise_rect_records(x1: int, y1: int, w: int, h: int, has_line: bool) -> bytes:
    x2 = x1 + w
    bw = BitWriter()
    bw.write_ub(0, 1)
    bw.write_ub(0, 1)
    bw.write_ub(1 if has_line else 0, 1)
    bw.write_ub(1, 1)  # StateFillStyle1 = 1
    bw.write_ub(0, 1)
    bw.write_ub(1, 1)  # StateMoveTo = 1
    mb = max(2, sb_bits(x2, y1))
    bw.write_ub(mb, 5)
    bw.write_sb(x2, mb)
    bw.write_sb(y1, mb)
    bw.write_ub(1, 1)
    if has_line:
        bw.write_ub(1, 1)

    def straight_edge(dx, dy):
        bw.write_ub(1, 1)
        bw.write_ub(1, 1)
        nb = max(2, sb_bits(dx, dy))
        bw.write_ub(nb - 2, 4)
        if dx != 0 and dy == 0:
            bw.write_ub(0, 1); bw.write_ub(0, 1); bw.write_sb(dx, nb)
        elif dx == 0 and dy != 0:
            bw.write_ub(0, 1); bw.write_ub(1, 1); bw.write_sb(dy, nb)
        else:
            bw.write_ub(1, 1); bw.write_sb(dx, nb); bw.write_sb(dy, nb)

    straight_edge(0, h)
    straight_edge(-w, 0)
    straight_edge(0, -h)
    straight_edge(w, 0)
    bw.write_ub(0, 6)
    return bw.bytes()


def tag_define_rect_shape(char_id: int, w_px: float, h_px: float,
                          fill_rgba: tuple, border_rgba: tuple = None, border_px: float = 1.0,
                          x1_px: float = 0.0, y1_px: float = 0.0) -> bytes:
    x1, y1 = int(round(x1_px * 20)), int(round(y1_px * 20))
    w, h = int(round(w_px * 20)), int(round(h_px * 20))
    out = bytearray()
    out += struct.pack("<H", char_id)
    out += encode_rect(x1_px, x1_px + w_px, y1_px, y1_px + h_px)
    out += bytes([1, 0x00, fill_rgba[0], fill_rgba[1], fill_rgba[2], fill_rgba[3]])
    if border_rgba is not None:
        bw_tw = max(20, int(round(border_px * 20)))
        out += bytes([1]) + struct.pack("<H", bw_tw) + bytes(border_rgba)
        line_bits = 1
    else:
        out += bytes([0])
        line_bits = 0
    out += bytes([(1 << 4) | line_bits])
    out += _encode_clockwise_rect_records(x1, y1, w, h, has_line=(border_rgba is not None))
    return make_tag(32, bytes(out))


def tag_define_bitmap_rect(char_id: int, bmp_id: int, tex_w: int, tex_h: int,
                           w_px: float, h_px: float, x1_px: float = 0.0, y1_px: float = 0.0) -> bytes:
    x1, y1 = int(round(x1_px * 20)), int(round(y1_px * 20))
    w, h = int(round(w_px * 20)), int(round(h_px * 20))
    sx = 20.0 * (w_px / float(tex_w))
    sy = 20.0 * (h_px / float(tex_h))
    out = bytearray()
    out += struct.pack("<H", char_id)
    out += encode_rect(x1_px, x1_px + w_px, y1_px, y1_px + h_px)
    out += bytes([1, 0x41]) + struct.pack("<H", bmp_id) + encode_matrix(x1_px, y1_px, sx=sx, sy=sy)
    out += bytes([0, 0x10])
    out += _encode_clockwise_rect_records(x1, y1, w, h, has_line=False)
    return make_tag(32, bytes(out))


def tag_define_edit_text(char_id: int, w_px: float, h_px: float, font_id: int,
                         font_px: float, rgba: tuple, text: str = "",
                         var_name: str = "", align: int = 0) -> bytes:
    out = bytearray()
    out += struct.pack("<H", char_id)
    out += encode_rect(0, w_px, 0, h_px)
    b1 = (1 << 7) | (0 << 6) | (0 << 5) | (0 << 4) | (1 << 3) | (1 << 2) | (0 << 1) | 1
    b2 = (0 << 7) | (0 << 6) | (1 << 5) | (1 << 4) | (0 << 3) | (0 << 2) | (0 << 1) | 1
    out += bytes([b1, b2])
    out += struct.pack("<HH", font_id, int(round(font_px * 20)))
    out += bytes(rgba)
    out += struct.pack("<BHHHh", align, 40, 40, 0, 0)
    out += var_name.encode("utf-8") + b"\x00"
    out += text.encode("utf-8") + b"\x00"
    return make_tag(37, bytes(out))


def tag_place_object2(char_id: int = None, depth: int = 1, x_px: float = 0.0, y_px: float = 0.0,
                      name: str = None, move: bool = False, cxform: tuple = None,
                      has_matrix: bool = True) -> bytes:
    flags = 0
    if move:
        flags |= 0x01
    if char_id is not None:
        flags |= 0x02
    if has_matrix:
        flags |= 0x04
    if cxform is not None:
        flags |= 0x08
    if name:
        flags |= 0x20
    out = bytearray()
    out += struct.pack("<BH", flags, depth)
    if char_id is not None:
        out += struct.pack("<H", char_id)
    if has_matrix:
        out += encode_matrix(x_px, y_px)
    if cxform is not None:
        out += encode_cxform_alpha(cxform)
    if name:
        out += name.encode("ascii") + b"\x00"
    return make_tag(26, bytes(out))


def tag_remove_object2(depth: int) -> bytes:
    """Tag 28 RemoveObject2."""
    return make_tag(28, struct.pack("<H", depth))


def tag_define_sprite(sprite_id: int, frame_char_ids: list) -> bytes:
    inner = bytearray()
    for idx, cid in enumerate(frame_char_ids):
        if idx == 0:
            inner += make_tag(12, b"\x07\x00")
            inner += tag_place_object2(cid, 1, 0.0, 0.0, move=False)
        else:
            inner += tag_remove_object2(1)
            inner += tag_place_object2(cid, 1, 0.0, 0.0, move=False)
        inner += make_tag(1, b"")
    inner += make_tag(0, b"")
    return make_tag(39, struct.pack("<HH", sprite_id, len(frame_char_ids)) + bytes(inner))


def tag_define_sprite_frames(sprite_id: int, frames_tags: list) -> bytes:
    inner = bytearray()
    for idx, ftags in enumerate(frames_tags):
        if idx == 0:
            inner += make_tag(12, b"\x07\x00")
        for t in ftags:
            inner += t
        inner += make_tag(1, b"")
    inner += make_tag(0, b"")
    return make_tag(39, struct.pack("<HH", sprite_id, len(frames_tags)) + bytes(inner))


# ---------------------------------------------------------------------------
# ActionScript 2.0 Bytecode Helpers (Supports both 3-frame buttons & 5-frame persistent toggles!)
#   Frame 1 = Unselected Idle | Frame 2 = Unselected Hover | Frame 3 = Pressed
#   Frame 4 = Selected Active | Frame 5 = Selected Hover
# ---------------------------------------------------------------------------
def as2_push(*items) -> bytes:
    buf = bytearray()
    for kind, val in items:
        if kind == "str":
            buf.append(0x00)
            buf.extend(val.encode("ascii") + b"\x00")
        elif kind == "i32":
            buf.append(0x07)
            buf.extend(struct.pack("<i", val))
        else:
            raise ValueError(f"Unsupported push kind: {kind}")
    return struct.pack("<BH", 0x96, len(buf)) + bytes(buf)


def as2_this_goto_and_stop(frame_num: int) -> bytes:
    return (
        as2_push(("i32", frame_num), ("i32", 1), ("str", "this"))
        + b"\x1C"
        + as2_push(("str", "gotoAndStop"))
        + b"\x52"
        + b"\x17"
    )


def as2_this_cf_lt_4() -> bytes:
    """Push boolean (this._currentframe < 4) onto stack."""
    return (
        as2_push(("str", "this")) + b"\x1C"
        + as2_push(("str", "_currentframe")) + b"\x4E"
        + as2_push(("i32", 4))
        + b"\x48"  # ActionLess2: (this._currentframe < 4)
    )


def as2_if_cf_lt_4(then_bc: bytes, else_bc: bytes = b"") -> bytes:
    """Emit: if (this._currentframe < 4) { then_bc } else { else_bc }"""
    if not else_bc:
        return (
            as2_this_cf_lt_4()
            + b"\x12"  # ActionNot
            + struct.pack("<BHh", 0x9D, 2, len(then_bc))  # ActionIf -> skip then_bc
            + then_bc
        )
    jump_past_then = struct.pack("<BHh", 0x99, 2, len(then_bc))  # ActionJump
    else_full = else_bc + jump_past_then
    return (
        as2_this_cf_lt_4()
        + struct.pack("<BHh", 0x9D, 2, len(else_full))  # ActionIf -> jump to then_bc
        + else_full
        + then_bc
    )


def as2_external_interface_call_this_name(event_cmd: str) -> bytes:
    return (
        as2_push(("str", "this")) + b"\x1C"
        + as2_push(("str", "_name")) + b"\x4E"
        + as2_push(("str", event_cmd), ("i32", 2), ("str", "flash"))
        + b"\x1C"
        + as2_push(("str", "external")) + b"\x4E"
        + as2_push(("str", "ExternalInterface")) + b"\x4E"
        + as2_push(("str", "call"))
        + b"\x52"
        + b"\x17"
    )


def as2_def_var_fn(var_name: str, body: bytes) -> bytes:
    hdr = b"\x00" + struct.pack("<HH", 0, len(body))
    return (
        as2_push(("str", var_name))
        + struct.pack("<BH", 0x9B, len(hdr)) + hdr + body
        + b"\x1D"
    )


def as2_bind_member(inst_name: str, prop: str, fn_var: str) -> bytes:
    return (
        as2_push(("str", inst_name)) + b"\x1C"
        + as2_push(("str", prop))
        + as2_push(("str", fn_var)) + b"\x1C"
        + b"\x4F"
    )


def build_button_wiring_doaction(btn_inst_names: list, event_cmd: str = "onBtn") -> bytes:
    """Wire all buttons with hover/press/release + persistent Frame 4/5 selected state preservation!"""
    bc = bytearray()
    bc += b"\x07"  # ActionStop on root

    # Over:  unselected (1..3) -> 2, selected (4..5) -> 5
    bc += as2_def_var_fn("fnOver", as2_if_cf_lt_4(as2_this_goto_and_stop(2), as2_this_goto_and_stop(5)))
    # Out:   unselected (1..3) -> 1, selected (4..5) -> 4 (stays highlighted!)
    bc += as2_def_var_fn("fnOut",  as2_if_cf_lt_4(as2_this_goto_and_stop(1), as2_this_goto_and_stop(4)))
    # Down:  unselected (1..3) -> 3, selected stays 4/5
    bc += as2_def_var_fn("fnDown", as2_if_cf_lt_4(as2_this_goto_and_stop(3)))
    # Up:    if unselected -> 2, THEN call ExternalInterface LAST so Lua GotoAndStop(4/1) always wins!
    bc += as2_def_var_fn("fnUp",   as2_if_cf_lt_4(as2_this_goto_and_stop(2)) + as2_external_interface_call_this_name(event_cmd))

    for inst in btn_inst_names:
        bc += as2_bind_member(inst, "onRollOver",       "fnOver")
        bc += as2_bind_member(inst, "onRollOut",        "fnOut")
        bc += as2_bind_member(inst, "onReleaseOutside", "fnOut")
        bc += as2_bind_member(inst, "onPress",          "fnDown")
        bc += as2_bind_member(inst, "onRelease",        "fnUp")
    bc += b"\x00"
    return make_tag(12, bytes(bc))


# ---------------------------------------------------------------------------
# High-Level Native KCD2 SWF Builder
# ---------------------------------------------------------------------------
class SWFBuilder:
    def __init__(self, swf_name: str, tex_keys: list, width_px: int = 1920,
                 height_px: int = 1080, fps: int = 30, bg_hex: str = "#000000"):
        self.swf_name = swf_name
        self.w = width_px
        self.h = height_px
        self.fps = fps
        self.bg = hex_rgba(bg_hex)[:3]
        self.next_id = 1
        self.next_depth = 1
        self.tags = []
        self.button_names = []
        self.exposed_mcs = []  # (xml_mc_name, instance_name)
        self.tex_ids = {}
        self.shape_cache = {}

        self.tags.append(tag_exporter_info(swf_name))
        self.tags.append(tag_file_attributes())
        self.tags.append(tag_bg_color(*self.bg))
        for tk in tex_keys:
            tw, th, ename, fname = KCD2_TEXTURES[tk]
            tid = self.alloc_id()
            self.tex_ids[tk] = (tid, tw, th)
            self.tags.append(tag_external_image2(tid, tw, th, ename, fname))
            self.tags.append(tag_export_asset(tid, ename))

        self.font_id = self.alloc_id()
        self.tags.append(tag_import_default_font(self.font_id))

    def alloc_id(self) -> int:
        cid = self.next_id
        self.next_id += 1
        return cid

    def alloc_depth(self) -> int:
        d = self.next_depth
        self.next_depth += 1
        return d

    def get_bmp_shape(self, tex_key: str, w: float, h: float) -> int:
        ck = (tex_key, round(w, 2), round(h, 2))
        if ck in self.shape_cache:
            return self.shape_cache[ck]
        tid, tw, th = self.tex_ids[tex_key]
        cid = self.alloc_id()
        self.tags.append(tag_define_bitmap_rect(cid, tid, tw, th, w, h))
        self.shape_cache[ck] = cid
        return cid

    def get_solid_shape(self, w: float, h: float, fill_hex: str, alpha: int = 255,
                        border_hex: str = None, border_alpha: int = 255, border_px: float = 1.0) -> int:
        ck = ("solid", round(w, 2), round(h, 2), fill_hex, alpha, border_hex, border_alpha, border_px)
        if ck in self.shape_cache:
            return self.shape_cache[ck]
        cid = self.alloc_id()
        b_rgba = hex_rgba(border_hex, border_alpha) if border_hex else None
        self.tags.append(tag_define_rect_shape(cid, w, h, hex_rgba(fill_hex, alpha), b_rgba, border_px))
        self.shape_cache[ck] = cid
        return cid

    def add_rect(self, x: float, y: float, w: float, h: float,
                 fill_hex: str, alpha: int = 255, border_hex: str = None, border_alpha: int = 255,
                 border_px: float = 1.0):
        cid = self.get_solid_shape(w, h, fill_hex, alpha, border_hex, border_alpha, border_px)
        self.tags.append(tag_place_object2(cid, self.alloc_depth(), x, y))

    def add_image(self, tex_key: str, x: float, y: float, w: float, h: float, cxform: tuple = None):
        cid = self.get_bmp_shape(tex_key, w, h)
        self.tags.append(tag_place_object2(cid, self.alloc_depth(), x, y, cxform=cxform))

    def add_text(self, x: float, y: float, w: float, h: float, text: str,
                 size_px: float = 15.0, color_hex: str = COL_IVORY, var_name: str = "", align: int = 0):
        cid = self.alloc_id()
        self.tags.append(tag_define_edit_text(
            cid, w, h, self.font_id, size_px, hex_rgba(color_hex, 255),
            text=text, var_name=var_name, align=align
        ))
        self.tags.append(tag_place_object2(cid, self.alloc_depth(), x, y))

    def add_filigree_button(self, x: float, y: float, w: float, h: float, label: str, btn_id: str,
                            style: str = "small", font_px: float = 13.5,
                            idle_cx: tuple = None, idle_text_hex: str = COL_IVORY,
                            hit_alpha: int = 125, toggleable: bool = False):
        """Interactive KCD2 3-slice heraldic filigree button.
        If toggleable=True: builds 5 frames (F1=off, F2=off-hover, F3=down, F4=ACTIVE GOLD, F5=active-hover)
        and exposes MovieClip 'Btn_<btn_id>' in XML so Lua controls persistent active highlighting!
        """
        if style == "big":
            tk_l, tk_m, tk_r = "big_l", "big_m", "big_r"
            lw = round(h * (77.0 / 128.0), 1)
            rw = round(h * (78.0 / 128.0), 1)
            if idle_cx is None:
                idle_cx = CX_IDLE_BIG
        else:
            tk_l, tk_m, tk_r = "sml_l", "sml_m", "sml_r"
            lw = round(min(h * (77.0 / 94.0), w * 0.36), 1)
            rw = round(min(h * (40.0 / 94.0), w * 0.22), 1)
            if idle_cx is None:
                idle_cx = CX_TOG_OFF if toggleable else CX_IDLE_SML

        mw = max(4.0, round(w - lw - rw, 1))
        shp_hit = self.get_solid_shape(w, h, "#0E0B08", alpha=hit_alpha)
        shp_l = self.get_bmp_shape(tk_l, lw, h)
        shp_m = self.get_bmp_shape(tk_m, mw, h)
        shp_r = self.get_bmp_shape(tk_r, rw, h)

        lbl_x = (lw * 0.22) if style == "small" else 0.0
        lbl_w = w - lbl_x
        ty = max(0.0, (h - font_px * 1.40) * 0.5)

        # IMPORTANT Scaleform GFx 3.3 rule: NEVER use PlaceObject2(Move=1, HasCharacter=1) to swap
        # a DefineEditText across frames (GFx drops the TextField on GotoAndStop!).
        # Instead place ONE #FFFFFF DefineEditText on Frame 1 and tint it cleanly via CXFORMWITHALPHA!
        lbl_cid = self.alloc_id()
        self.tags.append(tag_define_edit_text(lbl_cid, lbl_w, h, self.font_id, font_px, (255, 255, 255, 255), text=label, align=2))

        cx_txt_idle = hex_cx(COL_INACTIVE if toggleable else idle_text_hex)
        cx_txt_over = hex_cx(COL_GOLD if toggleable else COL_INK_DARK)
        cx_txt_down = hex_cx(COL_INK_DARK)
        cx_txt_sel  = hex_cx(COL_INK_DARK)
        hover_cx = CX_TOG_HOVER if toggleable else CX_FULL

        f1 = [
            tag_place_object2(shp_hit, 1, 0.0, 0.0, move=False),
            tag_place_object2(shp_l,   2, 0.0, 0.0, move=False, cxform=idle_cx),
            tag_place_object2(shp_m,   3, lw,  0.0, move=False, cxform=idle_cx),
            tag_place_object2(shp_r,   4, lw + mw, 0.0, move=False, cxform=idle_cx),
            tag_place_object2(lbl_cid, 5, lbl_x, ty, move=False, cxform=cx_txt_idle),
        ]
        f2 = [
            tag_place_object2(None, 2, move=True, has_matrix=False, cxform=hover_cx),
            tag_place_object2(None, 3, move=True, has_matrix=False, cxform=hover_cx),
            tag_place_object2(None, 4, move=True, has_matrix=False, cxform=hover_cx),
            tag_place_object2(None, 5, move=True, has_matrix=False, cxform=cx_txt_over),
        ]
        f3 = [
            tag_place_object2(None, 2, move=True, has_matrix=False, cxform=CX_DOWN_GOLD),
            tag_place_object2(None, 3, move=True, has_matrix=False, cxform=CX_DOWN_GOLD),
            tag_place_object2(None, 4, move=True, has_matrix=False, cxform=CX_DOWN_GOLD),
            tag_place_object2(None, 5, move=True, has_matrix=False, cxform=cx_txt_down),
        ]
        frames = [f1, f2, f3]

        if toggleable:
            f4 = [
                tag_place_object2(None, 2, move=True, has_matrix=False, cxform=CX_FULL),
                tag_place_object2(None, 3, move=True, has_matrix=False, cxform=CX_FULL),
                tag_place_object2(None, 4, move=True, has_matrix=False, cxform=CX_FULL),
                tag_place_object2(None, 5, move=True, has_matrix=False, cxform=cx_txt_sel),
            ]
            f5 = [
                tag_place_object2(None, 2, move=True, has_matrix=False, cxform=CX_FULL),
                tag_place_object2(None, 3, move=True, has_matrix=False, cxform=CX_FULL),
                tag_place_object2(None, 4, move=True, has_matrix=False, cxform=CX_FULL),
                tag_place_object2(None, 5, move=True, has_matrix=False, cxform=cx_txt_sel),
            ]
            frames.extend([f4, f5])
            self.exposed_mcs.append(("Btn_" + btn_id, btn_id))

        sid = self.alloc_id()
        self.tags.append(tag_define_sprite_frames(sid, frames))
        self.tags.append(tag_place_object2(sid, self.alloc_depth(), x, y, name=btn_id))
        self.button_names.append(btn_id)

    def add_framed_button(self, x: float, y: float, w: float, h: float, label: str, btn_id: str,
                          fill_hex: str = "#16120E", fill_alpha: int = 225,
                          font_px: float = 15.0, inset_px: float = 4.0, toggleable: bool = False):
        """Interactive button framed in Warhorse's octagonal medieval dice_frame / dice_frame_yellow!
        Uses pure CXFORMWITHALPHA toggling across frames (zero Move+HasCharacter swaps!).
        """
        shp_hit  = self.get_solid_shape(w, h, "#000000", alpha=1)
        shp_fill = self.get_solid_shape(max(4.0, w - inset_px * 2), max(4.0, h - inset_px * 2), fill_hex, alpha=fill_alpha)
        shp_fw   = self.get_bmp_shape("dice_w", w, h)
        shp_fy   = self.get_bmp_shape("dice_y", w, h)

        # Depth 3 = silver dice_frame, Depth 4 = gold dice_frame_yellow (toggled via alpha)
        f1 = [
            tag_place_object2(shp_hit,  1, 0.0, 0.0, move=False),
            tag_place_object2(shp_fill, 2, inset_px, inset_px, move=False),
            tag_place_object2(shp_fw,   3, 0.0, 0.0, move=False, cxform=CX_DIM_FRAME),
            tag_place_object2(shp_fy,   4, 0.0, 0.0, move=False, cxform=CX_HIDDEN),
        ]
        f2 = [
            tag_place_object2(None, 3, move=True, has_matrix=False, cxform=CX_HOV_FRAME if toggleable else CX_HIDDEN),
            tag_place_object2(None, 4, move=True, has_matrix=False, cxform=CX_HIDDEN if toggleable else CX_FULL),
        ]
        f3 = [
            tag_place_object2(None, 3, move=True, has_matrix=False, cxform=CX_HIDDEN),
            tag_place_object2(None, 4, move=True, has_matrix=False, cxform=CX_DOWN_GOLD),
        ]

        frames = [f1, f2, f3]
        if toggleable:
            f4 = [
                tag_place_object2(None, 3, move=True, has_matrix=False, cxform=CX_HIDDEN),
                tag_place_object2(None, 4, move=True, has_matrix=False, cxform=CX_FULL),
            ]
            f5 = [
                tag_place_object2(None, 3, move=True, has_matrix=False, cxform=CX_HIDDEN),
                tag_place_object2(None, 4, move=True, has_matrix=False, cxform=CX_FULL),
            ]
            frames.extend([f4, f5])
            self.exposed_mcs.append(("Btn_" + btn_id, btn_id))

        if label:
            ty = max(0.0, (h - font_px * 1.42) * 0.5)
            lbl_cid = self.alloc_id()
            self.tags.append(tag_define_edit_text(lbl_cid, w, h, self.font_id, font_px, (255, 255, 255, 255), text=label, align=2))
            f1.append(tag_place_object2(lbl_cid, 5, 0.0, ty, move=False, cxform=hex_cx(COL_INACTIVE if toggleable else COL_IVORY)))
            f2.append(tag_place_object2(None, 5, move=True, has_matrix=False, cxform=hex_cx(COL_IVORY if toggleable else COL_GOLD)))
            f3.append(tag_place_object2(None, 5, move=True, has_matrix=False, cxform=CX_FULL))
            if toggleable:
                frames[3].append(tag_place_object2(None, 5, move=True, has_matrix=False, cxform=hex_cx(COL_GOLD)))
                frames[4].append(tag_place_object2(None, 5, move=True, has_matrix=False, cxform=CX_FULL))

        sid = self.alloc_id()
        self.tags.append(tag_define_sprite_frames(sid, frames))
        self.tags.append(tag_place_object2(sid, self.alloc_depth(), x, y, name=btn_id))
        self.button_names.append(btn_id)

    def define_unit_color_sprite(self, hex_list: list) -> int:
        frame_cids = []
        for hx in hex_list:
            cid = self.alloc_id()
            self.tags.append(tag_define_rect_shape(
                cid, 10.0, 10.0, hex_rgba(hx, 255), border_rgba=None, x1_px=-5.0, y1_px=-5.0
            ))
            frame_cids.append(cid)
        sid = self.alloc_id()
        self.tags.append(tag_define_sprite(sid, frame_cids))
        return sid

    def define_rect_sprite(self, w: float, h: float, hex_list: list, alpha: int = 255) -> int:
        frame_cids = []
        for hx in hex_list:
            cid = self.alloc_id()
            self.tags.append(tag_define_rect_shape(cid, w, h, hex_rgba(hx, alpha)))
            frame_cids.append(cid)
        sid = self.alloc_id()
        self.tags.append(tag_define_sprite(sid, frame_cids))
        return sid

    def place_mc(self, sprite_id: int, x: float, y: float, instance_name: str, xml_name: str = None):
        self.tags.append(tag_place_object2(sprite_id, self.alloc_depth(), x, y, name=instance_name))
        if xml_name:
            self.exposed_mcs.append((xml_name, instance_name))

    def build_cfx(self) -> bytes:
        body = bytearray()
        body += encode_rect(0, self.w, 0, self.h)
        body += struct.pack("<HH", self.fps << 8, 1)
        for t in self.tags:
            body += t
        if self.button_names:
            body += build_button_wiring_doaction(self.button_names, event_cmd="onBtn")
        body += make_tag(1, b"")
        body += make_tag(0, b"")
        uncomp_len = 8 + len(body)
        comp = zlib.compress(bytes(body), level=6)
        return b"CFX" + bytes([8]) + struct.pack("<I", uncomp_len) + comp


# ---------------------------------------------------------------------------
# Strict SWF8 + Tag 1009 + AS2 Branch Target Verifier
# ---------------------------------------------------------------------------
class _BitReader:
    def __init__(self, data):
        self.data = data; self.bp = 0
    def ub(self, n):
        v = 0
        for _ in range(n):
            b = self.data[self.bp >> 3]
            v = (v << 1) | ((b >> (7 - (self.bp & 7))) & 1)
            self.bp += 1
        return v
    def sb(self, n):
        v = self.ub(n)
        if n > 0 and (v & (1 << (n - 1))): v -= (1 << n)
        return v
    def align(self):
        if self.bp & 7: self.bp += 8 - (self.bp & 7)


def _skip_matrix(data: bytes, pos: int) -> int:
    br = _BitReader(data[pos:])
    if br.ub(1):
        nb = br.ub(5); br.sb(nb); br.sb(nb)
    if br.ub(1):
        nb = br.ub(5); br.sb(nb); br.sb(nb)
    nb = br.ub(5)
    if nb:
        br.sb(nb); br.sb(nb)
    br.align()
    return pos + (br.bp >> 3)


def _verify_shape3(data: bytes, label: str):
    br = _BitReader(data[2:])
    nb = br.ub(5)
    for _ in range(4): br.sb(nb)
    br.align()
    pos = 2 + (br.bp >> 3)
    assert data[pos] == 1; pos += 1
    ftype = data[pos]; pos += 1
    if ftype == 0x00: pos += 4
    elif ftype == 0x41: pos += 2; pos = _skip_matrix(data, pos)
    else: raise AssertionError(f"{label}: bad fill {hex(ftype)}")
    lcnt = data[pos]; pos += 1
    pos += lcnt * 6 + 1
    br2 = _BitReader(data[pos:])
    assert br2.ub(1) == 0
    flags = br2.ub(5)
    assert ((flags >> 2) & 1) == 1 and ((flags >> 1) & 1) == 0


def _verify_as2_stream(data: bytes, label: str, require_end: bool = True) -> int:
    pos = 0
    ops = 0
    saw_end = False
    offsets = set()
    jumps = []
    while pos < len(data):
        offsets.add(pos)
        op = data[pos]; pos += 1
        if op == 0x00:
            saw_end = True
            break
        if op >= 0x80:
            assert pos + 2 <= len(data)
            alen = struct.unpack_from("<H", data, pos)[0]; pos += 2
            assert pos + alen <= len(data)
            arg = data[pos:pos + alen]; pos += alen
            if op in (0x99, 0x9D):
                rel = struct.unpack_from("<h", arg, 0)[0]
                jumps.append(pos + rel)
            elif op == 0x9B:
                nul = arg.index(0)
                _, code_size = struct.unpack_from("<HH", arg, nul + 1)
                assert pos + code_size <= len(data)
                _verify_as2_stream(data[pos:pos + code_size], label + ":fn", require_end=False)
                pos += code_size
        ops += 1
    offsets.add(len(data))
    for tgt in jumps:
        assert tgt in offsets, f"{label}: jump target {tgt} is not an instruction boundary!"
    if require_end:
        assert saw_end and pos == len(data), f"{label}: AS2 missing End"
    else:
        assert pos == len(data), f"{label}: AS2 sub-stream trailing bytes"
    return ops


def verify_cfx(raw: bytes, label: str):
    assert raw[:3] == b"CFX" and raw[3] == 8
    uncomp_len = struct.unpack("<I", raw[4:8])[0]
    body = zlib.decompress(raw[8:])
    assert 8 + len(body) == uncomp_len
    nbits = body[0] >> 3
    pos = ((5 + 4 * nbits) + 7) // 8 + 4
    first_tag = None
    saw_end = False
    ext_imgs = shape3s = sprites = as2_ops = 0
    while pos + 2 <= len(body):
        hdr = struct.unpack("<H", body[pos:pos + 2])[0]; pos += 2
        code, tlen = hdr >> 6, hdr & 0x3F
        if tlen == 0x3F:
            tlen = struct.unpack("<I", body[pos:pos + 4])[0]; pos += 4
        assert pos + tlen <= len(body)
        data = body[pos:pos + tlen]; pos += tlen
        if first_tag is None:
            first_tag = code
        if code == 1009:
            _, fmt, tw, th, elen = struct.unpack_from("<IHHHB", data, 0)
            flen = data[11 + elen]
            assert fmt == 14 and tw > 0 and th > 0 and 12 + elen + flen + 1 == len(data)
            ext_imgs += 1
        elif code == 32:
            _verify_shape3(data, label); shape3s += 1
        elif code == 12:
            as2_ops += _verify_as2_stream(data, label)
            assert b"ExternalInterface" in data
        elif code == 39:
            sid, fcnt = struct.unpack_from("<HH", data, 0)
            ip = 4; sf = 0; se = False
            while ip + 2 <= len(data):
                ih = struct.unpack_from("<H", data, ip)[0]; ip += 2
                ic, il = ih >> 6, ih & 0x3F
                if il == 0x3F: il = struct.unpack_from("<I", data, ip)[0]; ip += 4
                assert ip + il <= len(data)
                if ic == 26:
                    # Guarantee ZERO PlaceObject2(Move=1 & HasCharacter=1) in any sprite!
                    assert (data[ip] & 0x03) != 0x03, f"{label}: sprite {sid} uses Move+HasCharacter!"
                ip += il
                if ic == 1: sf += 1
                if ic == 0: se = True; break
            assert se and ip == len(data) and sf == fcnt
            sprites += 1
        if code == 0:
            saw_end = True
            break
    assert first_tag == 1000 and saw_end and pos == len(body)
    print(f"  [PASS] {label}: CFX v8 + Tag 1000 + {ext_imgs} native DDS + {shape3s} shapes + {sprites} sprites + {as2_ops} AS2 ops ({len(raw)}B)")


# ---------------------------------------------------------------------------
# Localized UI Strings (ZH for Chinese KCD2 fontlib, EN for Latin KCD2 fontlib)
# ---------------------------------------------------------------------------
I18N = {
    "zh": {
        "pause_btn":    "准星设置",
        "title":        "准星与弹道设置",
        "close":        "关闭",
        "preview":      "实时预览 (2x 放大)",
        "bg1": "暗", "bg2": "亮", "bg3": "草", "bg_font": 11.5,
        "presets_lbl":  "快捷预设",
        "presets":      [("交叉9px", "preset_1"), ("镂空", "preset_2"), ("中心点", "preset_3"), ("双层", "preset_4"), ("描边", "preset_5")],
        "color":        "准星颜色",
        "sec_inner":    "内线 · INNER LINES（偏移 0 = 实心交叉十字）",
        "in_show":      "显示内线",
        "in_len":       "内线长度",
        "in_thk":       "内线厚度",
        "in_off":       "内线偏移",
        "in_off_def":   "0.0 px (实交)",
        "in_alp":       "内线透明度",
        "sec_detail":   "中心点 · 描边 · 外线",
        "outline":      "黑色描边",
        "dot_show":     "显示中心点",
        "dot_sz":       "中心点大小",
        "out_show":     "显示外线",
        "out_len":      "外线长度",
        "out_off":      "外线偏移",
        "sec_ballist":  "抛物线与弓箭防抖",
        "traj":         "预测抛物线",
        "traj_off": "关", "traj_solid": "实线", "traj_dashed": "虚线",
        "tgt":          "锁敌变红",
        "dist":         "落点距离",
        "sway":         "消除抖动",
        "off": "关", "on": "开",
        "save":         "保存配置",
        "status_def":   "修改实时生效 · 上方同步预览",
    },
    "en": {
        "pause_btn":    "Crosshair",
        "title":        "Crosshair & Ballistics",
        "close":        "Close",
        "preview":      "Live Preview (2x)",
        "bg1": "Dark", "bg2": "Lite", "bg3": "Wild", "bg_font": 10.5,
        "presets_lbl":  "Quick Presets",
        "presets":      [("9px +", "preset_1"), ("TenZ", "preset_2"), ("Dot", "preset_3"), ("Dual", "preset_4"), ("Green", "preset_5")],
        "color":        "Color",
        "sec_inner":    "INNER LINES  (Offset 0 = Solid Cross)",
        "in_show":      "Show Inner Lines",
        "in_len":       "Inner Length",
        "in_thk":       "Inner Thickness",
        "in_off":       "Inner Offset",
        "in_off_def":   "0.0 px (+)",
        "in_alp":       "Inner Opacity",
        "sec_detail":   "CENTER DOT  -  OUTLINE  -  OUTER LINES",
        "outline":      "Black Outline",
        "dot_show":     "Center Dot",
        "dot_sz":       "Dot Size",
        "out_show":     "Outer Lines",
        "out_len":      "Outer Length",
        "out_off":      "Outer Offset",
        "sec_ballist":  "BALLISTICS & ZERO AIM SWAY",
        "traj":         "Trajectory Arc",
        "traj_off": "OFF", "traj_solid": "Solid", "traj_dashed": "Dashed",
        "tgt":          "Target Red Highlight",
        "dist":         "Distance Label",
        "sway":         "Zero Aim Sway",
        "off": "OFF", "on": "ON",
        "save":         "Save Config",
        "status_def":   "Changes apply live - preview above",
    },
}


# ---------------------------------------------------------------------------
# 1. ArrowArcBtn.gfx — Top-Left Native KCD2 Heraldic Filigree Pause Button
# ---------------------------------------------------------------------------
def build_btn_gfx(lang: str = "zh", out_ui: pathlib.Path = OUT_UI):
    s = I18N[lang]
    out_elem = out_ui / "UIElements"
    swf = SWFBuilder("ArrowArcBtn", ["big_l", "big_m", "big_r", "sep"], 1920, 1080, fps=30)
    BX, BY, BW, BH = 44, 42, 232, 46
    swf.add_image("sep", BX + 18, BY - 3, BW - 36, 7, cxform=(230, 210, 160, 140))
    swf.add_image("sep", BX + 18, BY + BH - 4, BW - 36, 7, cxform=(230, 210, 160, 140))
    swf.add_filigree_button(
        BX, BY, BW, BH, s["pause_btn"], "open_studio",
        style="big", font_px=18.0, idle_cx=CX_IDLE_BIG, idle_text_hex=COL_GOLD, hit_alpha=155
    )
    raw = swf.build_cfx()
    verify_cfx(raw, f"ArrowArcBtn.gfx ({lang})")
    (out_ui / "ArrowArcBtn.gfx").write_bytes(raw)

    xml = """<UIElements name="Menus">
  <UIElement name="ArrowArcBtn" mouseevents="1" cursor="1" controller_input="0" events_exclusive="0">
    <GFx file="ArrowArcBtn.gfx" layer="60">
      <Constraints>
        <Align mode="fullscreen" scale="1" />
      </Constraints>
    </GFx>
    <events>
      <event name="OnBtn" fscommand="onBtn" desc="Open crosshair studio panel">
        <param name="Id" type="string" />
      </event>
    </events>
  </UIElement>
</UIElements>
"""
    (out_elem / "ArrowArcBtn.xml").write_text(xml, encoding="utf-8")


# ---------------------------------------------------------------------------
# 2. ArrowArcStudio.gfx — Native KCD2 Filigree Crosshair Studio (Left Side)
# ---------------------------------------------------------------------------
def build_studio_gfx(lang: str = "zh", out_ui: pathlib.Path = OUT_UI):
    s = I18N[lang]
    out_elem = out_ui / "UIElements"
    OX, OY = 40, 34
    W, H = 520, 1012
    swf = SWFBuilder(
        "ArrowArcStudio",
        ["big_l", "big_m", "big_r", "sml_l", "sml_m", "sml_r",
         "sep", "hline", "pm_bg", "title_o", "dice_w", "dice_y"],
        1920, 1080, fps=30
    )

    # Panel backdrop + Warhorse sidebar gradient + weathered gold top/bottom lines
    swf.add_rect(OX, OY, W, H, COL_PANEL_BG, alpha=232, border_hex=COL_FRAME, border_alpha=200, border_px=1.0)
    swf.add_image("pm_bg", OX + 1, OY + 1, W - 2, H - 2, cxform=CX_BG_SOFT)
    swf.add_image("hline", OX + 4, OY + 2, W - 8, 10)
    swf.add_image("hline", OX + 4, OY + H - 12, W - 8, 10)

    # Header with golden Bohemian acanthus scroll
    swf.add_image("title_o", OX + 14, OY + 15, 72, 36, cxform=(256, 250, 225, 240))
    swf.add_text(OX + 94, OY + 20, 290, 28, s["title"], size_px=18.5, color_hex=COL_GOLD)
    swf.add_filigree_button(
        OX + W - 114, OY + 17, 96, 30, s["close"], "close_studio",
        style="small", font_px=13.5, idle_cx=CX_IDLE_BIG, idle_text_hex=COL_GOLD, hit_alpha=120
    )
    swf.add_image("sep", OX + 12, OY + 54, W - 24, 9, cxform=CX_SEP_SOFT)

    # LIVE 2D CROSSHAIR PREVIEW BOX -> Center CX=300.0, CY=162.0
    PX, PY, PW, PH = OX + 18, OY + 64, W - 36, 128
    CX, CY = PX + PW * 0.5, PY + PH * 0.5
    assert CX == 300.0 and CY == 162.0, f"Preview center drifted: ({CX}, {CY})"

    bg_sprite_id = swf.define_rect_sprite(PW, PH, ["#161411", "#A4AEB6", "#2A3727"], alpha=255)
    swf.place_mc(bg_sprite_id, PX, PY, "pv_bg", xml_name="PvBg")
    swf.add_rect(PX, PY, PW, PH, "#000000", alpha=0, border_hex=COL_FRAME, border_alpha=185, border_px=1.0)
    swf.add_rect(CX - 0.5, PY + 14, 1, PH - 28, "#EAE2D0", alpha=22)
    swf.add_rect(PX + 14, CY - 0.5, PW - 28, 1, "#EAE2D0", alpha=22)
    swf.add_text(PX + 10, PY + 6, 175, 20, s["preview"], size_px=12.0, color_hex=COL_MUTED)
    bw_bg = 44 if lang == "en" else 36
    gap_bg = bw_bg + 4
    bx0 = PX + PW - gap_bg * 3 - 2
    swf.add_framed_button(bx0,              PY + 5, bw_bg, 26, s["bg1"], "bg_1", fill_hex="#181512", font_px=s["bg_font"], inset_px=3.5, toggleable=True)
    swf.add_framed_button(bx0 + gap_bg,     PY + 5, bw_bg, 26, s["bg2"], "bg_2", fill_hex="#4A5258", font_px=s["bg_font"], inset_px=3.5, toggleable=True)
    swf.add_framed_button(bx0 + gap_bg * 2, PY + 5, bw_bg, 26, s["bg3"], "bg_3", fill_hex="#263323", font_px=s["bg_font"], inset_px=3.5, toggleable=True)

    # 18 Live Crosshair Preview MovieClips
    black_sprite_id = swf.define_unit_color_sprite(["#000000"])
    color_sprite_id = swf.define_unit_color_sprite(SWATCH_HEXES)
    preview_parts = ["in_t", "in_b", "in_l", "in_r", "dot", "out_t", "out_b", "out_l", "out_r"]
    for part in preview_parts:
        swf.place_mc(black_sprite_id, CX, CY, "pv_ol_" + part, xml_name="PvOl_" + part)
    for part in preview_parts:
        swf.place_mc(color_sprite_id, CX, CY, "pv_" + part, xml_name="Pv_" + part)

    # Row 1: 5 One-Click Presets
    y = PY + PH + 10
    swf.add_text(OX + 18, y, 140, 20, s["presets_lbl"], size_px=12.5, color_hex=COL_MUTED)
    y += 21
    px = OX + 18
    for lbl, bid in s["presets"]:
        swf.add_filigree_button(px, y, 93, 29, lbl, bid, style="small", font_px=12.5, hit_alpha=110)
        px += 97.75

    # Row 2: 8 Colored Swatches
    y += 35
    swf.add_image("sep", OX + 18, y, W - 36, 8, cxform=CX_SEP_SOFT)
    y += 10
    swf.add_text(OX + 18, y + 6, 82, 24, s["color"], size_px=14.0, color_hex=COL_IVORY)
    sx = OX + 98
    for idx, hx in enumerate(SWATCH_HEXES, 1):
        swf.add_framed_button(
            sx, y, 34, 34, "", f"color_{idx}",
            fill_hex=hx, fill_alpha=255, inset_px=6.0, toggleable=True
        )
        sx += 38
    swf.add_text(OX + 408, y + 6, 94, 24, "#FFF014", size_px=13.5, color_hex=COL_GOLD, var_name="txt_color", align=1)

    variables = ["txt_color", "txt_status"]
    row_alt = [False]

    def add_section_title(title: str):
        nonlocal y
        y += 38
        swf.add_image("sep", OX + 18, y, W - 36, 8, cxform=CX_SEP_SOFT)
        swf.add_text(OX + 22, y + 9, 440, 20, title, size_px=12.5, color_hex=COL_GOLD_MUTE)
        y += 31
        row_alt[0] = False

    def add_row_bg():
        if row_alt[0]:
            swf.add_rect(OX + 18, y - 2, W - 36, 30, COL_ROW_ALT, alpha=105)
        row_alt[0] = not row_alt[0]

    def add_toggle_row(label: str, off_id: str, on_id: str):
        nonlocal y
        add_row_bg()
        swf.add_text(OX + 24, y + 2, 215, 24, label, size_px=13.5, color_hex=COL_IVORY)
        swf.add_filigree_button(OX + 248, y, 120, 27, s["off"], off_id, style="small", font_px=13.0, hit_alpha=105, toggleable=True)
        swf.add_filigree_button(OX + 380, y, 120, 27, s["on"],  on_id,  style="small", font_px=13.0, hit_alpha=105, toggleable=True)
        y += 31

    def add_step_row(label: str, var_name: str, dec_id: str, inc_id: str, default_val: str):
        nonlocal y
        add_row_bg()
        variables.append(var_name)
        swf.add_text(OX + 24, y + 2, 215, 24, label, size_px=13.5, color_hex=COL_IVORY)
        swf.add_framed_button(OX + 248, y - 1, 38, 28, "-", dec_id, fill_hex="#14110D", font_px=16.5, inset_px=4.0)
        swf.add_rect(OX + 292, y, 164, 26, COL_VAL_BG, alpha=238, border_hex=COL_DIVIDER)
        swf.add_text(OX + 292, y + 2, 164, 24, default_val, size_px=13.5, color_hex=COL_GOLD, var_name=var_name, align=2)
        swf.add_framed_button(OX + 462, y - 1, 38, 28, "+", inc_id, fill_hex="#14110D", font_px=16.5, inset_px=4.0)
        y += 31

    # Section: Inner Lines
    add_section_title(s["sec_inner"])
    add_toggle_row(s["in_show"], "in_show_0", "in_show_1")
    add_step_row(s["in_len"],    "txt_in_len",  "in_len_m",  "in_len_p",  "4.5 px")
    add_step_row(s["in_thk"],    "txt_in_thk",  "in_thk_m",  "in_thk_p",  "2 px")
    add_step_row(s["in_off"],    "txt_in_off",  "in_off_m",  "in_off_p",  s["in_off_def"])
    add_step_row(s["in_alp"],    "txt_in_alp",  "in_alp_m",  "in_alp_p",  "1.00")

    # Section: Center Dot / Outline / Outer
    y -= 32
    add_section_title(s["sec_detail"])
    add_toggle_row(s["outline"],  "outline_0", "outline_1")
    add_toggle_row(s["dot_show"], "dot_0",     "dot_1")
    add_step_row(s["dot_sz"],     "txt_dot_sz",  "dot_sz_m",  "dot_sz_p",  "2.0 px")
    add_toggle_row(s["out_show"], "out_0",     "out_1")
    add_step_row(s["out_len"],    "txt_out_len", "out_len_m", "out_len_p", "3.0 px")
    add_step_row(s["out_off"],    "txt_out_off", "out_off_m", "out_off_p", "8.0 px")

    # Section: Ballistics & Sway
    y -= 32
    add_section_title(s["sec_ballist"])
    add_row_bg()
    swf.add_text(OX + 24, y + 2, 215, 24, s["traj"], size_px=13.5, color_hex=COL_IVORY)
    swf.add_filigree_button(OX + 248, y, 80, 27, s["traj_off"],    "traj_off",    style="small", font_px=12.5, hit_alpha=105, toggleable=True)
    swf.add_filigree_button(OX + 334, y, 80, 27, s["traj_solid"],  "traj_solid",  style="small", font_px=12.5, hit_alpha=105, toggleable=True)
    swf.add_filigree_button(OX + 420, y, 80, 27, s["traj_dashed"], "traj_dashed", style="small", font_px=12.5, hit_alpha=105, toggleable=True)
    y += 31

    add_toggle_row(s["tgt"],  "tgt_0",  "tgt_1")
    add_toggle_row(s["dist"], "dist_0", "dist_1")
    add_toggle_row(s["sway"], "sway_0", "sway_1")

    # Footer
    y += 6
    swf.add_image("sep", OX + 18, y, W - 36, 9, cxform=CX_SEP_SOFT)
    y += 12
    swf.add_filigree_button(
        OX + 18, y, 174, 38, s["save"], "save_cfg",
        style="big", font_px=14.5, idle_cx=CX_IDLE_BIG, idle_text_hex=COL_GOLD, hit_alpha=135
    )
    swf.add_text(OX + 206, y + 9, 296, 22, s["status_def"], size_px=12.0, color_hex=COL_MUTED, var_name="txt_status")
    assert y + 48 <= OY + H, f"Panel height overflow: y+48={y+48} > {OY+H}"

    raw = swf.build_cfx()
    verify_cfx(raw, f"ArrowArcStudio.gfx ({lang})")
    (out_ui / "ArrowArcStudio.gfx").write_bytes(raw)

    var_lines = "\n".join(f'      <variable name="{v}" varname="{v}" type="string" />' for v in variables)
    mc_lines = "\n".join(f'      <MovieClip name="{mname}" instancename="{inst}" />' for mname, inst in swf.exposed_mcs)
    xml = f"""<UIElements name="Menus">
  <UIElement name="ArrowArcStudio" mouseevents="1" cursor="1" controller_input="0" events_exclusive="0">
    <GFx file="ArrowArcStudio.gfx" layer="61">
      <Constraints>
        <Align mode="fullscreen" scale="1" />
      </Constraints>
    </GFx>
    <variables>
{var_lines}
    </variables>
    <MovieClips>
{mc_lines}
    </MovieClips>
    <events>
      <event name="OnBtn" fscommand="onBtn" desc="Crosshair studio button click">
        <param name="Id" type="string" />
      </event>
    </events>
  </UIElement>
</UIElements>
"""
    (out_elem / "ArrowArcStudio.xml").write_text(xml, encoding="utf-8")


def build_all(lang: str = "zh", out_ui: pathlib.Path = OUT_UI):
    (out_ui / "UIElements").mkdir(parents=True, exist_ok=True)
    build_btn_gfx(lang=lang, out_ui=out_ui)
    build_studio_gfx(lang=lang, out_ui=out_ui)
    print(f"Generated native KCD2 filigree Scaleform UI assets ({lang}) in {out_ui}")


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--lang", choices=["zh", "en"], default="zh")
    args = ap.parse_args()
    build_all(lang=args.lang, out_ui=OUT_UI)


if __name__ == "__main__":
    main()
