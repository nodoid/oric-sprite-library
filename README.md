# Oric Sprite Library

A small, compact character-sprite engine for **48K Oric-1/Atmos and
Telestrat/Stratos**.  It draws 1–4 by 1–4 cell sprites in the Oric text
screen, gives each sprite its own ink colour, moves sprites in eight
directions, and provides rectangle collision detection.

The library is written in 6502 assembly for ca65 and uses no ROM routines.
The complete library occupies about **1.3 KB** (941 bytes of code, 56 bytes
of row tables, 83 bytes of state and a 256-byte page-aligned undo buffer)
plus **8 bytes of zero page**.

```
  screen $BB80, 40 x 28 characters, 6 x 8 pixels per character

  +----------------------------------------+
  |  sprite glyph cells  (w x h)           |
  |  one blank ink-attribute cell each side|
  +----------------------------------------+
```

## Features

- Up to **8 sprites**, each 1–4 cells wide and 1–4 cells high.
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
| `bin/sprdemo.tap` | Autostarting machine-code tape for Oric-1/Atmos |
| `bin/sprdemo.bin` | Raw binary, load at `$0500` (for disk/ROM/Telestrat) |
| `build/sprdemo.map` | Linker map (addresses and sizes) |

To run the tape in Oricutron:

```sh
oricutron -m atmos -t bin/sprdemo.tap --turbotape on
```

or on an Oric-1:

```sh
oricutron -m oric1 -t bin/sprdemo.tap --turbotape on
```

On a real Oric-1/Atmos, `CLOAD""` loads the tape and the machine-code
header starts it automatically.  The Telestrat has no cassette BASIC, so
load `bin/sprdemo.bin` at `$0500` with your disk/ROM loader and jump to
`$0500`.

### Demo controls

- **Arrow keys** move the ship.  Hold two arrows for diagonal movement.
- The `#` border is solid; the ship and aliens bounce or stop at it.
- When the ship touches an alien, `HITS` increments and the alien changes
  colour.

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

See **[docs/API.md](docs/API.md)** for every routine's entry and exit
registers, the sprite definition format, colour/attribute rules, collision
semantics and limitations.

## Memory use

| Item | Size |
| --- | --- |
| Code (including jump table) | 941 bytes |
| Row address tables | 56 bytes |
| Slot state | 83 bytes |
| Undo buffer (`SPRTAB`, page aligned) | 256 bytes |
| **Total** | **1336 bytes** |
| Zero page (`$F0`–`$F7`) | 8 bytes |

The demo binary is 2560 bytes (`$0500`–`$0EFF`); the tape is 2582 bytes.

## Machine support and testing

The library uses only the standard Oric text screen (`$BB80`), the
character set at `$B400`, and the 6522/AY hardware already present on all
three machines.  It has no machine-specific code.

Verified with **Oricutron** on:

| Machine | Load | Verified |
| --- | --- | --- |
| Atmos | `bin/sprdemo.tap` autostart | Display, colours, four-way and diagonal movement, collisions, border blocking |
| Oric-1 | `bin/sprdemo.tap` autostart | Display, colours, movement, collisions |
| Telestrat/Stratos | `bin/sprdemo.bin` at `$0500` via Telemon | Display, colours, movement, collisions |

Oricutron was built from its WIP source and driven with a local screen-dump
and key-injection hook.  The hooks are test scaffolding only; the demo and
library contain no Oricutron dependencies.

The tape format is for the Oric-1/Atmos cassette ROM.  On Telestrat/Stratos
use the raw binary from disk, ROM or another loader.  The library itself is
identical on all three machines.

## Repository layout

```
src/sprlib.inc   public constants and zero-page declarations
src/sprlib.s     library implementation and jump table
src/demo.s       interactive demo
src/oric.cfg     ld65 configuration (code at $0500, page-aligned SPRTAB)
tools/mktap.py   Oric machine-code tape builder
Makefile         build tape and raw binary
bin/             release demo binaries
docs/API.md      complete developer interface
```

## Limitations

- Text mode only: 40 x 28 character cells, 6 x 8 pixels per cell.  There is
  no pixel-level positioning.
- Each sprite is one colour per frame; the paper colour is not changed.
- The two attribute cells at `x-1` and `x+w` are overwritten on every
  sprite row and must be kept clear.  Set `spr_bgink` to the ink used by
  the surrounding background.
- Movement tests only the destination rectangle; use a delta of -1, 0 or
  +1 per step.  Sprites do not block each other.
- The library is not re-entrant and is not safe to call from an interrupt
  while the main program is using it.  It reserves zero page `$F0`–`$F7`.
