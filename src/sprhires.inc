; ---------------------------------------------------------------------------
; Oric Sprite Library - HIRES interface
;
; Pixel sprites for the Oric-1, Atmos and Telestrat/Stratos.  This is an
; optional module: link it only if you need HIRES graphics.  The text-mode
; library (sprlib.s) is independent and unchanged.
;
; Assemble with ca65.  See docs/API.md for the register contracts.
; ---------------------------------------------------------------------------

; Oric HIRES hardware
SPRH_SCREEN     = $A000         ; 200 rows of 40 bytes, 6 pixels per byte
SPRH_MODE       = $BFDF         ; ULA control (write only)
SPRH_COLS       = 40
SPRH_ROWS       = 200
SPRH_TEXTMODE   = $1A           ; write to SPRH_MODE for 50Hz text
SPRH_HIRESMODE  = $1E           ; write to SPRH_MODE for 50Hz HIRES

; HIRES limits
SPRH_MAX        = 8             ; sprite slots
SPRH_WMAX       = 6             ; maximum width in bytes (36 pixels)
SPRH_HMAX       = 8             ; maximum height in pixel rows
SPRH_UNDOSIZE   = 72            ; saved bytes per slot
SPRH_XMIN       = 6             ; x = 6 leaves one 6-pixel ink cell at left
SPRH_XRIGHT     = 234           ; right edge for x + 6*w

; Slot flag bits
SPRH_LIVE       = $01
SPRH_VIS        = $02

; Reserved zero page (8 bytes), separate from the text library.
SPRH_ZP         = $E8
sprh_dst        = SPRH_ZP       ; screen data pointer
sprh_src        = SPRH_ZP + 2   ; bitmap source pointer
sprh_undo       = SPRH_ZP + 4   ; saved-byte cursor
sprh_p          = SPRH_ZP + 6   ; row / save pointer

; Directions accepted by sprh_move_dir (same order as the text library)
SPRH_UP         = 0
SPRH_UPRIGHT    = 1
SPRH_RIGHT      = 2
SPRH_DOWNRIGHT  = 3
SPRH_DOWN       = 4
SPRH_DOWNLEFT   = 5
SPRH_LEFT       = 6
SPRH_UPLEFT     = 7

; Collision flags returned by sprh_move
SPRH_BLOCKX     = $01           ; horizontal move was blocked
SPRH_BLOCKY     = $02           ; vertical move was blocked

; Sprite definition block (pointed to by sprh_new):
;   .byte x, y, w, h, ink
;   .byte w*h bitmap bytes, row by row
; x = pixel column 6..234-6*w   y = pixel row 0..200-h
; w = 1..6 bytes (6..36 pixels)   h = 1..8 rows   ink = 0..7
;
; Each bitmap byte holds six pixels in bits 0..5; bit 0 is leftmost.
; The library adds bit 6 when drawing, writes an ink attribute at the
; byte column before the sprite and sprh_bgink after it.  x may be any
; pixel position, so sprites move in one-pixel steps; the drawing routine
; shifts the bitmap bytes by x % 6.

; Default ink restored after each sprite row (white).  May be changed:
;   lda #ink : sta sprh_bgink
