#!/usr/bin/env python3
"""Regression test for the composite HIRES move.

Runs bin/sprcdemoh.bin in py65 and checks sprh_move_solid against a
patterned background: horizontal/vertical moves, every shift phase, the
screen bounds, and background blocking.  Requires py65 and a prior `make`.
"""

import re
import sys

from py65.devices.mpu6502 import MPU

BIN = "bin/sprcdemoh.bin"
MAP = "build/sprcdemoh.map"
SCREEN = 0xA000
PATTERN = 0x15
INK = 3
BGINK = 7
W = 2
H = 2
BITMAP = [0x3F] * (W * H)


def load_symbols():
    sym = {}
    for line in open(MAP):
        for m in re.finditer(r"(\w+)\s+([0-9A-Fa-f]{6})\s+RLA", line):
            sym.setdefault(m.group(1), int(m.group(2), 16))
    undo = None
    for line in open(MAP):
        m = re.match(r"^SPRHTAB\s+([0-9A-Fa-f]+)", line)
        if m:
            undo = int(m.group(1), 16)
    if undo is None:
        raise RuntimeError("SPRHTAB segment not found in %s" % MAP)
    sym["undo"] = undo
    return sym


class Harness:
    def __init__(self, sym):
        self.sym = sym
        self.m = MPU()
        data = open(BIN, "rb").read()
        self.m.memory[0x0500:0x0500 + len(data)] = list(data)

    def call(self, name):
        m = self.m
        m.sp = 0xFD
        m.memory[0x01FE] = 0x00
        m.memory[0x01FF] = 0xFF
        m.pc = self.sym[name]
        for _ in range(2000000):
            if m.pc in (0xFF00, 0xFF01):
                return m.a
            m.step()
        raise RuntimeError("%s did not return (at %04X)" % (name, m.pc))

    def init(self, pattern=PATTERN):
        self.call("sprh_init")
        for a in range(SCREEN, SCREEN + 200 * 40):
            self.m.memory[a] = pattern

    def new(self, x, y):
        defn = [x, y, W, H, INK] + BITMAP
        self.m.memory[0x0300:0x0300 + len(defn)] = defn
        self.m.x = 0x00
        self.m.y = 0x03
        return self.call("sprh_new")

    def draw(self):
        self.call("sprh_begin")
        self.call("sprh_end")

    def move(self, dx, dy):
        self.m.memory[self.sym["sprh_dx"]] = dx & 0xFF
        self.m.memory[self.sym["sprh_dy"]] = dy & 0xFF
        self.m.x = 0
        return self.call("sprh_move_solid")

    def screen(self, y, n, start=0):
        return [self.m.memory[SCREEN + y * 40 + start + i] for i in range(n)]

    def undo(self, y, n, sprite_y):
        base = self.sym["undo"] + (y - sprite_y) * n
        return [self.m.memory[base + i] for i in range(n)]


def shift(phase, i):
    hi = BITMAP[i] if i < W else 0
    lo = BITMAP[i - 1] if i > 0 else 0
    if phase == 0:
        return hi & 0x3F
    return ((hi << phase) & 0x3F) | (lo >> (6 - phase))


def geometry(x):
    phase = x % 6
    col = x // 6
    cnt = W + (1 if phase else 0)
    width = cnt + 2
    left = col - 1
    return phase, cnt, width, left


def expected_row(oldx, newx, y, bg=PATTERN):
    oldphase, oldcnt, oldw, oldleft = geometry(oldx)
    newphase, newcnt, neww, newleft = geometry(newx)
    lo = min(oldleft, newleft)
    hi = max(oldleft + oldw, newleft + neww)
    row = [bg] * (hi - lo)
    for i in range(neww):
        c = newleft + i
        if i == 0:
            val = INK
        elif i == neww - 1:
            val = BGINK
        else:
            val = shift(newphase, i - 1) | 0x40
        row[c - lo] = val
    return row, lo, hi, neww


def check(label, got, want):
    if got != want:
        raise AssertionError("%s: got %s, want %s" % (label, got, want))


def shift_at(phase, r, i):
    hi = BITMAP[r * W + i] if i < W else 0
    lo = BITMAP[r * W + i - 1] if i > 0 else 0
    if phase == 0:
        return hi & 0x3F
    return ((hi << phase) & 0x3F) | (lo >> (6 - phase))


def expected_row_at(oldx, newx, r, bg=PATTERN):
    oldphase, oldcnt, oldw, oldleft = geometry(oldx)
    newphase, newcnt, neww, newleft = geometry(newx)
    lo = min(oldleft, newleft)
    hi = max(oldleft + oldw, newleft + neww)
    row = [bg] * (hi - lo)
    for i in range(neww):
        c = newleft + i
        if i == 0:
            val = INK
        elif i == neww - 1:
            val = BGINK
        else:
            val = shift_at(newphase, r, i - 1) | 0x40
        row[c - lo] = val
    return row, lo, hi


def nonuniform_bitmap(sym):
    """Every screen row must use its own bitmap row, not the first one."""
    global BITMAP
    saved = BITMAP
    BITMAP = [0x3F, 0x15, 0x2A, 0x0C]
    try:
        h = Harness(sym)
        h.init(0x00)
        h.new(10, 20)
        h.draw()
        x = 10
        for _ in range(6):
            oldx = x
            h.move(1, 0)
            x += 1
            for r in range(H):
                row, lo, hi = expected_row_at(oldx, x, r, 0x00)
                check("nonuniform x=%d row=%d" % (x, r),
                      h.screen(20 + r, hi - lo, lo), row)

        # A move that crosses into new bytes runs the check, and the draw
        # reuses the rows it shifted.
        oldx = x
        h.move(6, 0)
        x += 6
        for r in range(H):
            row, lo, hi = expected_row_at(oldx, x, r, 0x00)
            check("nonuniform cross x=%d row=%d" % (x, r),
                  h.screen(20 + r, hi - lo, lo), row)
    finally:
        BITMAP = saved


def sparse_first_row(sym):
    """A sparse first bitmap row must not mask the dense rows below it."""
    global BITMAP
    saved = BITMAP
    BITMAP = [0x00, 0x00, 0x3F, 0x3F]
    try:
        h = Harness(sym)
        h.init(0x00)
        h.new(10, 20)
        h.draw()

        # Cross into new bytes: the check must mask the old row 1 ink, not
        # the empty row 0, or the sprite blocks itself.
        flags = h.move(6, 0)
        check("sparse flag", flags & 1, 0)
        for r in range(H):
            row, lo, hi = expected_row_at(10, 16, r, 0x00)
            check("sparse x=16 row=%d" % r,
                  h.screen(20 + r, hi - lo, lo), row)

        # A vertical move must mask the old rows too.
        flags = h.move(0, 1)
        check("sparse dy flag", flags & 2, 0)
        for r in range(H):
            row, lo, hi = expected_row_at(16, 16, r, 0x00)
            check("sparse y=%d row=%d" % (21 + r, r),
                  h.screen(21 + r, hi - lo, lo), row)
    finally:
        BITMAP = saved


def wide_cross(sym):
    """A 6-byte sprite at a nonzero phase must keep its rows separate."""
    global W, H, BITMAP
    saved = W, H, BITMAP
    W, H, BITMAP = 6, 2, [0x3F] * 12
    try:
        h = Harness(sym)
        h.init(0x00)
        h.new(10, 20)
        h.draw()
        h.move(6, 0)
        for r in range(H):
            row, lo, hi = expected_row_at(10, 16, r, 0x00)
            check("wide x=16 row=%d" % r,
                  h.screen(20 + r, hi - lo, lo), row)
    finally:
        W, H, BITMAP = saved


def all_slots(sym):
    """Every slot must use its own 72-byte undo and image area."""
    h = Harness(sym)
    h.init(0x00)
    for i in range(8):
        h.new(10, 10 + i * 20)
    h.draw()
    for slot in range(8):
        y = 10 + slot * 20
        h.m.memory[sym["sprh_dx"]] = 1
        h.m.memory[sym["sprh_dy"]] = 0
        h.m.x = slot
        h.call("sprh_move_solid")
        row, lo, hi, width = expected_row(10, 11, y)
        check("slot %d screen" % slot, h.screen(y, hi - lo, lo), row)
        base = sym["undo"] + slot * 72
        for r in range(H):
            got = [h.m.memory[base + r * width + i] for i in range(width)]
            check("slot %d undo row %d" % (slot, r), got, [0x00] * width)


def low_bounce(sym):
    """Rows 128-199 must be reachable and clamp at the bottom, not at 127."""
    h = Harness(sym)
    h.init(0x00)
    h.new(40, 130)
    h.draw()

    # Move up to row 0; every old row must be restored on the way.
    for y in range(130, 0, -1):
        flags = h.move(0, 0xFF)
        check("low up flag y=%d" % y, flags & 2, 0)
        row, lo, hi, _ = expected_row(40, 40, y - 1, 0x00)
        check("low up screen y=%d" % (y - 1),
              h.screen(y - 1, hi - lo, lo), row)
        check("low up restore y=%d" % (y + H - 1),
              h.screen(y + H - 1, hi - lo, lo), [0x00] * (hi - lo))
    flags = h.move(0, 0xFF)
    check("low top flag", flags & 2, 2)

    # Move down through the low half and clamp at 200 - H.
    h.init(0x00)
    h.new(40, 130)
    h.draw()
    for y in range(130, 200 - H):
        flags = h.move(0, 1)
        check("low down flag y=%d" % y, flags & 2, 0)
        row, lo, hi, _ = expected_row(40, 40, y + 1, 0x00)
        check("low down screen y=%d" % (y + 1),
              h.screen(y + 1, hi - lo, lo), row)
        check("low down restore y=%d" % y,
              h.screen(y, hi - lo, lo), [0x00] * (hi - lo))
    flags = h.move(0, 1)
    check("low bottom flag", flags & 2, 2)


def redraw_matches_composite(sym):
    """The erase-everything frame must land on the same screen bytes, and
    the composite path must leave the real background in the undo buffer."""
    composite = Harness(sym)
    composite.init(0x00)
    composite.new(10, 20)
    composite.draw()

    frame = Harness(sym)
    frame.init(0x00)
    frame.new(10, 20)
    frame.draw()

    x = 10
    for _ in range(8):
        composite.move(1, 0)
        x += 1
        frame.m.memory[sym["sprh_dx"]] = 1
        frame.m.memory[sym["sprh_dy"]] = 0
        frame.m.x = 0
        frame.call("sprh_begin")
        frame.m.x = 0
        frame.call("sprh_move")
        frame.call("sprh_end")
        for y in range(19, 24):
            check("redraw x=%d y=%d" % (x, y),
                  composite.screen(y, 12), frame.screen(y, 12))
        width = geometry(x)[2]
        for y in range(20, 20 + H):
            check("redraw undo x=%d y=%d" % (x, y),
                  composite.undo(y, width, 20), [0x00] * width)


def main():
    sym = load_symbols()
    h = Harness(sym)

    # Initial draw over a patterned background.
    h.init()
    h.new(10, 20)
    h.draw()
    row, lo, hi, width = expected_row(10, 10, 20)
    check("initial screen", h.screen(20, hi - lo, lo), row)
    check("initial undo", h.undo(20, width, 20), [PATTERN] * width)

    # Horizontal move: phase 4 -> 5.
    h.move(1, 0)
    row, lo, hi, width = expected_row(10, 11, 20)
    check("dx=1 screen", h.screen(20, hi - lo, lo), row)
    check("dx=1 undo", h.undo(20, width, 20), [PATTERN] * width)

    # Vertical move: row 20 restored, rows 21-22 drawn.
    h.move(0, 1)
    check("dy=1 row20", h.screen(20, 5), [PATTERN] * 5)
    row, lo, hi, width = expected_row(11, 11, 21)
    check("dy=1 row21", h.screen(21, hi - lo, lo), row)
    check("dy=1 row22", h.screen(22, hi - lo, lo), row)
    check("dy=1 undo21", h.undo(21, width, 21), [PATTERN] * width)
    check("dy=1 undo22", h.undo(22, width, 21), [PATTERN] * width)

    # Move back up-left: row 22 restored, rows 20-21 drawn.
    h.move(0xFF, 0xFF)
    check("back row22", h.screen(22, 5), [PATTERN] * 5)
    row, lo, hi, width = expected_row(11, 10, 20)
    check("back row20", h.screen(20, hi - lo, lo), row)
    check("back row21", h.screen(21, hi - lo, lo), row)

    # Every shift phase, one pixel at a time.
    x = 10
    for _ in range(8):
        oldx = x
        h.move(1, 0)
        x += 1
        row, lo, hi, width = expected_row(oldx, x, 20)
        check("phase x=%d screen" % x, h.screen(20, hi - lo, lo), row)
        check("phase x=%d undo" % x, h.undo(20, width, 20), [PATTERN] * width)

    # A move that crosses into new bytes runs the check; the draw reuses
    # the rows the check shifted.
    h.init(0x00)
    h.new(10, 20)
    h.draw()
    h.move(6, 0)
    row, lo, hi, width = expected_row(10, 16, 20, 0x00)
    check("cross screen", h.screen(20, hi - lo, lo), row)
    check("cross undo", h.undo(20, width, 20), [0x00] * width)

    # A diagonal crossing move runs both checks.
    h.init(0x00)
    h.new(10, 20)
    h.draw()
    h.move(6, 1)
    row, lo, hi, width = expected_row(10, 16, 21, 0x00)
    check("diag screen", h.screen(21, hi - lo, lo), row)
    check("diag row20", h.screen(20, 5), [0x00] * 5)
    check("diag undo", h.undo(21, width, 21), [0x00] * width)

    # Bounds: x=6 moving left is clamped and reports BLOCKX.
    h.init()
    h.new(6, 20)
    h.draw()
    before = h.screen(20, 5)
    flags = h.move(0xFF, 0)
    check("x bound flag", flags & 1, 1)
    check("x bound screen", h.screen(20, 5), before)

    # Bounds: y=0 moving up is clamped and reports BLOCKY.
    h.init()
    h.new(10, 0)
    h.draw()
    before = h.screen(0, 5)
    flags = h.move(0, 0xFF)
    check("y bound flag", flags & 2, 2)
    check("y bound screen", h.screen(0, 5), before)

    # Background blocking: a solid byte at the destination's right margin
    # (outside the sprite's old rectangle) must stop the move.
    h.init()
    h.m.memory[SCREEN + 20 * 40 + 5] = 0x7F
    h.new(10, 20)
    h.draw()
    before = h.screen(20, 9)
    flags = h.move(6, 0)
    check("block flag", flags & 1, 1)
    check("block screen", h.screen(20, 9), before)

    # Blocking on another sprite: sprite 1 at x=20 stops sprite 0's move.
    h.init()
    h.new(10, 20)
    h.new(20, 20)
    h.draw()
    before0 = h.screen(20, 5)
    before1 = h.screen(20, 5, 20)
    flags = h.move(10, 0)
    check("sprite block flag", flags & 1, 1)
    check("sprite block screen0", h.screen(20, 5), before0)
    check("sprite block screen1", h.screen(20, 5, 20), before1)

    # A bitmap whose rows differ must not repeat its first row.
    nonuniform_bitmap(sym)

    # A sparse first row must not hide the dense rows below it.
    sparse_first_row(sym)

    # A 6-byte sprite at a nonzero phase must not overlap its row cache.
    wide_cross(sym)

    # Slots 4-7 must not wrap their 72-byte table offset.
    all_slots(sym)

    # Rows 128-199 must be reachable and clamp at the bottom.
    low_bounce(sym)

    # The erase-everything frame must agree with the composite move.
    redraw_matches_composite(sym)

    print("PASS hires composite move")
    return 0


if __name__ == "__main__":
    sys.exit(main())
