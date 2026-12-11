; ---------------------------------------------------------------------------
; Oric Sprite Library - HIRES bridge for the C wrappers
;
; The text bridge in sprbasic.s is BASIC-facing and pinned to fixed
; addresses.  The HIRES module has no BASIC face, so this bridge only
; provides no-argument entry points and a parameter block for sprhires_c.c.
; ---------------------------------------------------------------------------

.include "sprhires.inc"

.import sprh_init, sprh_new, sprh_load, sprh_delete, sprh_begin, sprh_end
.import sprh_move, sprh_move_solid, sprh_move_dir, sprh_setpos, sprh_colour, sprh_touch
.import sprh_dx, sprh_dy

.export _sprhb_init, _sprhb_new, _sprhb_load, _sprhb_delete
.export _sprhb_begin, _sprhb_end, _sprhb_move, _sprhb_move_solid, _sprhb_move_dir
.export _sprhb_setpos, _sprhb_colour, _sprhb_touch
.export _sprhb_slot, _sprhb_slot2, _sprhb_x, _sprhb_y, _sprhb_ink
.export _sprhb_dir, _sprhb_dx, _sprhb_dy, _sprhb_status, _sprhb_ptr

.segment "SPRBVAR"
_sprhb_slot:    .byte 0
_sprhb_slot2:   .byte 0
_sprhb_x:       .byte 0
_sprhb_y:       .byte 0
_sprhb_ink:     .byte 0
_sprhb_dir:     .byte 0
_sprhb_dx:      .byte 0
_sprhb_dy:      .byte 0
_sprhb_status:  .byte 0
_sprhb_ptr:     .word 0

.segment "SPRBCODE"

_sprhb_init:
        jsr     sprh_init
        rts

_sprhb_new:
        ldx     _sprhb_ptr
        ldy     _sprhb_ptr+1
        jsr     sprh_new
        sta     _sprhb_status
        rts

_sprhb_load:
        ldx     _sprhb_ptr
        ldy     _sprhb_ptr+1
        jsr     sprh_load
        sta     _sprhb_status
        rts

_sprhb_delete:
        ldx     _sprhb_slot
        jsr     sprh_delete
        rts

_sprhb_begin:
        jmp     sprh_begin

_sprhb_end:
        jmp     sprh_end

_sprhb_move:
        ldx     _sprhb_slot
        lda     _sprhb_dx
        sta     sprh_dx
        lda     _sprhb_dy
        sta     sprh_dy
        jsr     sprh_move
        sta     _sprhb_status
        rts

_sprhb_move_solid:
        ldx     _sprhb_slot
        lda     _sprhb_dx
        sta     sprh_dx
        lda     _sprhb_dy
        sta     sprh_dy
        jsr     sprh_move_solid
        sta     _sprhb_status
        rts

_sprhb_move_dir:
        ldx     _sprhb_slot
        lda     _sprhb_dir
        jsr     sprh_move_dir
        sta     _sprhb_status
        rts

_sprhb_setpos:
        ldx     _sprhb_slot
        lda     _sprhb_x
        ldy     _sprhb_y
        jsr     sprh_setpos
        sta     _sprhb_status
        rts

_sprhb_colour:
        ldx     _sprhb_slot
        lda     _sprhb_ink
        jsr     sprh_colour
        sta     _sprhb_status
        rts

_sprhb_touch:
        ldx     _sprhb_slot
        ldy     _sprhb_slot2
        jsr     sprh_touch
        sta     _sprhb_status
        rts
