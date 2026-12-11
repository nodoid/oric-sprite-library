#!/usr/bin/env python3
"""Cycle benchmark for the HIRES composite move.

Compares `sprh_move_solid` with the erase-all/draw-all frame cycle for two
36x8 sprites on a patterned background.  Requires py65 and a prior `make`.
"""

import sys

sys.path.insert(0, "tests")
import test_hires_composite as t

W = 6
H = 8
BITMAP = [0x3F] * (W * H)
ITERATIONS = 20


def run(m, start):
    m.sp = 0xFD
    m.memory[0x01FE] = 0x00
    m.memory[0x01FF] = 0xFF
    m.pc = start
    begin = m.processorCycles
    for _ in range(2000000):
        if m.pc in (0xFF00, 0xFF01):
            return m.processorCycles - begin
        m.step()
    raise RuntimeError("routine did not return (at %04X)" % m.pc)


def call(h, name):
    return run(h.m, h.sym[name])


def main():
    t.W, t.H, t.BITMAP = W, H, BITMAP
    sym = t.load_symbols()
    h = t.Harness(sym)
    m = h.m

    h.init()
    h.new(10, 20)
    h.new(60, 20)
    h.draw()

    dx = sym["sprh_dx"]
    dy = sym["sprh_dy"]

    composite = 0
    for i in range(ITERATIONS):
        m.memory[dx] = 1 if i % 2 == 0 else 0xFF
        m.memory[dy] = 0
        m.x = 0
        composite += call(h, "sprh_move_solid")

    crossed = 0
    for i in range(ITERATIONS):
        m.memory[dx] = 6 if i % 2 == 0 else 0xFA
        m.memory[dy] = 0
        m.x = 0
        crossed += call(h, "sprh_move_solid")

    move_total = 0
    draw = 0
    erase = 0
    for i in range(ITERATIONS):
        m.memory[dx] = 1 if i % 2 == 0 else 0xFF
        m.memory[dy] = 0
        m.x = 0
        erase += call(h, "sprh_begin")
        draw += call(h, "sprh_end")
        move_total += call(h, "sprh_move")

    composite //= ITERATIONS
    crossed //= ITERATIONS
    move_total //= ITERATIONS
    draw //= ITERATIONS
    erase //= ITERATIONS
    frame = erase + draw + move_total
    print("two 36x8 sprites, patterned background")
    print("  sprh_begin (erase two)   %6d cycles" % erase)
    print("  sprh_end (draw two)      %6d cycles" % draw)
    print("  begin+sprh_move+end      %6d cycles/frame" % frame)
    print("  sprh_move_solid same     %6d cycles/move" % composite)
    print("  sprh_move_solid crossed  %6d cycles/move" % crossed)
    return 0


if __name__ == "__main__":
    sys.exit(main())
