; ---------------------------------------------------------------------------
; Oric Sprite Library
;
; Small text-mode character-sprite engine for the Oric-1, Atmos and
; Telestrat/Stratos.  Each sprite is a rectangle of 1..4 x 1..4 character
; cells, drawn with its own ink colour using Oric serial attributes.
;
; Frame model:
;     jsr spr_begin      ; erase all sprites, screen shows the background
;     ... move sprites, read keys, resolve collisions ...
;     jsr spr_end        ; draw all sprites in slot order
;
; See docs/API.md for the full interface.
; ---------------------------------------------------------------------------

.include "sprlib.inc"

.export spr_init, spr_new, spr_load, spr_delete, spr_begin, spr_end
.export spr_move, spr_move_dir, spr_setpos, spr_colour, spr_touch, spr_glyph
.export spr_jumps, spr_bgink, spr_dx, spr_dy

.segment "CODE"

; ---------------------------------------------------------------------------
; Jump table.  Offsets: init 0, new 3, delete 6, begin 9, end 12,
; move 15, move_dir 18, colour 21, touch 24, glyph 27, load 30,
; setpos 33.
; ---------------------------------------------------------------------------
spr_jumps:
        jmp     spr_init        ; 0
        jmp     spr_new         ; 3
        jmp     spr_delete      ; 6
        jmp     spr_begin       ; 9
        jmp     spr_end         ; 12
        jmp     spr_move        ; 15
        jmp     spr_move_dir    ; 18
        jmp     spr_colour      ; 21
        jmp     spr_touch       ; 24
        jmp     spr_glyph       ; 27
        jmp     spr_load        ; 30
        jmp     spr_setpos      ; 33

; ---------------------------------------------------------------------------
; spr_init
;   in:  -
;   out: -
; Clears the text screen and the sprite list, and sets the restore ink.
; ---------------------------------------------------------------------------
.proc spr_init
        lda     #7
        sta     spr_bgink
        lda     #0
        sta     spr_dx
        sta     spr_dy

        ; The text cursor would blink over the cleared screen; turn it off.
        lda     $026A
        and     #$FE
        sta     $026A

        ; Fill $BB80..$BFDF (1120 bytes) with spaces.
        lda     #$80
        sta     spr_p
        lda     #$BB
        sta     spr_p+1
        ldx     #4
@page:
        ldy     #0
        lda     #$20
@fill:
        sta     (spr_p),y
        iny
        bne     @fill
        inc     spr_p+1
        dex
        bne     @page
        ldy     #0
@rest:
        sta     (spr_p),y
        iny
        cpy     #96
        bne     @rest

        ldx     #SPR_MAX-1
        lda     #0
@flags:
        sta     spr_flags,x
        dex
        bpl     @flags
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_new
;   in:  X/Y = pointer to a sprite definition
;   out: A = slot 0..7, or $FF if the table is full/invalid
; Allocates a slot and copies the definition.  The sprite is not drawn
; until the next spr_end.
; ---------------------------------------------------------------------------
.proc spr_new
        stx     spr_p
        sty     spr_p+1

        ldx     #0
@find:
        lda     spr_flags,x
        and     #SPR_LIVE
        beq     @found
        inx
        cpx     #SPR_MAX
        bne     @find
        lda     #$FF
        rts

@found:
        ldy     #0
        lda     (spr_p),y
        sta     spr_x,x
        iny
        lda     (spr_p),y
        sta     spr_y,x
        iny
        lda     (spr_p),y
        sta     spr_w,x
        iny
        lda     (spr_p),y
        sta     spr_h,x
        iny
        lda     (spr_p),y
        and     #7
        sta     spr_ink,x

        lda     spr_w,x
        beq     @bad
        cmp     #SPR_WMAX+1
        bcs     @bad
        lda     spr_h,x
        beq     @bad
        cmp     #SPR_HMAX+1
        bcs     @bad

        lda     spr_x,x
        cmp     #1
        bcc     @bad
        clc
        adc     spr_w,x
        cmp     #SPR_COLS
        bcs     @bad

        lda     spr_y,x
        clc
        adc     spr_h,x
        cmp     #SPR_ROWS+1
        bcs     @bad

        lda     spr_p
        clc
        adc     #5
        sta     spr_shape_lo,x
        lda     spr_p+1
        adc     #0
        sta     spr_shape_hi,x
        lda     #SPR_LIVE
        sta     spr_flags,x
        txa
        rts
@bad:
        lda     #$FF
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_load
;   in:  X/Y = pointer to an editor text block (header, codes, glyphs)
;   out: A = slot 0..7, or $FF if the block is invalid/full
; Uploads the block's glyphs into the charset and registers the sprite.
; The codes are read from the block, so a multi-sprite collection can give
; each sprite its own run of printable codes.  The block must stay resident.
; ---------------------------------------------------------------------------
.proc spr_load
        stx     spr_p
        sty     spr_p+1

        ldy     #2
        lda     (spr_p),y       ; w
        beq     @bad
        cmp     #SPR_WMAX+1
        bcs     @bad
        sta     spr_ccnt
        iny
        lda     (spr_p),y       ; h
        beq     @bad
        cmp     #SPR_HMAX+1
        bcs     @bad
        sta     spr_tmp
        jmp     @ok
@bad:
        lda     #$FF
        rts
@ok:

        ; spr_i = w*h
        lda     #0
        sta     spr_i
@mul:
        lda     spr_i
        clc
        adc     spr_ccnt
        sta     spr_i
        dec     spr_tmp
        bne     @mul

        ; The block's first shape byte is the first screen code.
        ldy     #5
        lda     (spr_p),y
        sta     spr_ccnt
        cmp     #$20
        bcc     @bad
        clc
        adc     spr_i
        cmp     #$81            ; last code must be <= $7F
        bcs     @bad

        lda     #0
        sta     spr_j
@glyph:
        lda     spr_j
        cmp     spr_i
        bcs     @new

        ; spr_src = block + 5 + w*h + cell*8
        lda     spr_p
        clc
        adc     #5
        sta     spr_src
        lda     spr_p+1
        adc     #0
        sta     spr_src+1

        lda     spr_src
        clc
        adc     spr_i
        sta     spr_src
        lda     spr_src+1
        adc     #0
        sta     spr_src+1

        lda     spr_j
        asl     a
        asl     a
        asl     a
        clc
        adc     spr_src
        sta     spr_src
        lda     spr_src+1
        adc     #0
        sta     spr_src+1

        lda     spr_ccnt
        clc
        adc     spr_j
        ldx     spr_src
        ldy     spr_src+1
        jsr     spr_glyph
        inc     spr_j
        bne     @glyph
@new:
        ldx     spr_p
        ldy     spr_p+1
        jmp     spr_new
.endproc

; ---------------------------------------------------------------------------
; spr_delete
;   in:  X = slot
;   out: -
; Removes the sprite from the list.  Call between spr_begin and spr_end,
; or call spr_begin afterwards, so its old image is erased.
; ---------------------------------------------------------------------------
.proc spr_delete
        lda     #0
        sta     spr_flags,x
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_begin
;   in:  -
;   out: -
; Erases every currently drawn sprite in reverse order, unwinding overlaps.
; Afterwards the screen contains only the background.
; ---------------------------------------------------------------------------
.proc spr_begin
        ldx     #SPR_MAX-1
@loop:
        lda     spr_flags,x
        and     #SPR_VIS
        beq     @next
        jsr     spr_erase_one
@next:
        dex
        bpl     @loop
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_end
;   in:  -
;   out: -
; Draws every live sprite in slot order.
; ---------------------------------------------------------------------------
.proc spr_end
        ldx     #0
@loop:
        lda     spr_flags,x
        and     #SPR_LIVE
        beq     @next
        lda     spr_flags,x
        and     #SPR_VIS
        bne     @next
        jsr     spr_draw_one
@next:
        inx
        cpx     #SPR_MAX
        bne     @loop
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_move
;   in:  X = slot, spr_dx/spr_dy = signed cell deltas
;   out: A = collision flags (bit 0 = X blocked, bit 1 = Y blocked)
; Applies the signed deltas one axis at a time, allowing sliding along
; obstacles.  Only the destination is tested, not the path, so use a
; delta of -1, 0 or +1 per step.  Background characters block movement;
; other sprites do not.  Call after spr_begin, when only the background
; is on screen.
; ---------------------------------------------------------------------------
.proc spr_move
        lda     #0
        sta     spr_flags_tmp

        lda     spr_dx
        beq     @tryy
        lda     spr_x,x
        clc
        adc     spr_dx
        sta     spr_nx
        lda     spr_y,x
        sta     spr_ny
        jsr     spr_check
        bcc     @blockx
        lda     spr_nx
        sta     spr_x,x
        jmp     @tryy
@blockx:
        lda     spr_flags_tmp
        ora     #SPR_BLOCKX
        sta     spr_flags_tmp

@tryy:
        lda     spr_dy
        beq     @done
        lda     spr_y,x
        clc
        adc     spr_dy
        sta     spr_ny
        lda     spr_x,x
        sta     spr_nx
        jsr     spr_check
        bcc     @blocky
        lda     spr_ny
        sta     spr_y,x
        jmp     @done
@blocky:
        lda     spr_flags_tmp
        ora     #SPR_BLOCKY
        sta     spr_flags_tmp
@done:
        lda     spr_flags_tmp
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_move_dir
;   in:  X = slot, A = direction 0..7 (0 = up, clockwise)
;   out: A = collision flags
; ---------------------------------------------------------------------------
.proc spr_move_dir
        sta     spr_tmp
        txa
        pha
        lda     spr_tmp
        tay
        lda     spr_dirx,y
        sta     spr_dx
        lda     spr_diry,y
        sta     spr_dy
        pla
        tax
        jmp     spr_move
.endproc

; ---------------------------------------------------------------------------
; spr_setpos
;   in:  X = slot, A = x, Y = y
;   out: A = 1 if the position is valid, 0 otherwise
; Sets the slot position directly.  Call between spr_begin and spr_end so
; the old image is erased; this does not repaint the screen itself.
; ---------------------------------------------------------------------------
.proc spr_setpos
        sta     spr_nx
        sty     spr_ny

        lda     spr_nx
        cmp     #1
        bcc     @bad
        clc
        adc     spr_w,x
        bcs     @bad            ; x wrapped past 255
        cmp     #SPR_COLS
        bcs     @bad

        lda     spr_ny
        clc
        adc     spr_h,x
        bcs     @bad            ; y wrapped past 255
        cmp     #SPR_ROWS+1
        bcs     @bad

        lda     spr_nx
        sta     spr_x,x
        lda     spr_ny
        sta     spr_y,x
        lda     #1
        rts
@bad:
        lda     #0
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_colour
;   in:  X = slot, A = ink 0..7
;   out: -
; ---------------------------------------------------------------------------
.proc spr_colour
        and     #7
        sta     spr_ink,x
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_touch
;   in:  X = first slot, Y = second slot
;   out: A = 1 if the two rectangles overlap, 0 otherwise
; ---------------------------------------------------------------------------
.proc spr_touch
        stx     spr_i
        sty     spr_j

        ldx     spr_i
        lda     spr_x,x
        sta     spr_ax
        lda     spr_y,x
        sta     spr_ay
        lda     spr_w,x
        sta     spr_aw
        lda     spr_h,x
        sta     spr_ah

        ldx     spr_j
        lda     spr_x,x
        sta     spr_bx
        lda     spr_y,x
        sta     spr_by
        lda     spr_w,x
        sta     spr_bw
        lda     spr_h,x
        sta     spr_bh

        lda     spr_bx
        clc
        adc     spr_bw
        sta     spr_tmp
        lda     spr_ax
        cmp     spr_tmp
        bcs     @no
        lda     spr_ax
        clc
        adc     spr_aw
        sta     spr_tmp
        lda     spr_bx
        cmp     spr_tmp
        bcs     @no
        lda     spr_by
        clc
        adc     spr_bh
        sta     spr_tmp
        lda     spr_ay
        cmp     spr_tmp
        bcs     @no
        lda     spr_ay
        clc
        adc     spr_ah
        sta     spr_tmp
        lda     spr_by
        cmp     spr_tmp
        bcs     @no
        lda     #1
        rts
@no:
        lda     #0
        rts
.endproc

; ---------------------------------------------------------------------------
; spr_glyph
;   in:  A = printable screen code ($20..$7F), X/Y = pointer to 8 bytes
;   out: -
; Copies a 6x8 glyph into the Oric text charset.  Pixel bit 5 is the
; leftmost dot; bits 6-7 are ignored by the ULA.
; ---------------------------------------------------------------------------
.proc spr_glyph
        cmp     #$20
        bcc     @done
        cmp     #$80
        bcs     @done
        sta     spr_tmp
        stx     spr_src
        sty     spr_src+1

        ; dest = $B400 + code * 8
        lda     #0
        sta     spr_dst+1
        lda     spr_tmp
        asl     a
        rol     spr_dst+1
        asl     a
        rol     spr_dst+1
        asl     a
        rol     spr_dst+1
        clc
        adc     #$00
        sta     spr_dst
        lda     spr_dst+1
        adc     #$B4
        sta     spr_dst+1

        ldy     #0
@copy:
        lda     (spr_src),y
        sta     (spr_dst),y
        iny
        cpy     #8
        bne     @copy
@done:
        rts
.endproc

; ---------------------------------------------------------------------------
; Internal helpers
; ---------------------------------------------------------------------------

; X = slot -> spr_undo = page-aligned undo table + slot*32
.proc spr_undo_ptr
        txa
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a
        sta     spr_undo
        lda     #>spr_undo_tab
        sta     spr_undo+1
        rts
.endproc

; Erase slot X using its saved cells.
.proc spr_erase_one
        jsr     spr_undo_ptr
        lda     #0
        sta     spr_r
@row:
        lda     spr_y,x
        clc
        adc     spr_r
        tay
        lda     spr_x,x
        sec
        sbc     #1
        clc
        adc     spr_rowlo,y
        sta     spr_dst
        lda     spr_rowhi,y
        adc     #0
        sta     spr_dst+1

        lda     spr_w,x
        clc
        adc     #2
        sta     spr_ccnt

        ldy     #0
@copy:
        lda     (spr_undo),y
        sta     (spr_dst),y
        iny
        cpy     spr_ccnt
        bne     @copy

        lda     spr_undo
        clc
        adc     spr_ccnt
        sta     spr_undo
        lda     spr_undo+1
        adc     #0
        sta     spr_undo+1

        inc     spr_r
        lda     spr_r
        cmp     spr_h,x
        bne     @row

        lda     spr_flags,x
        and     #$FF-SPR_VIS
        sta     spr_flags,x
        rts
.endproc

; Draw slot X, saving the cells underneath.
.proc spr_draw_one
        jsr     spr_undo_ptr
        lda     spr_shape_lo,x
        sta     spr_src
        lda     spr_shape_hi,x
        sta     spr_src+1

        lda     #0
        sta     spr_r
@row:
        lda     spr_y,x
        clc
        adc     spr_r
        tay
        lda     spr_x,x
        sec
        sbc     #1
        clc
        adc     spr_rowlo,y
        sta     spr_dst
        lda     spr_rowhi,y
        adc     #0
        sta     spr_dst+1

        lda     spr_w,x
        clc
        adc     #2
        sta     spr_ccnt

        ldy     #0
@save:
        lda     (spr_dst),y
        sta     (spr_undo),y
        iny
        cpy     spr_ccnt
        bne     @save

        ldy     #0
        lda     spr_ink,x
        sta     (spr_dst),y

        lda     spr_w,x
        sta     spr_tmp
        ldy     #0
@glyph:
        cpy     spr_tmp
        beq     @attr
        lda     (spr_src),y
        iny
        sta     (spr_dst),y
        jmp     @glyph

@attr:
        lda     spr_bgink
        ldy     spr_ccnt
        dey
        sta     (spr_dst),y

        lda     spr_src
        clc
        adc     spr_w,x
        sta     spr_src
        lda     spr_src+1
        adc     #0
        sta     spr_src+1

        lda     spr_undo
        clc
        adc     spr_ccnt
        sta     spr_undo
        lda     spr_undo+1
        adc     #0
        sta     spr_undo+1

        inc     spr_r
        lda     spr_r
        cmp     spr_h,x
        bne     @row

        lda     spr_flags,x
        ora     #SPR_VIS
        sta     spr_flags,x
        rts
.endproc

; Can slot X occupy (spr_nx, spr_ny)?  C=1 clear, C=0 blocked.
.proc spr_check
        lda     spr_nx
        cmp     #1
        bcc     @fail
        clc
        adc     spr_w,x
        cmp     #SPR_COLS
        bcs     @fail

        lda     spr_ny
        clc
        adc     spr_h,x
        bcs     @fail            ; y wrapped past 255
        cmp     #SPR_ROWS+1
        bcs     @fail

        lda     #0
        sta     spr_r
@row:
        lda     spr_ny
        clc
        adc     spr_r
        tay
        lda     spr_rowlo,y
        clc
        adc     spr_nx
        sta     spr_p
        lda     spr_rowhi,y
        adc     #0
        sta     spr_p+1

        lda     spr_w,x
        sta     spr_tmp
        ldy     #0
@col:
        lda     (spr_p),y
        cmp     #$20
        beq     @clear
        bcc     @clear
        clc
        rts
@clear:
        iny
        cpy     spr_tmp
        bne     @col

        inc     spr_r
        lda     spr_r
        cmp     spr_h,x
        bne     @row
        sec
        rts
@fail:
        clc
        rts
.endproc

spr_dirx:
        .byte  0,  1,  1,  1,  0, $FF, $FF, $FF
spr_diry:
        .byte $FF, $FF,  0,  1,  1,  1,  0, $FF

; ---------------------------------------------------------------------------
; Data
; ---------------------------------------------------------------------------
.segment "RODATA"

spr_rowlo:
.repeat SPR_ROWS, i
        .byte <(SPR_SCREEN + SPR_COLS * i)
.endrepeat
spr_rowhi:
.repeat SPR_ROWS, i
        .byte >(SPR_SCREEN + SPR_COLS * i)
.endrepeat

.segment "DATA"

spr_bgink:      .byte 7
spr_dx:         .byte 0
spr_dy:         .byte 0
spr_x:          .res SPR_MAX
spr_y:          .res SPR_MAX
spr_w:          .res SPR_MAX
spr_h:          .res SPR_MAX
spr_ink:        .res SPR_MAX
spr_flags:      .res SPR_MAX
spr_shape_lo:   .res SPR_MAX
spr_shape_hi:   .res SPR_MAX

spr_i:          .byte 0
spr_j:          .byte 0
spr_r:          .byte 0
spr_ccnt:       .byte 0
spr_flags_tmp:  .byte 0
spr_nx:         .byte 0
spr_ny:         .byte 0
spr_tmp:        .byte 0
spr_ax:         .byte 0
spr_ay:         .byte 0
spr_aw:         .byte 0
spr_ah:         .byte 0
spr_bx:         .byte 0
spr_by:         .byte 0
spr_bw:         .byte 0
spr_bh:         .byte 0

.segment "SPRTAB"
spr_undo_tab:
        .res    256
