; ---------------------------------------------------------------------------
; Oric Sprite Library - BASIC and C bridge
;
; The library interface is register based, which BASIC cannot use: CALL
; only transfers control to an address.  This module adds a parameter
; block and a jump table, so a BASIC program can POKE the inputs, CALL an
; entry and PEEK the result.  The same block is the substrate for the C
; wrappers in sprlib_c.c.
;
; Link with src/sprbasic.cfg to get the documented fixed addresses:
;
;   $9800  jump table, 13 entries of JMP, three bytes each
;   $9840  parameter block (64 bytes)
;   $9880  wrapper code, followed by the library
;   $9F00  SPRTAB undo buffer, page aligned
;
; In a C build the segments are placed by the C linker configuration
; instead; only the symbols matter there.
; ---------------------------------------------------------------------------

.include "sprlib.inc"

.import spr_init, spr_new, spr_load, spr_delete, spr_begin, spr_end
.import spr_move, spr_move_dir, spr_setpos, spr_colour, spr_touch, spr_glyph
.import spr_dx, spr_dy

.export _sprb_jumps
.export _sprb_init, _sprb_new, _sprb_newbuf, _sprb_load, _sprb_delete
.export _sprb_begin, _sprb_end, _sprb_move, _sprb_move_dir
.export _sprb_setpos, _sprb_colour, _sprb_touch, _sprb_glyph
.export _sprb_slot, _sprb_slot2, _sprb_x, _sprb_y, _sprb_w, _sprb_h
.export _sprb_ink, _sprb_def, _sprb_shape, _sprb_dir, _sprb_dx, _sprb_dy
.export _sprb_code, _sprb_status, _sprb_ptr, _sprb_glyphbuf

; ---------------------------------------------------------------------------
; BASIC jump table.  Every entry is CALL-able; addresses are $9800+offset.
;   0 init   3 new   6 load   9 delete  12 begin  15 end
;  18 move  21 move_dir  24 setpos  27 colour  30 touch  33 glyph
;  36 newat  (definition address taken from ptr)
; ---------------------------------------------------------------------------
.segment "SPRBTAB"
_sprb_jumps:
        jmp     _sprb_init      ; 0  $9800
        jmp     _sprb_newbuf    ; 3  $9803
        jmp     _sprb_load      ; 6  $9806
        jmp     _sprb_delete    ; 9  $9809
        jmp     _sprb_begin     ; 12 $980C
        jmp     _sprb_end       ; 15 $980F
        jmp     _sprb_move      ; 18 $9812
        jmp     _sprb_move_dir  ; 21 $9815
        jmp     _sprb_setpos    ; 24 $9818
        jmp     _sprb_colour    ; 27 $981B
        jmp     _sprb_touch     ; 30 $981E
        jmp     _sprb_glyph     ; 33 $9821
        jmp     _sprb_new       ; 36 $9824

; ---------------------------------------------------------------------------
; Parameter block.  BASIC uses POKE/PEEK on these addresses; C uses the
; same block through the symbol names.
;
;   $9840  slot        slot for single-slot calls
;   $9841  slot2       second slot for touch
;   $9842  def         sprite definition: x, y, w, h, ink, then w*h codes
;   $9857  dir         direction for move_dir
;   $9858  dx          X delta for move (255 means -1)
;   $9859  dy          Y delta for move (255 means -1)
;   $985A  code        screen code for glyph
;   $985B  status      last result: slot, 1/0, or collision flags
;   $985C  ptr         16-bit address for load, and for C's new
;   $985E  glyphbuf    eight glyph bytes for glyph
; ---------------------------------------------------------------------------
.segment "SPRBVAR"
_sprb_slot:     .byte 0         ; $9840
_sprb_slot2:    .byte 0         ; $9841
_sprb_def:                      ; $9842: spr_new definition block
_sprb_x:        .byte 0         ; $9842
_sprb_y:        .byte 0         ; $9843
_sprb_w:        .byte 0         ; $9844
_sprb_h:        .byte 0         ; $9845
_sprb_ink:      .byte 0         ; $9846
_sprb_shape:    .res 16         ; $9847: codes for the BASIC definition
_sprb_dir:      .byte 0         ; $9857
_sprb_dx:       .byte 0         ; $9858
_sprb_dy:       .byte 0         ; $9859
_sprb_code:     .byte 0         ; $985A
_sprb_status:   .byte 0         ; $985B
_sprb_ptr:      .word 0         ; $985C: definition or editor block
_sprb_glyphbuf: .res 8          ; $985E
                .res 26         ; pad to $9880

; ---------------------------------------------------------------------------
; Wrapper code.  Each routine reads the parameter block, calls the
; library and stores the byte result in sprb_status.
; ---------------------------------------------------------------------------
.segment "SPRBCODE"

_sprb_init:
        jsr     spr_init
        rts

; C entry: definitions come from the address in ptr.
_sprb_new:
        ldx     _sprb_ptr
        ldy     _sprb_ptr+1
        jsr     spr_new
        sta     _sprb_status
        rts

; BASIC entry: the definition is the fixed block at sprb_def.
_sprb_newbuf:
        lda     #<_sprb_def
        sta     _sprb_ptr
        lda     #>_sprb_def
        sta     _sprb_ptr+1
        jmp     _sprb_new

_sprb_load:
        ldx     _sprb_ptr
        ldy     _sprb_ptr+1
        jsr     spr_load
        sta     _sprb_status
        rts

_sprb_delete:
        ldx     _sprb_slot
        jsr     spr_delete
        rts

_sprb_begin:
        jmp     spr_begin

_sprb_end:
        jmp     spr_end

_sprb_move:
        ldx     _sprb_slot
        lda     _sprb_dx
        sta     spr_dx
        lda     _sprb_dy
        sta     spr_dy
        jsr     spr_move
        sta     _sprb_status
        rts

_sprb_move_dir:
        ldx     _sprb_slot
        lda     _sprb_dir
        jsr     spr_move_dir
        sta     _sprb_status
        rts

_sprb_setpos:
        ldx     _sprb_slot
        lda     _sprb_x
        ldy     _sprb_y
        jsr     spr_setpos
        sta     _sprb_status
        rts

_sprb_colour:
        ldx     _sprb_slot
        lda     _sprb_ink
        jsr     spr_colour
        sta     _sprb_status
        rts

_sprb_touch:
        ldx     _sprb_slot
        ldy     _sprb_slot2
        jsr     spr_touch
        sta     _sprb_status
        rts

_sprb_glyph:
        lda     _sprb_code
        ldx     #<_sprb_glyphbuf
        ldy     #>_sprb_glyphbuf
        jsr     spr_glyph
        rts
