; ---------------------------------------------------------------------------
; Oric Sprite Library - public interface
;
; Text-mode character sprites for the Oric-1, Atmos and Telestrat/Stratos.
; Assemble with ca65.  See docs/API.md for the register contracts.
; ---------------------------------------------------------------------------

; Oric hardware
SPR_SCREEN      = $BB80         ; 40 x 28 text screen
SPR_CHARSET     = $B400         ; glyph table base (char $20 -> $B500, etc.)
SPR_COLS        = 40
SPR_ROWS        = 28

; Library limits
SPR_MAX         = 8             ; sprite slots
SPR_WMAX        = 4             ; maximum width  in character cells
SPR_HMAX        = 4             ; maximum height in character cells
SPR_UNDOSIZE    = 32            ; saved-cell space per slot

; Slot flag bits
SPR_LIVE        = $01
SPR_VIS         = $02

; Reserved zero page (8 bytes).
SPR_ZP          = $F0
spr_dst         = SPR_ZP        ; screen destination
spr_src         = SPR_ZP + 2    ; shape / glyph source
spr_undo        = SPR_ZP + 4    ; saved-cell cursor
spr_p           = SPR_ZP + 6    ; scan / definition pointer

; Directions accepted by spr_move_dir
SPR_UP          = 0
SPR_UPRIGHT     = 1
SPR_RIGHT       = 2
SPR_DOWNRIGHT   = 3
SPR_DOWN        = 4
SPR_DOWNLEFT    = 5
SPR_LEFT        = 6
SPR_UPLEFT      = 7

; Collision flags returned by spr_move
SPR_BLOCKX      = $01           ; horizontal move was blocked
SPR_BLOCKY      = $02           ; vertical move was blocked

; Sprite definition block (pointed to by spr_new):
;   .byte x, y, w, h, ink
;   .byte w*h screen codes, row by row
; x = 1..39-w   y = 0..27-h   w = 1..4   h = 1..4   ink = 0..7

; Default ink restored after each sprite row (white).  May be changed:
;   lda #ink : sta spr_bgink
