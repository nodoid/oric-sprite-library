# Oric Sprite Designer

A BASIC sprite **designer** for the 48K Oric-1 and Atmos.  It draws both
low-resolution (text-mode) sprites and high-resolution pixel sprites on a
pixel canvas, then saves a collection of up to six sprites that the
[Oric Sprite Library](../README.md) loads directly with `spr_load` or
`sprh_load`.

This is a separate project from the assembly library.  It needs only the
Oric ROM BASIC; no machine-code loader or extra RAM is required.

## What it makes

| Mode | Sprite size | Output per record |
| --- | --- | --- |
| Low-res / text | 1–4 by 1–4 character cells (up to 24 x 32 pixels) | header, screen codes, and 8-byte glyphs |
| High-res | 1–6 by 1–8 bytes (up to 36 x 8 pixels) | header and bitmap bytes |

One save file holds 1–6 sprites.  All sprites in a file use the same mode,
and each keeps its own size, ink and position.  Text sprites share the
character set, so the collection may define at most 32 cells in total.

The designer uses a 36-column canvas.  Tall text sprites scroll vertically,
so all 32 rows are reachable.  The current pixel, cursor cell and
low-res character cell are shown on the status line.

## Running it

The release tape is `bin/spredit.tap`.  It autostarts on an Oric-1 or
Atmos:

```sh
oricutron -m atmos -t bin/spredit.tap --turbotape on
```

On a real machine:

```text
CLOAD""
```

The program asks for:

- mode: `1` = low-res text, `2` = high-res
- how many sprites: 1–6
- then, for each sprite: width and height (see the table above), ink
  colour 0–7, and the sprite's `x`/`y` position, validated against the
  library limits (`x=1..39-w`, `y=0..27-h` for text;
  `x=6..234-6*w`, `y=0..200-h` for HIRES)
- a filename, up to 16 characters, after the last sprite is packed

### Designer keys

| Key | Action |
| --- | --- |
| `W` / `A` / `S` / `D` | move the cursor up / left / down / right |
| `SPACE` | draw or erase the pixel under the cursor |
| `G` | turn the cell grid on or off |
| `RETURN` | pack this sprite and continue to the next one |
| `Q` | quit without saving |

The cursor is shown by `>` at the left of its row and `^` below its column.
A frame marks the sprite edge.  Inside it, the grid marks each 6-pixel
byte column (both modes) and each 8-pixel character-cell row (low-res
mode).  Grid characters are drawn only through empty pixels, so a drawn
pixel always stays visible; `G` removes the grid if you prefer a clean
canvas.  In low-res mode the status line also shows the 6x8 character cell
that contains the cursor.

After `RETURN` the sprite is packed into the collection and the setup
prompts appear for the next sprite.  After the last sprite the program
asks for a filename and saves the whole collection once.

## Output

The designer saves a **904-byte memory block** at `$9C00` (39936):

```text
+0      1     'S'
+1      1     'P'
+2      1     format version (1)
+3      1     mode (1 = text, 2 = HIRES)
+4      1     sprite count (1..6)
+5      149   record 0
+154    149   record 1
...           up to record 5
```

Each record is the definition block expected by the library:

```text
+0      1     x
+1      1     y
+2      1     w
+3      1     h
+4      1     ink
+5      ...   shape data
```

Only the first `5 + count*149` bytes are meaningful; the rest of the block
is zero padding.  The fixed size lets the editor use one `CSAVE` command
for every collection (`A39936,E40839`).  See
[docs/FORMAT.md](docs/FORMAT.md) for the complete layout and examples.

### High-res

```text
record offset 5 .. 5+w*h-1    bitmap bytes, row by row
```

Each byte holds six pixels in bits 0–5, leftmost pixel in bit 0.  This is
exactly the definition block expected by `sprh_new`, so a loaded record can
be passed straight to the library.

### Low-res / text

```text
record offset 5          .. 5+w*h-1          screen codes
record offset 5+w*h      .. 5+w*h+w*h*8-1    glyphs, one 8-byte glyph per cell
```

The first record uses codes `$60`, `$61`, …; later records continue from
the next code so their glyphs do not overwrite the earlier sprite.  Each
glyph is eight rows of six pixels; bit 5 is the leftmost pixel, bit 0 the
rightmost.  The glyphs are **not** in the text charset yet: `spr_load`
uploads them for you.

## Using a saved collection

Load the file at `$9C00` (the tape header carries the address).  Record `i`
starts at `$9C00 + 5 + i*149`.

**HIRES — one call**

```asm
.include "sprhires.inc"
.import sprh_init, sprh_load, sprh_begin, sprh_end

        jsr sprh_init
        ldx #<($9C00+5)        ; record 0
        ldy #>($9C00+5)
        jsr sprh_load          ; A = slot, or $FF
        jsr sprh_begin
        jsr sprh_end
```

**Text — one call**

```asm
.include "sprlib.inc"
.import spr_init, spr_load, spr_begin, spr_end

        jsr spr_init
        ldx #<($9C00+5)        ; record 0
        ldy #>($9C00+5)
        jsr spr_load           ; uploads glyphs, then spr_new
        jsr spr_begin
        jsr spr_end
```

`spr_load` reads the starting screen code from the record, uploads the
glyphs, and registers the sprite.  A standalone 149-byte block from an
older single-sprite save can still be passed directly to `spr_load` or
`sprh_load`.

`$9C00` is above BASIC and below the HIRES screen, but it is also in the
alternate-character-set area.  If your program redefines alternate
characters, copy the collection to your own buffer and point the library
there.  The block is referenced, not copied, so it must stay resident
while the sprites exist.

## Import demo

`bin/sprimport.tap` and `bin/sprimport_text.tap` each contain a sample
collection followed by a viewer.  Load the collection, then the viewer:

```text
CLOAD""
CLOAD""
```

The viewer reads the collection header, uses `spr_load` or `sprh_load` for
every record and animates the sprites.  To see your own work, load your
saved file first and then load the viewer from `bin/sprimport.tap`.

The one-tape versions `bin/sprchain.tap` and `bin/sprchain_text.tap` put a
BASIC loader before the collection and viewer, so a single `CLOAD""` loads
both files and starts the viewer.  `bin/sprgame.tap` uses the same loader
for the example game in the main project.

## Build

The release tape in `bin/` was built with the OSDK `bas2tap`:

```sh
make
```

`make` needs `bas2tap` on `PATH` (or `BAS2TAP=/path/to/bas2tap`).  The
source is plain ASCII BASIC and can also be typed in or loaded as text.

## Verification

The library import calls were exercised with py65 against the linked
import demo: a two-record text collection uploaded both code runs, and a
HIRES record loaded and validated.  The designer tape builds with
`bas2tap`; the collection header and record offsets are checked by the
demo and sample generator.
