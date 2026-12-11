# Oric Sprite Library

A small, compact sprite library for **48K Oric-1/Atmos and
Telestrat/Stratos**, with two independent backends:

- **Text mode** — 1–4 by 1–4 character-cell sprites, one ink per sprite,
  eight-direction movement and rectangle collision.
- **HIRES mode** — 1–6 by 1–8 byte sprites (up to 36 by 8 pixels,
  horizontal position in 6-pixel steps), per-sprite ink and the same
  movement and collision API.

Both are written in 6502 assembly for ca65 and use no ROM routines.  The
text library occupies **1335 bytes** (940 bytes of code, 56 bytes of row
tables, 83 bytes of state and a 256-byte page-aligned undo buffer) plus
8 bytes of zero page.  The optional HIRES module occupies **1626 bytes**
and 8 further zero-page bytes.

```
  screen $BB80, 40 x 28 characters, 6 x 8 pixels per character

  +----------------------------------------+
  |  sprite glyph cells  (w x h)           |
  |  one blank ink-attribute cell each side|
  +----------------------------------------+
```

## Features

- Up to **8 sprites**, each 1–4 cells wide and 1–4 cells high.
- Optional HIRES backend: up to **8 pixel sprites**, each 1–6 bytes wide
  (6–36 pixels) and 1–8 pixel rows high, with per-sprite ink and bitmap
  background collision.
- Sprite graphics are ordinary Oric character codes, so a sprite can be
  built from the ROM font or from custom 6x8 glyphs uploaded with
  `spr_glyph`.
- One ink colour per sprite (`spr_colour`).
- Eight-way movement (`spr_move_dir`) with signed X/Y movement
  (`spr_move`), background blocking and sliding along walls.
- Rectangle collision detection between any two sprites (`spr_touch`).
- Save-under/restore drawing: sprites overlap correctly, and the
  background is restored when they move.
- No ROM calls, no DOS dependency, no interrupts required.

## Quick start

Requirements: [cc65](https://cc65.github.io/) (`ca65`, `ld65`) and Python 3.

```sh
make
```

This produces:

| File | Purpose |
| --- | --- |
| `bin/sprdemo.tap` | Autostarting text-mode demo tape for Oric-1/Atmos |
| `bin/sprdemo.bin` | Raw text-mode binary, load at `$0500` |
| `bin/sprhires.tap` | Autostarting HIRES demo tape for Oric-1/Atmos |
| `bin/sprhires.bin` | Raw HIRES binary, load at `$0500` |
| `build/sprdemo.map` | Text demo linker map (addresses and sizes) |
| `build/sprhires.map` | HIRES demo linker map |

To run the tape in Oricutron:

```sh
oricutron -m atmos -t bin/sprdemo.tap --turbotape on
```

or on an Oric-1:

```sh
oricutron -m oric1 -t bin/sprdemo.tap --turbotape on
```

The HIRES demo runs the same way:

```sh
oricutron -m atmos -t bin/sprhires.tap --turbotape on
```

On a real Oric-1/Atmos, `CLOAD""` loads either tape and the machine-code
header starts it automatically.  The Telestrat has no cassette BASIC, so
load `bin/sprdemo.bin` or `bin/sprhires.bin` at `$0500` with your
disk/ROM loader and jump to `$0500`.

### Demo controls

- **Arrow keys** move the ship.  Hold two arrows for diagonal movement.
- The `#` border is solid; the ship and aliens bounce or stop at it.
- When the ship touches an alien, `HITS` increments and the alien changes
  colour.

The HIRES demo uses the same keys and border, but draws pixel sprites and
has no text display; a hit is shown by the alien's colour change.

## Using the library

Copy `src/sprlib.inc` and `src/sprlib.s` into your project, include the
header, and link `sprlib.s` with your program.  The library needs a
page-aligned segment for its undo buffer.  With ld65, add this to your
configuration:

```
SEGMENTS {
    SPRTAB: load = RAM, type = rw, align = $100;
}
```

A minimal frame loop:

```asm
.include "sprlib.inc"
.import spr_init, spr_new, spr_begin, spr_end, spr_move
.import spr_dx, spr_dy

        jsr spr_init

        ldx #<ship_def
        ldy #>ship_def
        jsr spr_new          ; A = slot

loop:
        jsr spr_begin        ; erase all sprites, background visible
        lda #1
        sta spr_dx
        lda #0
        sta spr_dy
        ldx #0
        jsr spr_move         ; A = collision flags
        jsr spr_end          ; draw all sprites
        jmp loop

ship_def:
        .byte 10, 12, 2, 2, 3   ; x, y, w, h, ink
        .byte $60, $61          ; screen codes, row by row
        .byte $62, $63
```

The glyph codes `$60`–`$63` must exist in the current charset.  Either use
codes from the ROM font or upload custom 6x8 patterns once with
`spr_glyph` before drawing.

### HIRES mode

Link `src/sprhires.s` as well, include `sprhires.inc`, and give its undo
buffer a page-aligned segment:

```
SEGMENTS {
    SPRHTAB: load = RAM, type = rw, align = $100;
}
```

The HIRES API mirrors the text one with `sprh_` names (`sprh_init`,
`sprh_new`, `sprh_begin`, `sprh_end`, `sprh_move`, `sprh_move_dir`,
`sprh_colour`, `sprh_touch`).  `x` is a byte column (1..39-w), so the
horizontal step is 6 pixels; `y` is a pixel row (0..199-h).  Each bitmap
byte holds six pixels in bits 0–5, with bit 0 leftmost:

```asm
.include "sprhires.inc"
.import sprh_init, sprh_new, sprh_begin, sprh_end, sprh_move
.import sprh_dx, sprh_dy

        jsr sprh_init         ; select HIRES, clear the bitmap screen

        ldx #<ship_def
        ldy #>ship_def
        jsr sprh_new

loop:
        jsr sprh_begin
        lda #1
        sta sprh_dx
        lda #0
        sta sprh_dy
        ldx #0
        jsr sprh_move
        jsr sprh_end
        jmp loop

ship_def:
        .byte 10, 100, 3, 2, 6     ; x, y, w, h, ink
        .byte $00, $07, $00
        .byte $3F, $3F, $3F
```

`sprh_init` switches the ULA to 50 Hz HIRES and fills the screen with
blank pixel bytes.  To return to text later, write `SPRH_TEXTMODE` (`$1A`)
to `$BFDF`.

See **[docs/API.md](docs/API.md)** for every routine's entry and exit
registers, the sprite definition format, colour/attribute rules, collision
semantics and limitations.

## Memory use

| Item | Size |
| --- | --- |
| Text code (including jump table) | 940 bytes |
| Text row address tables | 56 bytes |
| Text slot state | 83 bytes |
| Text undo buffer (`SPRTAB`, page aligned) | 256 bytes |
| **Text total** | **1335 bytes** |
| Text zero page (`$F0`–`$F7`) | 8 bytes |
| HIRES code (including jump table) | 956 bytes |
| HIRES direction tables | 56 bytes |
| HIRES slot state | 102 bytes |
| HIRES undo buffer (`SPRHTAB`, page aligned) | 512 bytes |
| **HIRES total** | **1626 bytes** |
| HIRES zero page (`$E8`–`$EF`) | 8 bytes |

Both demo binaries are 2560 bytes (`$0500`–`$0EFF`).  The text tape is
2582 bytes and the HIRES tape is 2583 bytes.

## Machine support and testing

The text backend uses the standard Oric text screen (`$BB80`) and
character set (`$B400`); the HIRES backend uses the bitmap screen
(`$A000`–`$BF3F`).  Both use only the 6522/AY hardware already present on
all three machines and have no machine-specific code.

Verified with **Oricutron** on:

| Machine | Load | Verified |
| --- | --- | --- |
| Atmos | `bin/sprdemo.tap`, `bin/sprhires.tap` autostart | Text and HIRES display, colours, four-way and diagonal movement, collisions, border blocking, sprite restore |
| Oric-1 | `bin/sprdemo.tap`, `bin/sprhires.tap` autostart | Text and HIRES display, colours, movement, collisions |
| Telestrat/Stratos | `bin/sprdemo.bin`, `bin/sprhires.bin` at `$0500` via Telemon | Text and HIRES display, colours, movement, collisions |

Oricutron was built from its WIP source and driven with a local screen-dump
and key-injection hook.  The hooks are test scaffolding only; the demo and
library contain no Oricutron dependencies.

The tape format is for the Oric-1/Atmos cassette ROM.  On Telestrat/Stratos
use the raw binary from disk, ROM or another loader.  The library itself is
identical on all three machines.

## Repository layout

```
src/sprlib.inc   text-mode constants and zero-page declarations
src/sprlib.s     text-mode library implementation and jump table
src/demo.s       interactive text-mode demo
src/sprhires.inc HIRES constants and zero-page declarations
src/sprhires.s   HIRES library implementation and jump table
src/demo_hires.s interactive HIRES demo
src/oric.cfg     ld65 configuration (code at $0500, page-aligned undo)
tools/mktap.py   Oric machine-code tape builder
Makefile         build both tapes and raw binaries
bin/             release demo binaries
docs/API.md      complete developer interface
```

## Limitations

- The text backend has 40 x 28 character cells, 6 x 8 pixels per cell,
  and no sub-cell positioning.  The HIRES backend has 6-pixel horizontal
  granularity (byte columns) and 1-pixel vertical granularity.
- Each sprite is one colour per frame; the paper colour is not changed.
- HIRES attribute cells at `x-1` and `x+w` always occupy six visible
  pixels, so a sprite beside a wall blanks the wall cell in its margin.
  Its `sprh_bgink` must match the surrounding ink.
- The two attribute cells at `x-1` and `x+w` are overwritten on every
  sprite row and must be kept clear.  Set `spr_bgink` to the ink used by
  the surrounding background.
- Movement tests only the destination rectangle; use a delta of -1, 0 or
  +1 per step.  Sprites do not block each other.
- The libraries are not re-entrant and are not safe to call from an
  interrupt while the main program is using them.  They reserve zero page
  `$F0`–`$F7` (text) and `$E8`–`$EF` (HIRES).
