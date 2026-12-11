# Oric Sprite Library

A small, compact sprite library for **48K Oric-1/Atmos and
Telestrat/Stratos**, with two independent backends:

- **Text mode** — 1–4 by 1–4 character-cell sprites, one ink per sprite,
  eight-direction movement and rectangle collision.
- **HIRES mode** — 1–6 by 1–8 byte sprites (up to 36 by 8 pixels,
  positioned to the pixel horizontally), per-sprite ink and the same
  movement and collision API.

Both are written in 6502 assembly for ca65 and use no ROM routines.  The
text library occupies **1562 bytes** (1167 bytes of code, 56 bytes of row
tables, 83 bytes of state and a 256-byte page-aligned undo buffer) plus
8 bytes of zero page.  The optional HIRES module occupies **4764 bytes**
(3373 bytes of code and direction tables, 367 bytes of state and a
1024-byte page-aligned undo and image buffer) and 8 further zero-page
bytes.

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
  (6–36 pixels) and 1–8 pixel rows high, with one-pixel horizontal
  positioning, per-sprite ink and bitmap background collision.
- Solid HIRES movement: `sprh_move_solid` draws the new image over the
  old one, restores only the uncovered old bytes and still blocks on
  solid background, so the sprite is never blank; the six pixel-shift
  phases are unrolled.
- Sprite graphics are ordinary Oric character codes, so a sprite can be
  built from the ROM font or from custom 6x8 glyphs uploaded with
  `spr_glyph`.
- One-call import of sprite-editor collections: `sprh_load` registers a
  HIRES record, and `spr_load` uploads a text record's glyphs before
  registering it.
- One ink colour per sprite (`spr_colour`).
- Eight-way movement (`spr_move_dir`) with signed X/Y movement
  (`spr_move`), background blocking and sliding along walls.
- Direct position changes (`spr_setpos` / `sprh_setpos`) with the same
  bounds checks as sprite creation.
- Rectangle collision detection between any two sprites (`spr_touch`).
- Save-under/restore drawing: sprites overlap correctly, and the
  background is restored when they move.
- Callable from Oric BASIC (`CALL` with a `POKE` parameter block) and from
  C (cc65), as well as from assembly.
- No ROM calls, no DOS dependency, no interrupts required.

## Quick start

Requirements: [cc65](https://cc65.github.io/) (`ca65`, `ld65`).

```sh
make
```

This assembles and links every demo and game into the raw binaries in
`bin/` and the linker maps in `build/`.  The `.tap` cassette images are
built by the helper scripts in `tools/`; those scripts are not part of
the repository, so a fresh clone builds binaries only.  The release tapes
committed in `bin/` are ready to use as they are.

With the helper scripts present, `make` also rebuilds every tape.  The
one-tape chain loaders use `tools/mkbas.py` when OSDK `bas2tap` is not
installed, so `make chain` works either way; `make
BAS2TAP=/path/to/bas2tap chain` uses `bas2tap` when you have it.

This produces:

| File | Purpose |
| --- | --- |
| `bin/sprdemo.tap` | Autostarting text-mode demo tape for Oric-1/Atmos |
| `bin/sprdemo.bin` | Raw text-mode binary, load at `$0500` |
| `bin/sprhires.tap` | Autostarting HIRES demo tape for Oric-1/Atmos |
| `bin/sprhires.bin` | Raw HIRES binary, load at `$0500` |
| `bin/sprswitch.tap` | Autostarting text/HIRES mode-switch demo tape |
| `bin/sprswitch.bin` | Raw mode-switch binary, load at `$0500` |
| `bin/sprimport.tap` | Import demo: sample HIRES collection then viewer |
| `bin/sprimport_text.tap` | Import demo with a sample text collection |
| `bin/sprimport.bin` | Raw import-demo binary, load at `$0500` |
| `bin/sprchain.tap` | One-tape chain loader + HIRES sample + viewer |
| `bin/sprchain_text.tap` | One-tape chain loader + text sample + viewer |
| `bin/sprgame.tap` | One-tape chain loader + HIRES sample + game |
| `bin/sprgame_text.tap` | One-tape chain loader + text sample + game |
| `bin/sprgame.bin` | Raw game binary, load at `$0500` with a collection at `$9C00` |
| `bin/sprbasic.tap` | Text library + BASIC bridge tape (`SPRCODE`, loads at `$9800`, no autorun) |
| `bin/sprbasic.bin` | Raw BASIC module, load at `$9800` |
| `bin/sprbasic_demo.tap` | BASIC demo + module (needs `bas2tap`) |
| `bin/sprcdemo.tap` | C example tape, autorun at `$0500` |
| `bin/sprcdemo.bin` | Raw C example binary, load at `$0500` |
| `bin/sprcdemoh.tap` | HIRES C example tape, autorun at `$0500` |
| `bin/sprcdemoh.bin` | Raw HIRES C example binary, load at `$0500` |
| `bin/sprcross.tap` | HIRES crossing example tape, autorun at `$0500` |
| `bin/sprcross.bin` | Raw crossing example binary, load at `$0500` |
| `bin/sprlow.tap` | HIRES low-screen example tape, autorun at `$0500` |
| `bin/sprlow.bin` | Raw low-screen example binary, load at `$0500` |
| `build/sprdemo.map` | Text demo linker map (addresses and sizes) |
| `build/sprhires.map` | HIRES demo linker map |
| `build/sprswitch.map` | Mode-switch demo linker map |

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

The mode-switch demo alternates between the text and HIRES backends:

```sh
oricutron -m atmos -t bin/sprswitch.tap --turbotape on
```

On a real Oric-1/Atmos, `CLOAD""` loads either tape and the machine-code
header starts it automatically.  The Telestrat has no cassette BASIC, so
load `bin/sprdemo.bin` or `bin/sprhires.bin` at `$0500` with your
disk/ROM loader and jump to `$0500` (use `bin/sprswitch.bin` for the
mode-switch demo).

### Demo controls

- **Arrow keys** move the ship.  Hold two arrows for diagonal movement.
- The `#` border is solid; the ship and aliens bounce or stop at it.
- When the ship touches an alien, `HITS` increments and the alien changes
  colour.

The HIRES demo uses the same keys and border, but draws pixel sprites and
has no text display; a hit is shown by the alien's colour change.

The mode-switch demo has no controls: it alternates between the text and
HIRES scenes about every 120 animation steps.  It saves the text charset
before entering HIRES and restores it on the way back.

The import demo displays a collection saved by the sprite designer.  The
tape holds two files: the sample collection at `$9C00`, then the viewer.
Load both with `CLOAD""` twice, or load your own designer file first and
then `CLOAD""` the viewer from `bin/sprimport.tap`.  The viewer reads the
collection header, picks the text or HIRES backend, registers every record
with `spr_load`/`sprh_load` and bounces the sprites around the screen.

```sh
oricutron -m atmos -t bin/sprimport.tap --turbotape on
```

### One-tape chain loader

`bin/sprchain.tap` and `bin/sprchain_text.tap` put a small BASIC loader at
the front of the tape.  The loader runs `CLOAD""` twice: the first call
loads the sample collection at `$9C00`, the second loads the viewer at
`$0500` and its autorun starts it.  A single `CLOAD""` therefore runs the
whole demonstration:

```sh
oricutron -m atmos -t bin/sprchain.tap --turbotape on
```

The loader source is `src/chain.bas`.  It can front any collection and
program pair, and the same pattern works for your own saves.  The loader
zeroes the ROM's autorun and language flags (`$02AD`/`$02AE`) before its
`CLOAD""` calls: the ROM's `CLOAD` rejects a load while the loader's own
header has left them set.  In Oricutron, if the tape is inserted with
`-t`, the emulator auto-types `CLOAD""`; if that is not recognised, paste
`CLOAD""` into the window (F12) and press Return.  `make chain` builds
the tapes with `tools/mkbas.py`; if OSDK `bas2tap` is installed it is used
instead:

```sh
make BAS2TAP=/path/to/bas2tap chain
```

### Example game

`bin/sprgame.tap` (HIRES sample) and `bin/sprgame_text.tap` (text sample)
chain the loader, a four-sprite game collection and the game itself.  Run
with one `CLOAD""`:

```sh
oricutron -m atmos -t bin/sprgame.tap --turbotape on
```

Record 0 is the player and every later record is a collectible.  Move with
the arrow keys; touching an item moves it to a new spawn point with
`spr_setpos` and scores a point.  After every item has been touched once,
the round resets by repositioning the sprites (the collection is not
reloaded) and the best score is kept.  Text mode shows `SCORE` followed by
one star per point on the top row; HIRES mode draws the current score in
columns 0–2 and the best score in columns 4–6 of the top-left bitmap HUD.
To play with your own collection, load it first and then load
`bin/sprgame.bin` at `$0500`, or rebuild the game tape with your file in
place of the sample.

## Designing sprites

The separate [sprite-editor](sprite-editor/README.md) project is a BASIC
pixel designer for the Oric-1 and Atmos.  It edits low-res text glyphs and
HIRES bitmaps on a scrolling canvas with a cell grid, and saves a
collection of up to six sprites in the definition format used by
`spr_new` and `sprh_new`:

```sh
oricutron -m atmos -t sprite-editor/bin/spredit.tap --turbotape on
```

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
`sprh_new`, `sprh_begin`, `sprh_end`, `sprh_move`, `sprh_move_solid`,
`sprh_move_dir`, `sprh_colour`, `sprh_touch`).  `x` is a pixel column in `6..234-6*w`, so
sprites move in one-pixel steps; `y` is a pixel row (0..199-h).  Each
bitmap byte holds six pixels in bits 0–5, with bit 0 leftmost.  The
drawing code shifts the bitmap by `x MOD 6`, so a byte's pixels can span
neighbouring screen bytes:

```asm
.include "sprhires.inc"
.import sprh_init, sprh_new, sprh_move_solid
.import sprh_dx, sprh_dy

        jsr sprh_init         ; select HIRES, clear the bitmap screen

        ldx #<ship_def
        ldy #>ship_def
        jsr sprh_new

loop:
        lda #1
        sta sprh_dx
        lda #0
        sta sprh_dy
        ldx #0
        jsr sprh_move_solid   ; erase, move and redraw in one call
        jmp loop

ship_def:
        .byte 108, 100, 3, 2, 6    ; x, y, w, h, ink
        .byte $00, $07, $00
        .byte $3F, $3F, $3F
```

`sprh_init` switches the ULA to 50 Hz HIRES and fills the screen with
blank pixel bytes.  To return to text later, write `SPRH_TEXTMODE` (`$1A`)
to `$BFDF`.

For solid animation, `sprh_move_solid` draws the new image over the old
one and restores only the old bytes the new image does not cover, so the
sprite is never blank.  It checks the destination like `sprh_move`, but
masks out the sprite's own old ink, so the sprite does not block itself
while other sprites drawn over it still do.  A move that stays inside the
bytes the sprite already covers skips the check altogether.  The HIRES C
demo uses it.  The `sprh_begin`/`sprh_end` pair is still available when a
whole frame should be erased and redrawn together.

On a 1 MHz Oric, drawing two 36x8 sprites takes about 22,100 cycles
(~22 ms) and erasing them about 6,600 cycles; the six-phase pixel shift is
unrolled.  A composite move of one sprite costs about 17,200 cycles when
it stays in the bytes the sprite already covers and about 33,900 when it
crosses into new ones.  The draw keeps each sprite's shifted image in a
per-slot cache, so the check masks the old image row by row without
re-shifting it, and a sprite with a sparse first row does not block
itself.  A crossing move is therefore cheaper than erasing and redrawing
the whole frame (about 34,900), and it never leaves the sprite blank.

### Calling from BASIC

`make` also builds the text library with a BASIC bridge.  The module loads
at `$9800`–`$9FFF`, the free 2K block above the BASIC program area, and is
driven with `CALL` and `POKE`: the inputs live in a parameter block and
every result is left in a status byte.

```basic
10 HIMEM 37632 : REM $9300: reserve $9300-$9FFF
20 CLOAD""     : REM load SPRCODE (bin/sprbasic.tap)
30 CALL 38912  : REM sprb_init
40 POKE 38978,10 : POKE 38979,12 : POKE 38980,2 : POKE 38981,2
50 POKE 38982,3
60 POKE 38983,96 : POKE 38984,97 : POKE 38985,98 : POKE 38986,99
70 CALL 38915 : IF PEEK(39003)=255 THEN PRINT "SPRITE ERROR" : END
80 CALL 38924 : CALL 38927
```

The per-entry addresses and the whole parameter block are tabulated in
[docs/API.md](docs/API.md#calling-from-basic).  `src/sprbasic.bas` is a
two-sprite demo; with `bas2tap` present, `make` builds it into
`bin/sprbasic_demo.tap`, which loads the module itself with `CLOAD""`.

### Calling from C

`src/sprlib.h` and `src/sprhires.h` declare the same routines for C.
Link `sprlib.o`, `sprbasic.o` and `sprlib_c.o`, plus `sprhires.o`,
`sprhb.o` and `sprhires_c.o` for HIRES.  `src/oric_c.cfg` is a ready cc65
configuration that places the program at `$0500`, aligns the undo buffers
and moves the cc65 runtime zero page clear of the library's:

```c
#include "sprlib.h"

static const unsigned char ship[] = { 10, 12, 2, 2, 3,
                                      0x60, 0x61, 0x62, 0x63 };

void main(void)
{
    unsigned char slot;
    spr_init();
    slot = spr_new(ship);
    /* spr_begin(); move; spr_end(); ... */
}
```

`make` builds `src/demo_c.c` into `bin/sprcdemo.bin` and
`bin/sprcdemo.tap`, `src/demo_c_hires.c` into `bin/sprcdemoh.bin` and
`bin/sprcdemoh.tap`, `src/demo_c_cross.c` into `bin/sprcross.bin` and
`bin/sprcross.tap`, and `src/demo_c_low.c` into `bin/sprlow.bin` and
`bin/sprlow.tap`.  The crossing example runs two arrows toward each
other on adjacent rows with `sprh_move_solid`, so they pass without a
trail and neither is ever blank.  The low-screen example keeps two
sprites in rows 128-199 and bounces them vertically, covering the Y
clamp above row 127.  See
[docs/API.md](docs/API.md#calling-from-c) for the contracts and the
linker requirements.

OSDK links XA assembly source rather than ca65 objects, so
`src/sprlib_osdk.c` implements the same API against the prebuilt `$9800`
module: load `bin/sprbasic.tap` first, then the C program.  See
[docs/API.md](docs/API.md#osdk-c).

See **[docs/API.md](docs/API.md)** for every routine's entry and exit
registers, the sprite definition format, colour/attribute rules, collision
semantics and limitations.

## Screenshots

Text-mode C demo (`bin/sprcdemo.tap`):

![Text-mode C demo](shots/sprcdemo.png)

HIRES C demo (`bin/sprcdemoh.tap`):

![HIRES C demo](shots/sprcdemoh.png)

HIRES crossing example (`bin/sprcross.tap`):

![HIRES crossing example](shots/sprcross.png)

HIRES low-screen demo (`bin/sprlow.tap`):

![HIRES low-screen demo](shots/sprlow.png)

BASIC binding (`bin/sprbasic.tap` driven from BASIC):

![BASIC binding](shots/sprbasic.png)

The BASIC shot was captured by loading `bin/sprbasic.tap` and driving the
module from BASIC:

```basic
HIMEM 37632 : CLOAD"" : CALL 38912
POKE 38978,10 : POKE 38979,12 : POKE 38980,2 : POKE 38981,2 : POKE 38982,3
POKE 38983,96 : POKE 38984,97 : POKE 38985,98 : POKE 38986,99
CALL 38915 : CALL 38924 : CALL 38927
```

### Capturing the screenshots

All five are captures of the Oricutron window, cropped to the display
area and scaled 2x with nearest-neighbour.  Mount the tape and let it
autorun:

```sh
/Applications/Oricutron/oricutron -m atmos -R soft --scanlines off \
    -w -t bin/sprcdemoh.tap --turbotape on
```

The window is 640x752 at (640,118) on a 1920x1080 screen and the display
area is (80,46)-(560,494) inside it.  The HIRES picture is the 480x400
crop at (720,164), scaled to 960x800; the text screen is the 480x448 crop
at the same origin, scaled to 960x896.  `screencapture -x` grabs the
frame.  The crossing shot uses the same HIRES crop; wait until the two
arrows are near the middle so both are visible.

For the BASIC shot, mount `bin/sprbasic.tap` instead and type the lines
above.  Oricutron ignores synthetic key taps because the Oric scans the
keyboard at 50 Hz, so copy each line with `pbcopy`, press F12 to paste it,
and hold Return for a few frames.

## Memory use

| Item | Size |
| --- | --- |
| Text code (including jump table) | 1167 bytes |
| Text row address tables | 56 bytes |
| Text slot state | 83 bytes |
| Text undo buffer (`SPRTAB`, page aligned) | 256 bytes |
| **Text total** | **1562 bytes** |
| BASIC bridge (jump table, parameter block, wrappers) | 247 bytes |
| **BASIC module at `$9800` (text library + bridge, padded to 2K)** | **2048 bytes** |
| Text zero page (`$F0`–`$F7`) | 8 bytes |
| HIRES code and direction tables (including jump table) | 3373 bytes |
| HIRES slot state | 367 bytes |
| HIRES undo and image buffers (`SPRHTAB`, page aligned) | 1024 bytes |
| **HIRES total** | **4764 bytes** |
| HIRES zero page (`$E8`–`$EF`) | 8 bytes |

The text demo binary is 2816 bytes, the HIRES demo is 5888 bytes, the
mode-switch demo is 8192 bytes, the import demo is 6912 bytes, the game
is 7936 bytes and the low-screen demo is 5888 bytes.  The import tapes are
7862 bytes, the chain tapes 8021 bytes and the game tapes 9044 bytes.  The
mode-switch, import and game binaries are larger because they link both
backends; the mode-switch demo also keeps a 768-byte copy of the text
charset.

## Machine support and testing

The text backend uses the standard Oric text screen (`$BB80`) and
character set (`$B400`); the HIRES backend uses the bitmap screen
(`$A000`–`$BF3F`).  Both use only the 6522/AY hardware already present on
all three machines and have no machine-specific code.

Verified with **Oricutron** on:

| Machine | Load | Verified |
| --- | --- | --- |
| Atmos | `sprdemo.tap`, `sprhires.tap`, `sprswitch.tap` autostart | Text and HIRES display, colours, four-way and diagonal movement, collisions, border blocking, sprite restore, pixel positions and mode switching |
| Oric-1 | `sprdemo.tap`, `sprhires.tap`, `sprswitch.tap` autostart | Text and HIRES display, colours, movement, collisions and mode switching |
| Telestrat/Stratos | the raw `.bin` files at `$0500` via Telemon | Text and HIRES display, colours, movement, collisions and mode switching |

`make test` runs the committed py65 regression test for the composite
HIRES move: patterned backgrounds, every shift phase, the screen bounds,
background and sprite blocking, a bitmap whose rows differ, a sparse first
row, a 6-byte sprite at a nonzero phase, all eight slots, and parity with
the erase-and-redraw frame.  `make bench` prints the cycle counts the
performance figures above come from.

The import routines and demo were verified in py65 against the linked
binaries: text records uploaded their glyphs under separate code runs, a
HIRES record was accepted and an oversized one rejected, and the demo drew
both sample collections.  The game was verified in py65 for both modes:
it loaded the records, drew the player and items, respawned a collected
item with `spr_setpos`, banked the best score and reset a completed round
without reloading the collection.  The import tapes were checked to contain the
sample collection at `$9C00` followed by the autorun viewer at `$0500`;
the chain tapes were checked to hold the BASIC loader, the collection and
the autorun program in that order.

The four one-tape chain/game tapes were then run end-to-end in Oricutron:
`CLOAD""` pasted at the prompt loaded the BASIC loader, which cleared the
ROM's autorun/language flags, loaded the collection at `$9C00` and then
the autorun viewer or game at `$0500`.  Oricutron's `-t` autoload types
`CLOAD""` itself, but on this build the double quotes do not reach the
Oric, so the paste is the reliable path.  That run exposed a
top-edge wrap where moving up from `y=0` produced `y=255`; both backends
now reject the wrapped coordinate, and py65 regression checks cover the
top edge.  A final run held the right arrow from boot: the HIRES player
reached the right boundary (`x=216`), collisions raised the best score to
3, and the HUD showed the reset current score with best `003`.

The BASIC and C bindings were checked in py65 against the linked binaries:
all thirteen BASIC entries (including pointer-based `sprb_newat`), the
parameter block, the `SPRCODE` tape header, and the text and HIRES C
wrappers were exercised, and the sprites they drew were read back from
screen memory.  The C wrappers were also run in Oricutron 1.2 on an Atmos:
a static test linked from the same objects loaded with `CLOAD""` and drew
both sprites with the expected inks.  The BASIC demo `src/sprbasic.bas` was
not run in Oricutron (it needs `bas2tap`), and the BASIC module was not
driven from BASIC in the emulator.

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
src/demo_switch.s automatic text/HIRES mode-switch demo
src/demo_import.s editor-collection import and animation demo
src/game.s       example game using a designer collection
src/chain.bas    BASIC two-file chain loader for the one-tape demos
src/oric.cfg     ld65 configuration (code at $0500, page-aligned undo)
src/sprbasic.s   BASIC/C parameter block, jump table and wrappers
src/sprbasic.cfg ld65 configuration for the BASIC module at $9800
src/sprbasic.bas BASIC demo (two bouncing sprites)
src/sprlib.h     C interface for the text library
src/sprlib_c.c   C wrappers for the text library
src/sprhires.h   C interface for the HIRES module
src/sprhires_c.c C wrappers for the HIRES module
src/sprhb.s      HIRES bridge for the C wrappers
src/demo_c.c     C example
src/demo_c_hires.c HIRES C example
src/sprlib_osdk.h C interface for OSDK (fixed-address module)
src/sprlib_osdk.c OSDK C binding
src/oric_c.cfg   ld65 configuration for C programs at $0500
Makefile         build all tapes and raw binaries
bin/             release demo binaries
docs/API.md      complete developer interface
sprite-editor/   BASIC pixel designer and binary format (separate project)
```

## Limitations

- The text backend has 40 x 28 character cells, 6 x 8 pixels per cell,
  and no sub-cell positioning.  The HIRES backend positions sprites to
  the pixel horizontally and vertically, but its ink/background attribute
  margins still occupy whole six-pixel cells.
- Each sprite is one colour per frame; the paper colour is not changed.
- `sprh_move_solid` checks only the destination, not the path, like
  `sprh_move`; keep the deltas small.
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

## Licence

Released under the DILLIGAF licence (version 1).  See [LICENSE](LICENSE)
for the full terms.  In short: do what you like with it, there are no
guarantees.
