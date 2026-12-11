# Sprite collection format

A designer save is a fixed **904-byte block at `$9C00`** (39936).  It starts
with a five-byte collection header, followed by six 149-byte record slots.
The tape/DOS file contains the whole block; unused records are zero.

All multi-byte values are single bytes.  Addresses in this document are
hexadecimal.

## Collection header

```text
+0  $53 'S'
+1  $50 'P'
+2  1          format version
+3  mode       1 = low-res text, 2 = HIRES
+4  count      1..6 sprites
+5  ...        record 0, then record 1, ...
```

Record `i` starts at `$9C00 + 5 + i*149`.  A record is exactly the
definition block used by the library:

```text
+0  x
+1  y
+2  w      width  (text: cells, 1..4; HIRES: byte columns, 1..6)
+3  h      height (text: cells, 1..4; HIRES: pixel rows, 1..8)
+4  ink    0..7
+5  ...    shape data (see below)
```

The editor validates positions before saving:

| Mode | x | y |
| --- | --- | --- |
| text | `1 .. 39-w` | `0 .. 27-h` |
| HIRES | `6 .. 234-6*w` | `0 .. 200-h` |

## HIRES shape

```text
+5 .. +5+w*h-1     bitmap, rows top to bottom, w bytes per row
```

Each byte contains six pixels:

```text
bit   5 4 3 2 1 0
      * * * * * *
      ^           ^
   rightmost   leftmost
```

A set bit is drawn in the sprite ink; clear bits show the paper.  The
library adds bit 6 when drawing and shifts the byte by `x MOD 6`.  The
margin attributes are written at `x-1` and `x+w` pixel columns and must
be clear.

Example: a 1x1 HIRES sprite at (108,100), ink 3, with pixels 2–4 set:

```text
6C 64 01 01 03 0E 00 00 ... (pad to 149 bytes)
x  y  w  h  ink bitmap
```

`$0E` = `00001110`, so bits 1, 2 and 3 are set.

## Text shape

```text
+5          .. +5+w*h-1          screen codes, one per cell
+5+w*h      .. +5+w*h+w*h*8-1    glyphs, 8 bytes per cell
```

The first record starts at code `$60`.  Codes continue across records, so
the second text sprite does not overwrite the first sprite's glyphs:

```text
record 0 cells -> $60, $61, ...
record 1 cells -> next codes after record 0
```

One collection can define at most **32 cells**, because the printable
custom-code range is `$60..$7F`.  The editor refuses a sprite that would
exceed it.

Cells within a record are ordered row by row; each glyph is eight bytes,
top row first:

```text
bit   5 4 3 2 1 0
      * * * * * *
      ^           ^
   leftmost    rightmost
```

Example: a 1x1 text sprite at (10,10), ink 2, with a vertical line down
the leftmost pixel column:

```text
0A 0A 01 01 02 60 20 20 20 20 20 20 20 20 00 ... (pad to 149 bytes)
x  y  w  h  ink code glyph (eight $20 bytes)
```

`$20` = `00100000`, the leftmost pixel of a 6-pixel row.

## Library entry points

Given a collection at `$9C00`, record `i` is at `$9C05 + i*149`.

- **HIRES:** pass the record address to `sprh_load` (an alias of
  `sprh_new`).  It returns the slot in `A`, or `$FF` on failure.
- **Text:** pass the record address to `spr_load`.  It reads the starting
  code from `+5`, uploads the trailing glyphs with `spr_glyph`, then calls
  `spr_new`.  It returns the slot in `A`, or `$FF`.

The record must stay resident because the library stores a pointer to its
shape bytes.  A standalone 149-byte block from an older single-sprite save
has no collection header, but its record layout is identical; pass its
address directly to the same routines.

```asm
; HIRES record 0
        ldx #$05
        ldy #$9C
        jsr sprh_load

; text record 1 ($9C05 + 149 = $9C9A)
        ldx #$9A
        ldy #$9C
        jsr spr_load
```
