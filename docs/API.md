# Oric Sprite Library — API reference

All routines are ordinary 6502 `JSR` targets.  Arguments are passed in
registers or in the library's two byte variables `spr_dx` and `spr_dy`.
The text library uses zero page `$F0`–`$F7`; the optional HIRES module
uses `$E8`–`$EF`.  Keep those bytes free.  The text API is described
first; the HIRES module follows the same model with an `sprh_` prefix.

Tested with cc65 2.19 (`ca65`/`ld65`), on Oricutron 1.2 WIP rev `002279f`
(Atmos, Oric-1 and Telestrat machine models).

## Contents

- [Screen model](#screen-model)
- [Sprite definitions](#sprite-definitions)
- [Importing designer sprites](#importing-designer-sprites)
- [The frame model](#the-frame-model)
- [Routine summary](#routine-summary)
- [Routine contracts](#routine-contracts)
- [Colours and attributes](#colours-and-attributes)
- [Collision rules](#collision-rules)
- [HIRES module](#hires-module)
- [Memory and linker requirements](#memory-and-linker-requirements)
- [Jump table](#jump-table)
- [Calling from BASIC](#calling-from-basic)
- [Calling from C](#calling-from-c)
- [Loading the demo](#loading-the-demo)
- [Limitations](#limitations)
- [Verification](#verification)

## Screen model

The Oric text screen is 40 columns by 28 rows at `$BB80`.  Each character
cell is 6 by 8 pixels and is defined by an 8-byte glyph in the character
set at `$B400` (printable code `$20` starts at `$B500`).  The 48K
Oric-1/Atmos memory map is assumed; the Telestrat/Stratos uses the same
text-screen addresses.

A sprite is a rectangle of `w` by `h` **character cells**, with
`1 <= w <= 4` and `1 <= h <= 4`:

```
                 x-1   x          x+w
                  |    |           |
                  v    v           v
        row y     [ink][glyph ...][bg ]
        row y+1   [ink][glyph ...][bg ]
        ...
```

The columns at `x-1` and `x+w` are attribute cells: the library writes
the sprite's ink at `x-1` and restores `spr_bgink` at `x+w`.  Both cells
are blanked.  The drawable sprite rectangle is therefore `w+2` cells
wide, and both margin cells must be kept clear of other graphics.

Coordinates are cells, not pixels:

| Value | Range |
| --- | --- |
| `x` | `1 .. 39-w` |
| `y` | `0 .. 27-h` |

`x` cannot be zero because a left ink attribute is always written;
`x+w` cannot exceed 39 because the restore attribute is written there.
`y=0` is the top text row; a sprite of height 4 can start at `y=24` and
uses rows 24–27.

## Sprite definitions

`spr_new` takes a pointer in `X` (low byte) and `Y` (high byte) to a
definition block:

```
offset  size  meaning
0       1     x        initial column, 1..39-w
1       1     y        initial row, 0..27-h
2       1     w        width in cells, 1..4
3       1     h        height in cells, 1..4
4       1     ink      ink colour 0..7 (masked with 7)
5       w*h   shape    screen codes, row by row, left to right
```

Example, a 2x2 ship in red:

```asm
ship_def:
        .byte 10, 12, 2, 2, 2
        .byte $60, $61
        .byte $62, $63
```

The shape bytes are **screen codes**, not pixel data.  Codes `$00`–`$1F`
are attributes/control codes and must not be used.  Use printable codes
from the ROM font, or upload four custom glyphs first:

```asm
        lda #$60
        ldx #<glyph60
        ldy #>glyph60
        jsr spr_glyph
        ; ... repeat for $61..$63
```

The library stores a pointer to the shape bytes; it does **not** copy
them.  The definition block must remain in memory for as long as the
sprite exists.  The `x`, `y`, `w`, `h` and `ink` fields are copied.

`spr_new` validates the dimensions and bounds.  On success it returns
the slot and marks the sprite live.  On failure (`w`/`h` out of range,
`x`/`y` out of bounds, or no free slot) it returns `$FF` and leaves the
slot not live.  It writes the copied fields before validation, so do not
rely on a failed slot's contents.

## Importing designer sprites

The [sprite designer](../sprite-editor/README.md) saves its output in the
same definition layout.  A text sprite can therefore be imported with one
call instead of uploading glyphs by hand:

```asm
        ldx #<$9C05        ; block: x,y,w,h,ink, codes, glyphs
        ldy #>$9C05
        jsr spr_load       ; A = slot or $FF
```

`spr_load` reads the first screen code from offset 5 of the block, uploads
`w*h` glyphs from the trailing glyph area with `spr_glyph`, then calls
`spr_new`.  The block header and codes are at offsets 0–4 and 5–`5+w*h-1`;
the glyphs follow at `5+w*h`, eight bytes per cell.  The code run must stay
inside `$20..$7F`.

For HIRES, the block is already a `sprh_new` definition, so the import is
one call:

```asm
        ldx #<$9C05
        ldy #>$9C05
        jsr sprh_load      ; A = slot or $FF
```

A collection saved by the designer starts with a five-byte header at
`$9C00`: `'S'`, `'P'`, version 1, mode (1 = text, 2 = HIRES), count.  The
records start at `$9C05`, each 149 bytes, so record `i` is
`$9C00 + 5 + i*149`.  Pass that record address directly to `spr_load` or
`sprh_load`.  A standalone 149-byte block from an older single-sprite save
can still be passed to the same routines.

## The frame model

Sprites are save-under/restore sprites.  Use one begin/end pair per
frame:

```asm
frame:
        jsr spr_begin       ; 1. erase every visible sprite
        ; 2. move sprites, read input, test collisions
        ;    the screen now contains only the background
        jsr spr_end         ; 3. draw every live sprite
        jmp frame
```

1. **`spr_begin`** walks slots 7 down to 0 and erases each visible
   sprite by copying its saved cells back.  Reverse order unwinds
   overlaps correctly.  Afterwards no sprite is marked visible and the
   screen is background only.
2. **Game logic** runs with only the background visible.  This is the
   correct time to call `spr_move`, `spr_move_dir`, `spr_colour`,
   `spr_touch`, `spr_new` and `spr_delete`.  `spr_move`'s background
   test is only reliable in this phase.
3. **`spr_end`** walks slots 0 to 7 and draws every live sprite that is
   not already visible, saving the cells underneath.  Later slots are
   drawn on top of earlier slots.

Consequences:

- Do not draw or move sprites outside this cycle without first calling
  `spr_begin`; otherwise the saved-under data becomes stale.
- `spr_begin` and `spr_end` are idempotent in the normal case: a second
  `spr_begin` finds nothing visible, and a second `spr_end` finds every
  live sprite already visible.
- Overlapping sprites are visually resolved by slot order (higher slot
  wins).  Collision detection is independent of drawing order.
- A sprite created with `spr_new` between `spr_begin` and `spr_end` is
  drawn by that `spr_end`.
- `spr_delete` just clears the slot; delete it during the frame so its
  old image has already been erased by `spr_begin`.

## Routine summary

| Routine | Jump offset | Entry | Result |
| --- | --- | --- | --- |
| `spr_init` | 0 | — | Clear screen and sprite list |
| `spr_new` | 3 | `X/Y` = definition pointer | `A` = slot or `$FF`, `X` = slot |
| `spr_delete` | 6 | `X` = slot | Slot is no longer live |
| `spr_begin` | 9 | — | Erase all visible sprites |
| `spr_end` | 12 | — | Draw all live sprites |
| `spr_move` | 15 | `X` = slot, `spr_dx`/`spr_dy` | `A` = collision flags |
| `spr_move_dir` | 18 | `X` = slot, `A` = direction 0–7 | `A` = collision flags |
| `spr_colour` | 21 | `X` = slot, `A` = ink 0–7 | Ink changed |
| `spr_touch` | 24 | `X` = slot A, `Y` = slot B | `A` = 1 overlap, 0 no |
| `spr_glyph` | 27 | `A` = code, `X/Y` = 8-byte glyph | Glyph uploaded |
| `spr_load` | 30 | `X/Y` = editor block | `A` = slot or `$FF` |
| `spr_setpos` | 33 | `X` = slot, `A` = x, `Y` = y | `A` = 1 valid, 0 invalid |

The jump offset is the byte offset from `spr_jumps`; every entry is a
three-byte `JMP`.  The table's address depends on where the library is
linked.  Direct calls to the routine labels are normal; the table is
provided for tables of routines and for callers that look up
`spr_jumps` in the linker map.

## Routine contracts

### `spr_init`

```
in:   none
out:  none
```

Fills the whole text screen (`$BB80`–`$BFDF`, 1120 bytes) with spaces,
clears all eight slot flags, sets `spr_dx` and `spr_dy` to 0, and sets
`spr_bgink` to 7 (white).  It also clears bit 0 of `$026A`, the ROM's
cursor-on flag, so the text cursor does not blink over the cleared screen;
the ROM turns it back on at the next `Ready` prompt.  It does not upload
glyphs.  Call once at startup.  Clobbers `A`, `X`, `Y` and the library's
zero-page scratch.

### `spr_new`

```
in:   X = low byte of definition address
      Y = high byte of definition address
out:  A = slot 0..7, or $FF if no slot / invalid definition
      X = slot on success; undefined on failure
```

Allocates the lowest slot whose live bit is clear, copies `x`, `y`, `w`,
`h` and `ink`, and points the slot at the shape bytes.  Validation:

- `1 <= w <= 4`
- `1 <= h <= 4`
- `1 <= x` and `x+w <= 39`
- `y+h <= 28`

The new sprite is live but not visible until the next `spr_end`.
Clobbers `A`, `X`, `Y` and zero-page scratch.

### `spr_load`

```
in:   X = low byte of editor block address
      Y = high byte of editor block address
out:  A = slot 0..7, or $FF if no slot / invalid block
```

Imports a text block: five-byte header (`x,y,w,h,ink`), `w*h` screen codes,
then `w*h*8` glyph bytes.  The first code is read from offset 5; all codes
in the run must be printable (`$20..$7F`).  The glyphs are uploaded with
`spr_glyph` under those codes, then `spr_new` validates and registers the
sprite.  This is the one-call import for designer output; the block must
stay resident.  Clobbers the same registers and zero-page scratch as
`spr_new` and `spr_glyph`.

### `spr_delete`

```
in:   X = slot 0..7
out:  none
```

Clears the slot's live and visible flags.  It does not touch the screen.
Call it between `spr_begin` and `spr_end`, after the old image has been
erased.  Clobbers `A` only.

### `spr_begin`

```
in:   none
out:  none
```

Erases all visible sprites in reverse slot order by restoring their saved
cells.  Clears every visible flag.  Clobbers `A`, `X`, `Y` and
zero-page scratch.

### `spr_end`

```
in:   none
out:  none
```

Draws every live, not-yet-visible sprite in forward slot order.  For each
row it saves `w+2` cells, writes the ink attribute at `x-1`, writes the
`w` glyph codes, and writes `spr_bgink` at `x+w`.  Sets the visible flag.
Clobbers `A`, `X`, `Y` and zero-page scratch.

### `spr_move`

```
in:   X = slot 0..7
      spr_dx = signed X delta (normally -1, 0 or +1)
      spr_dy = signed Y delta (normally -1, 0 or +1)
out:  A = flags: bit 0 set if X was blocked
                 bit 1 set if Y was blocked
      X preserved; Y clobbered
```

The two axes are tested independently, so a sprite can slide along a
wall.  X is applied first, then Y, each after checking the destination
rectangle.  A move is rejected if it would leave the allowed range or if
any glyph cell in the destination contains a **solid background
character**.

Only the destination is tested, not the cells along the path.  Use a
delta of -1, 0 or +1 per call.  Other sprites are not obstacles; use
`spr_touch` for sprite-to-sprite collision.

Call after `spr_begin`, while only the background is visible.

### `spr_move_dir`

```
in:   X = slot 0..7
      A = direction:
            0 up          1 up-right    2 right      3 down-right
            4 down        5 down-left   6 left       7 up-left
out:  A = collision flags, as for spr_move
      X preserved; Y clobbered
```

Converts the direction to `spr_dx`/`spr_dy` and jumps to `spr_move`.
Directions outside 0–7 index beyond the direction table and are not
supported.  The library's direction constants are `SPR_UP` through
`SPR_UPLEFT` in `sprlib.inc`.

### `spr_setpos`

```
in:   X = slot 0..7
      A = x (1..39-w)
      Y = y (0..27-h)
out:  A = 1 if the position is valid, 0 otherwise
```

Sets the slot's `x` and `y` directly.  Bounds are the same as `spr_new`.
The routine does not draw or erase anything; call it between `spr_begin`
and `spr_end`, after the old image has been erased, or before the sprite
is first drawn.  On failure the old position is kept.  `X` and `Y` are
preserved.

### `spr_colour`

```
in:   X = slot 0..7
      A = ink colour (masked with 7)
out:  A = the masked ink value
```

Changes the slot's ink.  The new colour appears the next time the sprite
is drawn; a sprite already on screen keeps its old colour until the next
frame.  `X` and `Y` are preserved.

### `spr_touch`

```
in:   X = first slot 0..7
      Y = second slot 0..7
out:  A = 1 if the two sprite rectangles overlap, 0 otherwise
      Z = 1 when A is 0, Z = 0 when A is 1
      X = second slot; Y preserved
```

Axis-aligned rectangle overlap on the glyph rectangles
(`x..x+w-1`, `y..y+h-1`).  The attribute margins are not included.
Edges that merely touch do not overlap.  This is not pixel-mask
collision.  Both slots should be live; results for deleted slots are
undefined.

Typical use:

```asm
        ldx #PLAYER
        ldy #ENEMY
        jsr spr_touch
        beq no_hit          ; A=0
        ; hit
```

### `spr_glyph`

```
in:   A = printable screen code ($20..$7F)
      X = low byte of 8-byte glyph
      Y = high byte of 8-byte glyph
out:  A undefined; X preserved; Y clobbered (nothing is written if the
      code is outside $20..$7F)
```

Copies eight bytes to the character set address `$B400 + code*8`.
Printable code `$20` therefore writes `$B500`; code `$60` writes
`$B700`.  Upload glyphs once, before drawing sprites that use them.
Codes below `$20` are attributes/control codes, and codes `$80` and
above are outside the supported printable range; both are ignored.

Each glyph byte is one pixel row, top row first:

```
bit  5 4 3 2 1 0
     * * * * * *
     ^           ^
   leftmost    rightmost
```

Bits 7 and 6 are not displayed by the Oric text ULA.  A set bit is an
ink pixel, a clear bit is paper.  The library does not save or restore
the character set; uploading a code replaces the current glyph for that
code everywhere on screen.

## Colours and attributes

Oric text attributes are serial: an attribute byte occupies a character
cell and changes the ink/paper/charset for the rest of that text row.
The ULA resets attributes at the start of each row.

For every sprite row the library writes:

| Cell | Byte |
| --- | --- |
| `x-1` | sprite ink (0–7) |
| `x .. x+w-1` | the sprite's screen codes |
| `x+w` | `spr_bgink` (default 7) |

`spr_bgink` is the colour restored after the sprite.  It applies to the
remainder of that row, not just the next cell.  If the surrounding
background is not white, set it before drawing:

```asm
        lda #4
        sta spr_bgink
```

The paper colour is never changed.  The two attribute cells are blank,
so the sprite's visual footprint is `w+2` cells; keep the cells at
`x-1` and `x+w` clear.  A sprite at the right edge will blank the
character in column 39, and a sprite at the left edge blanks column 0.

`spr_new` masks the definition's ink with 7, and `spr_colour` masks its
argument with 7.  Black (0) is a valid ink but is invisible on the
default black paper.

## Collision rules

### Background collision (`spr_move`)

For every glyph cell of the destination rectangle, the screen byte is
read:

- space (`$20`) — clear
- any other byte `>= $20` — solid, move rejected
- any byte `< $20` — clear (attributes are not treated as walls)

Out-of-range destinations are rejected: `x < 1`, `x+w > 39`, or
`y+h > 28`.  The margins at `x-1`/`x+w` are not tested.  The returned
flags say which axis was blocked; a diagonal move can therefore succeed
on one axis and be blocked on the other.

Because the test reads screen bytes, call `spr_move` after `spr_begin`.
Otherwise a sprite's own glyphs or another sprite's glyphs can be seen as
solid background.

### Sprite collision (`spr_touch`)

The test is:

```
ax < bx+bw  and  bx < ax+aw  and
ay < by+bh  and  by < ay+ah
```

It uses the current `x`, `y`, `w`, `h` values, so call it after movement.
It is independent of `spr_begin`/`spr_end` and independent of visibility.

## HIRES module

`sprhires.s` is an optional backend for the Oric HIRES bitmap screen.  It
uses the same eight-slot table design and frame model as the text library,
but draws pixels.  The text library is independent; a program can link
both, but only one video mode is displayed at a time.

### HIRES screen model

The HIRES screen is 240 by 200 pixels in 8000 bytes at `$A000`–`$BF3F`:
40 bytes per row, 200 rows, six pixels per byte.  Bit 0 is the leftmost
pixel:

```
byte:  bit 5 4 3 2 1 0
       pixel 5 4 3 2 1 0
```

A byte with bits 5 and 6 clear is a serial attribute: values 0–7 select
ink, 16–23 paper, 24–31 the video mode and 8–15 text style.  `sprh_init`
writes `$1E` to `$BFDF` to select 50 Hz HIRES and fills the screen with
`$40`, a pixel byte with bit 6 set and no pixels.  (`$00` would be an
ink-0 attribute and would black out the rest of every row.)

A sprite is `w` byte columns by `h` pixel rows, `1 <= w <= 6`,
`1 <= h <= 8`.  For each row the library writes:

| Cell | Byte |
| --- | --- |
| `x-1` | sprite ink 0–7 |
| `x .. x+w-1` | `$40 OR bitmap byte` |
| `x+w` | `sprh_bgink` 0–7 |

The two attribute cells always occupy six visible pixels, so the visible
footprint is `w+2` bytes and both margins must be kept clear.  Horizontal
coordinates are pixel columns; `sprh_end` shifts the bitmap by `x MOD 6`
and composes neighbouring screen bytes, so sprites move in one-pixel
steps.  Vertical coordinates are pixel rows.  An attribute cell shows the
paper colour, which is black unless the background changes it; this is
the normal 6-pixel gap beside a sprite.

### HIRES definitions

`sprh_new` takes the same five-byte header followed by `w*h` bitmap
bytes:

```asm
ship_def:
        .byte 108, 100, 3, 2, 6   ; x, y, w, h, ink
        .byte $00, $07, $00       ; row 0, six pixels per byte
        .byte $3F, $3F, $3F       ; row 1
```

Bit 0 is the leftmost of the six pixels; set pixels use the sprite ink.
Valid ranges are `6 <= x`, `x + 6*w <= 234`, `y + h <= 200`, `1 <= w <= 6`,
`1 <= h <= 8`; `ink` is masked with 7.  The shape bytes are referenced,
not copied, so the definition must stay resident.

### HIRES frame model

Identical to the text library: `sprh_begin`, game logic, `sprh_end`.
`sprh_new` is drawn by the next `sprh_end`; `sprh_delete` between
`sprh_begin` and `sprh_end` removes the slot after its image was erased.
Overlapping sprites are resolved by slot order.

### HIRES routines

| Routine | Jump offset | Entry | Result |
| --- | --- | --- | --- |
| `sprh_init` | 0 | — | Select HIRES, clear screen and slots |
| `sprh_new` | 3 | `X/Y` = definition pointer | `A` = slot or `$FF`, `X` = slot |
| `sprh_delete` | 6 | `X` = slot | Slot cleared |
| `sprh_begin` | 9 | — | Erase all visible sprites |
| `sprh_end` | 12 | — | Draw all live sprites |
| `sprh_move` | 15 | `X` = slot, `sprh_dx`/`sprh_dy` | `A` = collision flags |
| `sprh_move_solid` | — | `X` = slot, `sprh_dx`/`sprh_dy` | `A` = collision flags |
| `sprh_move_dir` | 18 | `X` = slot, `A` = direction 0–7 | `A` = collision flags |
| `sprh_colour` | 21 | `X` = slot, `A` = ink 0–7 | Ink changed |
| `sprh_touch` | 24 | `X`/`Y` = slots | `A` = 1 overlap, 0 no |
| `sprh_load` | 27 | `X/Y` = editor block | `A` = slot or `$FF` |
| `sprh_setpos` | 30 | `X` = slot, `A` = x, `Y` = y | `A` = 1 valid, 0 invalid |

The contracts match `spr_new`, `spr_delete`, `spr_begin`, `spr_end`,
`spr_move`, `spr_move_dir`, `spr_colour` and `spr_touch` from the text
section, with these differences:

- `sprh_init` also switches the ULA to 50 Hz HIRES, sets `sprh_bgink` to
  7, clears `sprh_dx`/`sprh_dy` and clears bit 0 of `$026A`, the ROM's
  cursor-on flag.  The text cursor would otherwise keep blinking in the
  last 24 rows of the bitmap, which overlap the text screen.  To return to
  text, write `$1A` (`SPRH_TEXTMODE`) to `$BFDF` and call `spr_init` or
  clear the text screen yourself.
- `sprh_dx` and `sprh_dy` are pixel-column and pixel-row deltas, normally
  -1, 0 or +1.  Only the destination is tested.
- `sprh_move`/`sprh_move_dir` treat a byte as solid when bits 5 and 6 are
  not both clear and any of bits 0–5 is set.  Attribute bytes are clear.
  Bounds are `x < 1`, `x+w > 39` and `y+h > 200`.
- `sprh_touch` compares pixel-accurate horizontal rectangles and
  pixel-row vertical rectangles.
- There is no `sprh_glyph`; the bitmap is part of the definition.
- `sprh_load` is the named import entry point for designer records and is
  a direct alias of `sprh_new`.
- `sprh_setpos` takes a pixel-column `x` (`6..234-6*w`) and pixel-row
  `y` (`0..199-h`) and has the same contract as `spr_setpos`.
- `sprh_bgink` defaults to 7 (white) and is written at `x+w` on every
  row.  Set it to the surrounding ink if the background is not white.

### HIRES memory

| Segment | Contents | Size |
| --- | --- | --- |
| `CODE` | routines, jump table and direction tables | 3373 bytes |
| `DATA` | slot arrays and scratch | 367 bytes |
| `SPRHTAB` | eight 72-byte undo areas and eight 56-byte image caches | 1024 bytes |

Total HIRES footprint: 4764 bytes plus 8 bytes of zero page at `$E8`–`$EF`
(`sprh_dst`, `sprh_src`, `sprh_undo`, `sprh_p`).  `SPRHTAB` must
be page aligned; the undo and image pointers are `sprh_undo_tab + slot*72`
and `sprh_img_tab + slot*56`.  In the supplied build the jump table starts
at `$07AD`, code runs to `$14D9`, and the tables follow at `$1700`–`$1AFF`.

## Memory and linker requirements

### Zero page

The library reserves eight bytes:

| Address | Symbol | Use |
| --- | --- | --- |
| `$F0`/`$F1` | `spr_dst` | screen destination pointer |
| `$F2`/`$F3` | `spr_src` | shape/glyph source pointer |
| `$F4`/`$F5` | `spr_undo` | saved-cell cursor |
| `$F6`/`$F7` | `spr_p` | scan/definition pointer |

Change `SPR_ZP` in `sprlib.inc` if your program needs a different page.
Do not call the library from an interrupt while the main program uses
it; it is not re-entrant.

### Segments

The library emits:

| Segment | Contents | Size |
| --- | --- | --- |
| `CODE` | routines and jump table | 1167 bytes |
| `RODATA` | 28 row-address low bytes, 28 high bytes | 56 bytes |
| `DATA` | slot arrays and scratch | 83 bytes |
| `SPRTAB` | eight 32-byte undo areas | 256 bytes |

Total text footprint: 1562 bytes.

`SPRTAB` **must be page aligned**, because the undo pointer is formed by
putting the slot number in the low byte and the page in the high byte.
The HIRES module's `SPRHTAB` (1024 bytes) must be page aligned too; it
uses `slot*72` addressing.  Its zero page is separate (`$E8`–`$EF`), so
both modules may be linked, though only one can be displayed at a time.
The supplied `src/oric.cfg` does this with:

```
SEGMENTS {
    SPRTAB:  load = RAM, type = rw, align = $100;
    SPRHTAB: load = RAM, type = rw, align = $100;
}
```

The second line is only needed when linking `sprhires.s`.  If you use your
own linker configuration, add the lines you need.  The other
segments can be placed anywhere in RAM.  The library has no fixed load
address; the supplied tape loads at `$0500`, but the code is relocatable
as long as it is linked for the address where it will run.

The undo buffer is large enough for the worst case: a 4x4 sprite needs
`(4+2) * 4 = 24` bytes per slot, and 32 bytes are reserved.

### Screen and charset

The text library reads and writes the standard text screen at `$BB80`
and the character set at `$B400`.  It assumes text mode and does not
switch modes or save the screen; `spr_init` overwrites the whole 40x28
screen.  The HIRES module uses `$A000`–`$BF3F` and selects HIRES itself;
`sprh_init` overwrites the whole bitmap screen.

## Jump table

`spr_jumps` is the first label in the library's `CODE` segment:

```
offset  routine
0       spr_init
3       spr_new
6       spr_delete
9       spr_begin
12      spr_end
15      spr_move
18      spr_move_dir
21      spr_colour
24      spr_touch
27      spr_glyph
30      spr_load
33      spr_setpos
```

Each entry is `JMP routine` (three bytes).  The table's address is not
fixed by the library; look up `spr_jumps` in your linker map.  The
supplied build places it at `$0853` (code then runs to `$0CD9`).

The HIRES jump table `sprh_jumps` has the same layout with eleven entries:

```
offset  routine
0       sprh_init
3       sprh_new
6       sprh_delete
9       sprh_begin
12      sprh_end
15      sprh_move
18      sprh_move_dir
21      sprh_colour
24      sprh_touch
27      sprh_load
30      sprh_setpos
```

The supplied HIRES build places it at `$07AD` (code then runs to `$0D51`).

## Calling from BASIC

BASIC has `CALL` but cannot pass registers, so the text library is reached
through a parameter block: POKE the inputs, CALL an entry and PEEK the
result.  The bridge is text-mode only, because BASIC itself uses the text
screen.  The HIRES backend is available from C, not from BASIC.

`make` builds the module as `bin/sprbasic.bin` (2048 bytes) and as the
autorun-off tape `bin/sprbasic.tap` (`SPRCODE`).  The module occupies
`$9800`–`$9FFF`, the free 2K block above the BASIC program area and below
the HIRES screen.  Lower `HIMEM` before loading it:

```basic
10 HIMEM 37632 : REM $9300: reserve $9300-$9FFF
20 CLOAD""     : REM load SPRCODE
30 CALL 38912  : REM sprb_init ($9800)
```

`HIMEM 37888` (`$9400`) is enough for the module alone; the lower value
leaves `$9300`–`$97FF` for definition blocks or a designer collection.
`bin/sprbasic.bin` is the same 2048-byte module without the tape wrapper:
load it at `$9800` with another loader (for example on Telestrat/Stratos)
and call the same addresses.  The addresses below are fixed by
`src/sprbasic.cfg`; relinking with that configuration keeps them.  Oric-1
BASIC does not accept hexadecimal `POKE` addresses, so the tables give
decimal values.

### BASIC entry points

| Address | Decimal | Routine | Inputs | Status |
| --- | --- | --- | --- | --- |
| `$9800` | 38912 | `sprb_init` | — | — |
| `$9803` | 38915 | `sprb_new` | fixed definition at `$9842` | slot or `$FF` |
| `$9806` | 38918 | `sprb_load` | pointer at `$985C` | slot or `$FF` |
| `$9809` | 38921 | `sprb_delete` | `slot` | — |
| `$980C` | 38924 | `sprb_begin` | — | — |
| `$980F` | 38927 | `sprb_end` | — | — |
| `$9812` | 38930 | `sprb_move` | `slot`, `dx`, `dy` | collision flags |
| `$9815` | 38933 | `sprb_move_dir` | `slot`, `dir` | collision flags |
| `$9818` | 38936 | `sprb_setpos` | `slot`, `x`, `y` | 1 valid, 0 invalid |
| `$981B` | 38939 | `sprb_colour` | `slot`, `ink` | masked ink |
| `$981E` | 38942 | `sprb_touch` | `slot`, `slot2` | 1 overlap, 0 no |
| `$9821` | 38945 | `sprb_glyph` | `code`, glyph at `$985E` | — |
| `$9824` | 38948 | `sprb_newat` | pointer at `$985C` | slot or `$FF` |

Every entry stores its byte result in `sprb_status` (`PEEK(39003)`); BASIC
cannot read the accumulator.  `sprb_new` uses the fixed definition block,
`sprb_newat` uses the address in the pointer, so several sprites can keep
their definitions in reserved memory.

### BASIC parameter block

| Address | Decimal | Symbol | Use |
| --- | --- | --- | --- |
| `$9840` | 38976 | `slot` | slot for single-slot calls |
| `$9841` | 38977 | `slot2` | second slot for `sprb_touch` |
| `$9842` | 38978 | `x` | definition X, and `setpos` X |
| `$9843` | 38979 | `y` | definition Y, and `setpos` Y |
| `$9844` | 38980 | `w` | width in cells |
| `$9845` | 38981 | `h` | height in cells |
| `$9846` | 38982 | `ink` | definition ink, and `colour` ink |
| `$9847` | 38983 | `shape` | 16 bytes of screen codes (`$9847`–`$9856`) |
| `$9857` | 38999 | `dir` | direction 0–7 |
| `$9858` | 39000 | `dx` | X delta, 255 means -1 |
| `$9859` | 39001 | `dy` | Y delta, 255 means -1 |
| `$985A` | 39002 | `code` | screen code for `sprb_glyph` |
| `$985B` | 39003 | `status` | result of the last call |
| `$985C` | 39004 | `ptr` | 16-bit address, low byte first |
| `$985E` | 39006 | `glyphbuf` | eight glyph bytes (`$985E`–`$9865`) |

`x`, `y` and `shape` form the definition block used by `sprb_new`: POKE
`x,y,w,h,ink` into `$9842`–`$9846` and the `w*h` codes after them.  The
library keeps a pointer to those shape bytes, so this one buffer describes
one sprite; build further blocks in reserved memory and use `sprb_newat`.
Bounds are `1 <= x`, `x+w <= 39`, `y+h <= 28`, `w` and `h` 1–4, ink 0–7.

A complete bounce, one sprite:

```basic
10 HIMEM 37632 : CLOAD"" : CALL 38912
20 POKE 38978,10 : POKE 38979,12 : POKE 38980,2 : POKE 38981,2 : POKE 38982,3
30 POKE 38983,96 : POKE 38984,97 : POKE 38985,98 : POKE 38986,99
40 CALL 38915 : S=PEEK(39003)
50 D=1
60 CALL 38924 : REM begin
70 POKE 38976,S : POKE 39000,D : POKE 39001,0
80 CALL 38930 : F=PEEK(39003)
90 CALL 38927 : REM end
100 IF F AND 1 THEN D=256-D
110 GOTO 60
```

Use one `sprb_begin`/`sprb_end` pair per frame, exactly as the assembly
frame model: move and test collisions between them.  `sprb_load` takes a
designer record (`DOKE 39004,address` first) and must not be pointed at the
module's own `$9800`–`$9FFF`.

`src/sprbasic.bas` is a two-sprite demo.  With `bas2tap` and the tape
helper scripts present, `make` builds it into `bin/sprbasic_demo.tap`: the
demo program comes first and `SPRCODE` second, so its `CLOAD""` loads the
module.

## Calling from C

`src/sprlib.h` declares the C interface for the text library and
`src/sprhires.h` the HIRES one; `src/sprlib_c.c` and `src/sprhires_c.c`
implement them on top of the same parameter block, so the C compiler does
all argument handling.  Function names, arguments, results and the frame
model match the assembly API.  Link the library, the bridge and the
wrappers:

```
sprlib.o    sprbasic.o    sprlib_c.o      text
sprhires.o  sprhb.o       sprhires_c.o    HIRES, optional
```

### C routines

| Text | HIRES | Arguments | Result |
| --- | --- | --- | --- |
| `spr_init` | `sprh_init` | — | — |
| `spr_new` | `sprh_new` | `const void *def` | slot or `SPR_NONE` |
| `spr_load` | `sprh_load` | `const void *block` | slot or `SPR_NONE` |
| `spr_delete` | `sprh_delete` | `slot` | — |
| `spr_begin` | `sprh_begin` | — | — |
| `spr_end` | `sprh_end` | — | — |
| `spr_move` | `sprh_move` | `slot, dx, dy` | collision flags |
| — | `sprh_move_solid` | `slot, dx, dy` | collision flags |
| `spr_move_dir` | `sprh_move_dir` | `slot, dir` | collision flags |
| `spr_setpos` | `sprh_setpos` | `slot, x, y` | 1 valid, 0 invalid |
| `spr_colour` | `sprh_colour` | `slot, ink` | masked ink |
| `spr_touch` | `sprh_touch` | `slot_a, slot_b` | 1 overlap, 0 no |
| `spr_glyph` | — | `code, const void *glyph` | — |

All are `SPR_FASTCALL`.  `spr_glyph` copies the eight glyph bytes into the
bridge buffer before uploading, so the source need not stay resident; the
sprite definitions and designer blocks passed to `spr_new`/`spr_load` are
still referenced and must stay resident.

`sprh_move_solid` is the HIRES-only alternative to the begin/move/end
cycle: it draws the new image over the old one and restores only the old
bytes the new image does not cover, so the sprite is never blank.  It
checks the destination like `sprh_move`, masking out the sprite's own old
image row by row so it does not block itself while other sprites drawn
over it still do.  A move that stays inside the bytes the sprite already
covers skips the destination check, since only another sprite already
overlapping it could be hit.  The HIRES demo and the crossing example
(`bin/sprcross.tap`) use it.

```c
#include "sprlib.h"

static const unsigned char ship[] = {
    10, 12, 2, 2, 3,             /* x, y, w, h, ink */
    0x60, 0x61, 0x62, 0x63       /* screen codes */
};

void main(void)
{
    unsigned char slot, hit;
    signed char dx = 1, dy = 1;

    spr_init();
    slot = spr_new(ship);
    for (;;) {
        spr_begin();
        hit = spr_move(slot, dx, dy);
        if (hit & SPR_BLOCKX) dx = -dx;
        if (hit & SPR_BLOCKY) dy = -dy;
        spr_end();
    }
}
```

HIRES uses the same pattern with `sprhires.h`:

```c
#include "sprhires.h"

static const unsigned char pixel[] = {
    40, 80, 6, 8, 2,             /* x, y, w (bytes), h, ink */
    0x00, 0x00, 0x0C, 0x0C, 0x00, 0x00,
    0x00, 0x00, 0x1E, 0x1E, 0x00, 0x00,
    0x00, 0x00, 0x3F, 0x3F, 0x00, 0x00,
    0x00, 0x0F, 0x3F, 0x3F, 0x0F, 0x00,
    0x00, 0x3F, 0x3F, 0x3F, 0x3F, 0x00,
    0x0F, 0x3F, 0x3F, 0x3F, 0x3F, 0x0F,
    0x3F, 0x3F, 0x00, 0x00, 0x3F, 0x3F,
    0x3F, 0x00, 0x00, 0x00, 0x00, 0x3F
};

void main(void)
{
    unsigned char slot;

    sprh_init();
    slot = sprh_new(pixel);
    for (;;) {
        sprh_begin();
        sprh_move(slot, 1, 0);
        sprh_end();
    }
}
```

`make` builds the text example as `bin/sprcdemo.bin` and the autorunning
tape `bin/sprcdemo.tap`, the HIRES example as `bin/sprcdemoh.bin` and
`bin/sprcdemoh.tap`, and the low-screen example as `bin/sprlow.bin` and
`bin/sprlow.tap`, all at `$0500`.  Compile the wrappers with cc65:

```sh
cl65 -t atmos -O -I src -c -o sprlib_c.o src/sprlib_c.c
cl65 -t atmos -O -I src -c -o sprhires_c.o src/sprhires_c.c
```

`src/oric_c.cfg` is a ready linker configuration for a raw program at
`$0500` with the page-aligned `SPRTAB` and `SPRHTAB` segments.  Use it
with `cl65 -t atmos -C src/oric_c.cfg` (or copy the two segment lines into
your own configuration).

One zero-page conflict needs care: the cc65 `atmos`/`telestrat` runtime
reserves `$E2`–`$FB`, which overlaps the library's `$F0`–`$F7` (text) and
`$E8`–`$EF` (HIRES).  `src/oric_c.cfg` moves the runtime to `$B6`–`$CF`,
leaving `$D0`–`$FF` to the library.  With another configuration, move one
of the two instead — either the runtime's `ZP` memory area or, by
assembling the library with a different `SPR_ZP`/`SPRH_ZP`, the library's.

The wrappers are written in C and use `SPR_FASTCALL` (`__fastcall__` on
cc65, `__fastcall` otherwise); they contain no C-stack arithmetic, so any
6502 C compiler that generates the `_`-prefixed names used by the bridge
and supplies a `SPR_FASTCALL` definition can link them.  Tested with cc65
2.18 and `-t atmos`.

The bindings are part of the default build: `make` produces
`bin/sprbasic.bin`/`bin/sprbasic.tap` (BASIC module),
`bin/sprcdemo.bin`/`bin/sprcdemo.tap` (text C example),
`bin/sprcdemoh.bin`/`bin/sprcdemoh.tap` (HIRES C example) and the HIRES
wrapper objects.  The BASIC demo tape `bin/sprbasic_demo.tap` additionally
needs `bas2tap`.

### OSDK C

OSDK's linker works on XA assembly source, not ca65 objects, so an OSDK
project cannot link `sprlib.o` and `sprbasic.o`.  `src/sprlib_osdk.c` is
the same C API implemented against the prebuilt module instead: it writes
the parameter block at `$9840` and calls the jump table at `$9800` by
address, so it is ordinary C with no assembly or linker segments.

1. Build the module; `make` produces `bin/sprbasic.bin` and
   `bin/sprbasic.tap`.
2. Load it at `$9800` before the C program: `CLOAD""` the module tape in
   BASIC, then load and run the C program.  The module has no autorun.
3. Add `src/sprlib_osdk.c` to the OSDK project and include
   `src/sprlib_osdk.h`.

```c
#include "sprlib_osdk.h"

static const unsigned char ship[] = { 10, 12, 2, 2, 3,
                                      0x60, 0x61, 0x62, 0x63 };

void main(void)
{
    unsigned char slot;

    spr_init();
    slot = spr_new(ship);
    for (;;) {
        spr_begin();
        spr_move(slot, 1, 0);
        spr_end();
    }
}
```

OSDK 2.0's `__fastcall` is used when available; define
`SPR_OSDK_NO_FASTCALL` for an older compiler.  The binding is text-mode
only, because the fixed module is the text library.  Text-mode free memory
ends at `$97FF`, so the module sits just above the program: keep the
program and its C stack below `$9800`.  OSDK's C runtime zero page
(`$50`–`$7F`) does not overlap the library's `$F0`–`$F7`.

The OSDK path is compile-checked with cc65 and exercised in py65 against
the module; it has not been built with RCC16 here because OSDK is not
installed.

## Loading the demo

`bin/sprdemo.tap` is a standard Oric machine-code tape:

- header: language `$80`, autorun `$C7`
- load address `$0500`
- end address `$0F00` (the last byte is a sacrificial byte for the ROM
  loader)
- name `SPRDEMO`
- data: the 2560-byte binary, ending at `$0EFF`

On Oric-1/Atmos, `CLOAD""` loads and autostarts it.  In Oricutron:

```sh
oricutron -m atmos -t bin/sprdemo.tap --turbotape on
oricutron -m oric1 -t bin/sprdemo.tap --turbotape on
```

`bin/sprdemo.bin` is the same 2560-byte image without the tape wrapper.
Load it at `$0500` and `JMP $0500`.  This is the route for Telestrat/
Stratos, which does not have the Oric-1/Atmos cassette BASIC.  In the
Oricutron Telestrat test the binary was loaded through Telemon and
started at `$0500`; the TAP cannot be CLOADed on that machine.

`bin/sprhires.tap` uses the same format and addresses, with the name
`SPRHIRES`; `bin/sprhires.bin` is its 2880-byte raw image.  Load the raw
HIRES binary at `$0500` on Telestrat/Stratos.

`bin/sprswitch.tap` is the same kind of tape, named `SPRSWITCH`.  It
links both backends and a demo that alternates text and HIRES every ~120
steps.  `bin/sprswitch.bin` is the 5440-byte raw image, for machines
without the cassette BASIC.

`bin/sprimport.tap` and `bin/sprimport_text.tap` hold two files each: a
sample designer collection at `$9C00` (no autorun), then the import demo at
`$0500` (autorun).  Type `CLOAD""` twice.  To display your own collection,
load its file first and then load the viewer from `bin/sprimport.tap`.
`bin/sprimport.bin` is the 6912-byte viewer without the sample, loaded at
`$0500`.

`bin/sprchain.tap` and `bin/sprchain_text.tap` put a BASIC loader before
the sample and the viewer.  The loader runs `CLOAD""` twice, so one
`CLOAD""` loads the collection at `$9C00`, then the viewer at `$0500` and
starts it.  The loader clears `$02AD`/`$02AE` before its `CLOAD""` calls;
the ROM's `CLOAD` prints `SYNTAX ERROR` if the loader's own header has
left those autorun/language flags set.  `bin/sprgame.tap` and
`bin/sprgame_text.tap` use the same loader for the example game;
`bin/sprgame.bin` is its 7936-byte code.
The game keeps the current score in the HIRES HUD columns 0–2 and the best
score in columns 4–6; collected items are moved with `spr_setpos` rather
than deleted, and a completed round is reset by repositioning sprites.

## Limitations

- The text backend is limited to 40x28 cells and 6x8 pixels per cell;
  text positions are whole cells.
- The HIRES backend positions sprites to the pixel horizontally and
  vertically, but its attribute cells at `x-1` and `x+w` occupy visible
  6-pixel cells, so both margins must be clear and a sprite beside a wall
  blanks that wall cell.  Background collision tests those margins too.
- Maximum eight sprites; maximum 4x4 cells in text mode or 6x8 bytes in
  HIRES mode.
- One ink per sprite per frame.  Paper cannot be changed per sprite.
- The two attribute cells at `x-1` and `x+w` are overwritten every row.
  They must be clear, and a sprite at a screen edge blanks the edge cell.
- The trailing attribute restores `spr_bgink` for the rest of the row,
  not the colour that was there before the sprite.
- Movement tests only the destination and uses a delta of -1/0/+1.
  There is no swept collision and sprites do not block each other.
- Collision is rectangle-based, not pixel-mask-based.
- The shape data is referenced, not copied.  Keep it resident.
- `spr_init` clears the screen and all slots; there is no save/restore of
  a previous screen.
- The library is not re-entrant and not interrupt-safe while in use.
- `spr_glyph` permanently replaces the selected character glyphs until
  you restore them.
- A designer collection holds at most six records.  Text records share the
  character set, so one collection can define at most 32 custom cells
  (`$60`–`$7F`).

## Verification

The demos were run in Oricutron 1.2 WIP (rev `002279f`) with the real
ROMs:

- **Text on Atmos** (`basic11b.rom`): tape autostart, screen/colour
  rendering, arrow-key movement in all four directions and diagonals,
  background blocking at the border, and collision counter increments.
- **Text on Oric-1** (`basic10.rom`): tape autostart, same display and
  collision behaviour, right-arrow movement.
- **Text on Telestrat** (`telmon24.rom`): raw binary at `$0500` (the TAP
  format is not loadable there), same display, colour, collision and
  right-arrow movement.
- **HIRES on Atmos**: tape autostart and raw binary, bitmap display,
  colours, right/left/up/down and diagonal movement, one-pixel horizontal
  positions, border blocking at pixel `x=18/204` and `y=8/187`, collision
  recolouring, and clean save/restore.
- **Mode switch on Atmos**: the tape alternates text and HIRES repeatedly,
  re-uploads the text glyphs and restores the saved charset, and keeps
  both scenes animating.
- **HIRES and mode switch on Oric-1 and Telestrat**: raw binaries at
  `$0500`, bitmap display, colours, movement to the borders, collisions
  and mode switching.  The switch demo's TAP was also used on Oric-1.
- **py65 checks**: invalid text and HIRES definitions, ink masking, both
  `move_dir` routines in all eight directions, wall blocking and sliding,
  shifted drawing/erase at every `x MOD 6` phase, margin collision, and
  `spr_touch`/`sprh_touch` overlap and edge cases.
- **py65 import and demo checks**: `spr_load` uploaded a two-record text
  collection under separate code runs and rejected a run past `$7F`;
  `sprh_load` accepted a HIRES record and rejected an oversized one.  The
  import demo ran against both sample collections and drew every record.
- **Binding checks in py65**: every entry in the `SPRCODE` jump table
  (including `sprb_newat`), the parameter block, the tape header, and the
  text and HIRES C wrappers were exercised from the linked binaries, with
  the sprites they drew read back from screen memory.
- **C bindings in Oricutron**: a static C test linked with `sprlib.o`,
  `sprbasic.o` and `sprlib_c.o` loaded from tape on an Atmos with
  `CLOAD""` and drew both sprites with the expected inks.
- **Chain and game tapes in Oricutron**: `CLOAD""` pasted at the prompt
  loaded the BASIC loader, then the collection and the autorun viewer or
  game.  The loader zeros `$02AD`/`$02AE` first, because the ROM's
  `CLOAD` prints `SYNTAX ERROR` while the loader's own header has left
  those autorun/language flags set; Oricutron's `-t` autoload did not
  reliably type the quotes on this build.  The run exposed a `y=0`
  upward-move wrap in both backends (`255 + h` passed the old bounds test);
  `spr_check`,
  `sprh_check`, `spr_setpos` and `sprh_setpos` now reject it, with py65
  regression checks for the top edge.

Oricutron was instrumented locally with a screen-memory dump and a key
injection hook for automated verification.  Those hooks are not part of
this repository and the library does not depend on them.  Stratos uses
the same ULA/PSG/VIA architecture as the Telestrat; it was not separately
emulated.
