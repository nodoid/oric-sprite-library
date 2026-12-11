; ---------------------------------------------------------------------------
; Oric Sprite Library - HIRES module
;
; Pixel sprites in the Oric HIRES screen: $A000-$BF3F, 200 rows of 40
; bytes, six pixels per byte.  A sprite is a rectangle of 1..6 byte
; columns and 1..8 pixel rows.  Horizontal position is byte aligned;
; vertical position is pixel accurate.
;
; Frame model (identical to the text library):
;     jsr sprh_begin     ; erase all sprites, screen shows the background
;     ... move sprites, read keys, resolve collisions ...
;     jsr sprh_end       ; draw all sprites in slot order
;
; See docs/API.md for the full interface.
; ---------------------------------------------------------------------------

.include "sprhires.inc"

.export sprh_init, sprh_new, sprh_delete, sprh_begin, sprh_end
.export sprh_move, sprh_move_dir, sprh_colour, sprh_touch
.export sprh_jumps, sprh_bgink, sprh_dx, sprh_dy

.segment "CODE"

; ---------------------------------------------------------------------------
; Jump table.  Offsets: init 0, new 3, delete 6, begin 9, end 12,
; move 15, move_dir 18, colour 21, touch 24.
; ---------------------------------------------------------------------------
sprh_jumps:
        jmp     sprh_init       ; 0
        jmp     sprh_new        ; 3
        jmp     sprh_delete     ; 6
        jmp     sprh_begin      ; 9
        jmp     sprh_end        ; 12
        jmp     sprh_move       ; 15
        jmp     sprh_move_dir   ; 18
        jmp     sprh_colour     ; 21
        jmp     sprh_touch      ; 24

; ---------------------------------------------------------------------------
; sprh_init
;   in:  -
;   out: -
; Switches the ULA to 50Hz HIRES, clears the 8000-byte bitmap screen and
; the sprite list, and sets the restore ink.
; ---------------------------------------------------------------------------
.proc sprh_init
        lda     #SPRH_HIRESMODE
        sta     SPRH_MODE

        lda     #7
        sta     sprh_bgink
        lda     #0
        sta     sprh_dx
        sta     sprh_dy

        ; Clear $A000..$BF3F (200 rows of 40 bytes) to blank pixel
        ; bytes ($40: bit 6 set, no pixels).  Zero would be an ink-0
        ; serial attribute and would black out the rest of each row.
        lda     #<SPRH_SCREEN
        sta     sprh_p
        lda     #>SPRH_SCREEN
        sta     sprh_p+1
        ldx     #SPRH_ROWS
@row:
        ldy     #0
        lda     #$40
@clear:
        sta     (sprh_p),y
        iny
        cpy     #SPRH_COLS
        bne     @clear
        lda     sprh_p
        clc
        adc     #SPRH_COLS
        sta     sprh_p
        lda     sprh_p+1
        adc     #0
        sta     sprh_p+1
        dex
        bne     @row

        ldx     #SPRH_MAX-1
        lda     #0
@flags:
        sta     sprh_flags,x
        dex
        bpl     @flags
        rts
.endproc

; ---------------------------------------------------------------------------
; sprh_new
;   in:  X/Y = pointer to a sprite definition
;   out: A = slot 0..7, or $FF if the table is full/invalid
; Allocates a slot and copies the definition.  The sprite is not drawn
; until the next sprh_end.
; ---------------------------------------------------------------------------
.proc sprh_new
        stx     sprh_p
        sty     sprh_p+1

        ldx     #0
@find:
        lda     sprh_flags,x
        and     #SPRH_LIVE
        beq     @found
        inx
        cpx     #SPRH_MAX
        bne     @find
        lda     #$FF
        rts

@found:
        ldy     #0
        lda     (sprh_p),y
        sta     sprh_x,x
        iny
        lda     (sprh_p),y
        sta     sprh_y,x
        iny
        lda     (sprh_p),y
        sta     sprh_w,x
        iny
        lda     (sprh_p),y
        sta     sprh_h,x
        iny
        lda     (sprh_p),y
        and     #7
        sta     sprh_ink,x

        lda     sprh_w,x
        beq     @bad
        cmp     #SPRH_WMAX+1
        bcs     @bad
        lda     sprh_h,x
        beq     @bad
        cmp     #SPRH_HMAX+1
        bcs     @bad

        lda     sprh_x,x
        cmp     #1
        bcc     @bad
        clc
        adc     sprh_w,x
        cmp     #SPRH_COLS
        bcs     @bad

        lda     sprh_y,x
        clc
        adc     sprh_h,x
        cmp     #SPRH_ROWS+1
        bcs     @bad

        lda     sprh_p
        clc
        adc     #5
        sta     sprh_shape_lo,x
        lda     sprh_p+1
        adc     #0
        sta     sprh_shape_hi,x
        lda     #SPRH_LIVE
        sta     sprh_flags,x
        txa
        rts
@bad:
        lda     #$FF
        rts
.endproc

; ---------------------------------------------------------------------------
; sprh_delete
;   in:  X = slot
;   out: -
; Removes the sprite from the list.  Call between sprh_begin and sprh_end,
; or call sprh_begin afterwards, so its old image is erased.
; ---------------------------------------------------------------------------
.proc sprh_delete
        lda     #0
        sta     sprh_flags,x
        rts
.endproc

; ---------------------------------------------------------------------------
; sprh_begin
;   in:  -
;   out: -
; Erases every currently drawn sprite in reverse order, unwinding overlaps.
; Afterwards the screen contains only the background.
; ---------------------------------------------------------------------------
.proc sprh_begin
        ldx     #SPRH_MAX-1
@loop:
        lda     sprh_flags,x
        and     #SPRH_VIS
        beq     @next
        jsr     sprh_erase_one
@next:
        dex
        bpl     @loop
        rts
.endproc

; ---------------------------------------------------------------------------
; sprh_end
;   in:  -
;   out: -
; Draws every live sprite in slot order.
; ---------------------------------------------------------------------------
.proc sprh_end
        ldx     #0
@loop:
        lda     sprh_flags,x
        and     #SPRH_LIVE
        beq     @next
        lda     sprh_flags,x
        and     #SPRH_VIS
        bne     @next
        jsr     sprh_draw_one
@next:
        inx
        cpx     #SPRH_MAX
        bne     @loop
        rts
.endproc

; ---------------------------------------------------------------------------
; sprh_move
;   in:  X = slot, sprh_dx/sprh_dy = signed byte/row deltas
;   out: A = collision flags (bit 0 = X blocked, bit 1 = Y blocked)
; Applies the signed deltas one axis at a time, allowing sliding along
; obstacles.  Only the destination is tested, not the path, so use a
; delta of -1, 0 or +1 per step.  Background pixels block movement;
; other sprites do not.  Call after sprh_begin.
; ---------------------------------------------------------------------------
.proc sprh_move
        lda     #0
        sta     sprh_flags_tmp

        lda     sprh_dx
        beq     @tryy
        lda     sprh_x,x
        clc
        adc     sprh_dx
        sta     sprh_nx
        lda     sprh_y,x
        sta     sprh_ny
        jsr     sprh_check
        bcc     @blockx
        lda     sprh_nx
        sta     sprh_x,x
        jmp     @tryy
@blockx:
        lda     sprh_flags_tmp
        ora     #SPRH_BLOCKX
        sta     sprh_flags_tmp

@tryy:
        lda     sprh_dy
        beq     @done
        lda     sprh_y,x
        clc
        adc     sprh_dy
        sta     sprh_ny
        lda     sprh_x,x
        sta     sprh_nx
        jsr     sprh_check
        bcc     @blocky
        lda     sprh_ny
        sta     sprh_y,x
        jmp     @done
@blocky:
        lda     sprh_flags_tmp
        ora     #SPRH_BLOCKY
        sta     sprh_flags_tmp
@done:
        lda     sprh_flags_tmp
        rts
.endproc

; ---------------------------------------------------------------------------
; sprh_move_dir
;   in:  X = slot, A = direction 0..7 (0 = up, clockwise)
;   out: A = collision flags
; ---------------------------------------------------------------------------
.proc sprh_move_dir
        sta     sprh_tmp
        txa
        pha
        lda     sprh_tmp
        tay
        lda     sprh_dirx,y
        sta     sprh_dx
        lda     sprh_diry,y
        sta     sprh_dy
        pla
        tax
        jmp     sprh_move
.endproc

; ---------------------------------------------------------------------------
; sprh_colour
;   in:  X = slot, A = ink 0..7
;   out: -
; ---------------------------------------------------------------------------
.proc sprh_colour
        and     #7
        sta     sprh_ink,x
        rts
.endproc

; ---------------------------------------------------------------------------
; sprh_touch
;   in:  X = first slot, Y = second slot
;   out: A = 1 if the two rectangles overlap, 0 otherwise
; ---------------------------------------------------------------------------
.proc sprh_touch
        stx     sprh_i
        sty     sprh_j

        ldx     sprh_i
        lda     sprh_x,x
        sta     sprh_ax
        lda     sprh_y,x
        sta     sprh_ay
        lda     sprh_w,x
        sta     sprh_aw
        lda     sprh_h,x
        sta     sprh_ah

        ldx     sprh_j
        lda     sprh_x,x
        sta     sprh_bx
        lda     sprh_y,x
        sta     sprh_by
        lda     sprh_w,x
        sta     sprh_bw
        lda     sprh_h,x
        sta     sprh_bh

        lda     sprh_bx
        clc
        adc     sprh_bw
        sta     sprh_tmp
        lda     sprh_ax
        cmp     sprh_tmp
        bcs     @no
        lda     sprh_ax
        clc
        adc     sprh_aw
        sta     sprh_tmp
        lda     sprh_bx
        cmp     sprh_tmp
        bcs     @no
        lda     sprh_by
        clc
        adc     sprh_bh
        sta     sprh_tmp
        lda     sprh_ay
        cmp     sprh_tmp
        bcs     @no
        lda     sprh_ay
        clc
        adc     sprh_ah
        sta     sprh_tmp
        lda     sprh_by
        cmp     sprh_tmp
        bcs     @no
        lda     #1
        rts
@no:
        lda     #0
        rts
.endproc

; ---------------------------------------------------------------------------
; Internal helpers
; ---------------------------------------------------------------------------

; X = slot -> sprh_undo = page-aligned table + slot*64.
.proc sprh_undo_ptr
        txa
        and     #3
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a
        sta     sprh_undo
        txa
        lsr     a
        lsr     a
        clc
        adc     #>sprh_undo_tab
        sta     sprh_undo+1
        rts
.endproc

; A = pixel row -> sprh_p = $A000 + row*40.
.proc sprh_rowbase
        sta     sprh_tmp
        lda     #0
        sta     sprh_p+1
        lda     sprh_tmp
        asl     a
        rol     sprh_p+1
        asl     a
        rol     sprh_p+1
        asl     a
        rol     sprh_p+1
        sta     sprh_p
        sta     sprh_base
        lda     sprh_p+1
        sta     sprh_base+1
        asl     sprh_p
        rol     sprh_p+1
        asl     sprh_p
        rol     sprh_p+1
        lda     sprh_p
        clc
        adc     sprh_base
        sta     sprh_p
        lda     sprh_p+1
        adc     sprh_base+1
        clc
        adc     #>SPRH_SCREEN
        sta     sprh_p+1
        rts
.endproc

; Erase slot X using its saved bytes.
.proc sprh_erase_one
        jsr     sprh_undo_ptr
        lda     #0
        sta     sprh_r
@row:
        lda     sprh_y,x
        clc
        adc     sprh_r
        jsr     sprh_rowbase
        lda     sprh_x,x
        sec
        sbc     #1
        clc
        adc     sprh_p
        sta     sprh_dst
        lda     sprh_p+1
        adc     #0
        sta     sprh_dst+1

        lda     sprh_w,x
        clc
        adc     #2
        sta     sprh_ccnt

        ldy     #0
@copy:
        lda     (sprh_undo),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_ccnt
        bne     @copy

        lda     sprh_undo
        clc
        adc     sprh_ccnt
        sta     sprh_undo
        lda     sprh_undo+1
        adc     #0
        sta     sprh_undo+1

        inc     sprh_r
        lda     sprh_r
        cmp     sprh_h,x
        bne     @row

        lda     sprh_flags,x
        and     #$FF-SPRH_VIS
        sta     sprh_flags,x
        rts
.endproc

; Draw slot X, saving the bytes underneath.
.proc sprh_draw_one
        jsr     sprh_undo_ptr
        lda     sprh_shape_lo,x
        sta     sprh_src
        lda     sprh_shape_hi,x
        sta     sprh_src+1

        lda     #0
        sta     sprh_r
@row:
        lda     sprh_y,x
        clc
        adc     sprh_r
        jsr     sprh_rowbase
        lda     sprh_x,x
        sec
        sbc     #1
        clc
        adc     sprh_p
        sta     sprh_dst
        lda     sprh_p+1
        adc     #0
        sta     sprh_dst+1

        lda     sprh_w,x
        clc
        adc     #2
        sta     sprh_ccnt

        ldy     #0
@save:
        lda     (sprh_dst),y
        sta     (sprh_undo),y
        iny
        cpy     sprh_ccnt
        bne     @save

        ldy     #0
        lda     sprh_ink,x
        sta     (sprh_dst),y

        lda     sprh_w,x
        sta     sprh_tmp
        ldy     #0
@px:
        cpy     sprh_tmp
        beq     @bg
        lda     (sprh_src),y
        ora     #$40
        iny
        sta     (sprh_dst),y
        jmp     @px

@bg:
        lda     sprh_bgink
        iny
        sta     (sprh_dst),y

        lda     sprh_src
        clc
        adc     sprh_w,x
        sta     sprh_src
        lda     sprh_src+1
        adc     #0
        sta     sprh_src+1

        lda     sprh_undo
        clc
        adc     sprh_ccnt
        sta     sprh_undo
        lda     sprh_undo+1
        adc     #0
        sta     sprh_undo+1

        inc     sprh_r
        lda     sprh_r
        cmp     sprh_h,x
        bne     @row

        lda     sprh_flags,x
        ora     #SPRH_VIS
        sta     sprh_flags,x
        rts
.endproc

; Can slot X occupy (sprh_nx, sprh_ny)?  C=1 clear, C=0 blocked.
.proc sprh_check
        lda     sprh_nx
        cmp     #1
        bcc     @fail
        clc
        adc     sprh_w,x
        cmp     #SPRH_COLS
        bcs     @fail

        lda     sprh_ny
        clc
        adc     sprh_h,x
        cmp     #SPRH_ROWS+1
        bcs     @fail

        lda     #0
        sta     sprh_r
@row:
        lda     sprh_ny
        clc
        adc     sprh_r
        jsr     sprh_rowbase
        lda     sprh_nx
        clc
        adc     sprh_p
        sta     sprh_p
        lda     sprh_p+1
        adc     #0
        sta     sprh_p+1

        lda     sprh_w,x
        sta     sprh_tmp
        ldy     #0
@col:
        lda     (sprh_p),y
        and     #$60
        beq     @clear
        lda     (sprh_p),y
        and     #$3F
        bne     @fail
@clear:
        iny
        cpy     sprh_tmp
        bne     @col

        inc     sprh_r
        lda     sprh_r
        cmp     sprh_h,x
        bne     @row
        sec
        rts
@fail:
        clc
        rts
.endproc

sprh_dirx:
        .byte  0,  1,  1,  1,  0, $FF, $FF, $FF
sprh_diry:
        .byte $FF, $FF,  0,  1,  1,  1,  0, $FF

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
.segment "DATA"

sprh_bgink:     .byte 7
sprh_dx:        .byte 0
sprh_dy:        .byte 0
sprh_x:         .res SPRH_MAX
sprh_y:         .res SPRH_MAX
sprh_w:         .res SPRH_MAX
sprh_h:         .res SPRH_MAX
sprh_ink:       .res SPRH_MAX
sprh_flags:     .res SPRH_MAX
sprh_shape_lo:  .res SPRH_MAX
sprh_shape_hi:  .res SPRH_MAX

sprh_i:         .byte 0
sprh_j:         .byte 0
sprh_r:         .byte 0
sprh_ccnt:      .byte 0
sprh_flags_tmp: .byte 0
sprh_nx:        .byte 0
sprh_ny:        .byte 0
sprh_tmp:       .byte 0
sprh_base:      .word 0
sprh_ax:        .byte 0
sprh_ay:        .byte 0
sprh_aw:        .byte 0
sprh_ah:        .byte 0
sprh_bx:        .byte 0
sprh_by:        .byte 0
sprh_bw:        .byte 0
sprh_bh:        .byte 0

.segment "SPRHTAB"
sprh_undo_tab:
        .res    512
