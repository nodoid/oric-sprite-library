; ---------------------------------------------------------------------------
; Oric Sprite Library - HIRES module
;
; Pixel sprites in the Oric HIRES screen: $A000-$BF3F, 200 rows of 40
; bytes, six pixels per byte.  A sprite is a rectangle of 1..6 byte
; columns and 1..8 pixel rows, positioned at any pixel x and row y.
; Drawing shifts the bitmap bytes by x % 6, so horizontal movement is
; one pixel at a time.
;
; Frame model (identical to the text library):
;     jsr sprh_begin     ; erase all sprites, screen shows the background
;     ... move sprites, read keys, resolve collisions ...
;     jsr sprh_end       ; draw all sprites in slot order
;
; See docs/API.md for the full interface.
; ---------------------------------------------------------------------------

.include "sprhires.inc"

.export sprh_init, sprh_new, sprh_load, sprh_delete, sprh_begin, sprh_end
.export sprh_move, sprh_move_solid, sprh_move_dir, sprh_setpos, sprh_colour, sprh_touch
.export sprh_jumps, sprh_bgink, sprh_dx, sprh_dy

.segment "CODE"

; ---------------------------------------------------------------------------
; Jump table.  Offsets: init 0, new 3, delete 6, begin 9, end 12,
; move 15, move_dir 18, colour 21, touch 24, load 27, setpos 30.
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
        jmp     sprh_load       ; 27
        jmp     sprh_setpos     ; 30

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

        ; The text cursor keeps blinking in the last rows of the HIRES
        ; screen, which overlap the text screen.  Clear its flag so it
        ; stops being drawn into the bitmap.
        lda     $026A
        and     #$FE
        sta     $026A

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
        cmp     #SPRH_XMIN
        bcc     @bad

        ; x <= 234 - 6*w, so the right restore cell is on screen.
        lda     sprh_w,x
        asl     a
        sta     sprh_tmp
        asl     a
        clc
        adc     sprh_tmp
        sta     sprh_tmp
        lda     #SPRH_XRIGHT
        sec
        sbc     sprh_tmp
        cmp     sprh_x,x
        bcc     @bad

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
; sprh_load
;   in:  X/Y = pointer to an editor HIRES block
;   out: A = slot 0..7, or $FF if the block is invalid/full
; A HIRES editor block is already a sprh_new definition, so this is the
; named import entry point for designer output.  The block must stay
; resident.
; ---------------------------------------------------------------------------
.proc sprh_load
        jmp     sprh_new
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
        lda     #0
        sta     sprh_cache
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
;   in:  X = slot, sprh_dx/sprh_dy = signed pixel/row deltas
;   out: A = collision flags (bit 0 = X blocked, bit 1 = Y blocked)
; Applies the signed deltas one axis at a time, allowing sliding along
; obstacles.  Only the destination is tested, not the path, so keep the
; deltas small.  Background pixels block movement; other sprites do not.
; Call after sprh_begin.
; ---------------------------------------------------------------------------
.proc sprh_move
        lda     #0
        sta     sprh_flags_tmp
        sta     sprh_check_old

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
; sprh_move_solid
;   in:  X = slot, sprh_dx/sprh_dy = signed deltas
;   out: A = collision flags
; Composite move: draws the new image over the old one, then restores only
; the old bytes the new image does not cover, so the sprite is never blank.
; Checks the destination background like sprh_move, using the saved old
; background for the old rectangle so the sprite does not block itself.
; ---------------------------------------------------------------------------
.proc sprh_move_solid
        stx     sprh_slot
        lda     sprh_x,x
        sta     sprh_oldx
        lda     sprh_y,x
        sta     sprh_oldy
        lda     sprh_flags,x
        sta     sprh_oldvis
        lda     #0
        sta     sprh_flags_tmp

        ; New x, clamped to 6..234-6*w.
        lda     sprh_x,x
        clc
        adc     sprh_dx
        sta     sprh_newx
        cmp     #SPRH_XMIN
        bcs     @xmin
        lda     #SPRH_XMIN
        sta     sprh_newx
        lda     sprh_flags_tmp
        ora     #SPRH_BLOCKX
        sta     sprh_flags_tmp
@xmin:
        lda     sprh_w,x
        asl     a
        sta     sprh_tmp
        asl     a
        clc
        adc     sprh_tmp
        sta     sprh_tmp
        lda     #SPRH_XRIGHT
        sec
        sbc     sprh_tmp
        sta     sprh_tmp
        lda     sprh_newx
        cmp     sprh_tmp
        bcc     @xmax
        beq     @xmax
        lda     sprh_tmp
        sta     sprh_newx
        lda     sprh_flags_tmp
        ora     #SPRH_BLOCKX
        sta     sprh_flags_tmp
@xmax:
        ; New y, clamped to 0..200-h.  Rows 128..199 are valid, so a
        ; negative result only means underflow when dy itself is negative.
        lda     sprh_y,x
        clc
        adc     sprh_dy
        sta     sprh_newy
        bcs     @ypos
        lda     sprh_dy
        bmi     @ynegcheck
        jmp     @ypos
@ynegcheck:
        lda     sprh_newy
        bmi     @yneg
@ypos:
        lda     #SPRH_ROWS
        sec
        sbc     sprh_h,x
        sta     sprh_tmp
        lda     sprh_newy
        cmp     sprh_tmp
        bcc     @ymax
        beq     @ymax
        lda     sprh_tmp
        sta     sprh_newy
        lda     sprh_flags_tmp
        ora     #SPRH_BLOCKY
        sta     sprh_flags_tmp
        jmp     @ymax
@yneg:
        lda     #0
        sta     sprh_newy
        lda     sprh_flags_tmp
        ora     #SPRH_BLOCKY
        sta     sprh_flags_tmp
@ymax:
        lda     sprh_newx
        cmp     sprh_oldx
        bne     @moved
        lda     sprh_newy
        cmp     sprh_oldy
        bne     @moved
        lda     sprh_flags_tmp
        rts
@moved:
        lda     sprh_oldvis
        and     #SPRH_VIS
        bne     @visible
        lda     sprh_newx
        sta     sprh_x,x
        lda     sprh_newy
        sta     sprh_y,x
        jsr     sprh_draw_one
        lda     sprh_flags_tmp
        rts
@visible:
        ; Old rectangle geometry.
        lda     sprh_oldx
        jsr     sprh_div6
        lda     sprh_col
        sta     sprh_oldcol
        lda     sprh_phase
        sta     sprh_oldphase
        sta     sprh_tmp
        lda     sprh_w,x
        sta     sprh_oldcnt
        lda     sprh_tmp
        beq     @oldnp
        inc     sprh_oldcnt
@oldnp:
        lda     sprh_oldcnt
        clc
        adc     #2
        sta     sprh_oldw
        lda     sprh_oldcol
        sec
        sbc     #1
        sta     sprh_oldleft
        clc
        adc     sprh_oldw
        sta     sprh_oldright

        ; Keep the old background: the draw below overwrites the undo buffer.
        jsr     sprh_undo_ptr
        lda     #0
        sta     sprh_tmp2
        lda     sprh_h,x
        sta     sprh_tmp
@mul:
        lda     sprh_tmp2
        clc
        adc     sprh_oldw
        sta     sprh_tmp2
        dec     sprh_tmp
        bne     @mul
        ldy     #0
@copyold:
        lda     (sprh_undo),y
        sta     sprh_oldundo,y
        iny
        cpy     sprh_tmp2
        bne     @copyold

        ; New rectangle geometry.  It is computed before the checks so a
        ; move that stays inside the old rectangle can skip them.
        lda     sprh_newx
        jsr     sprh_div6
        lda     sprh_col
        sta     sprh_newcol
        lda     sprh_phase
        sta     sprh_tmp
        lda     sprh_w,x
        sta     sprh_newcnt
        lda     sprh_tmp
        beq     @newnp
        inc     sprh_newcnt
@newnp:
        lda     sprh_newcnt
        clc
        adc     #2
        sta     sprh_neww
        lda     sprh_newcol
        sec
        sbc     #1
        sta     sprh_newleft
        clc
        adc     sprh_neww
        sta     sprh_newright

        ; No check has run yet, so the draw cannot reuse a row cache.
        lda     #$FF
        sta     sprh_nx
        sta     sprh_ny

        ; Every byte of a contained move is one the sprite already covers,
        ; so only another sprite overlapping it could be hit.
        lda     sprh_newy
        cmp     sprh_oldy
        bne     @docheck
        lda     sprh_newleft
        cmp     sprh_oldleft
        bcc     @docheck
        clc
        adc     sprh_neww
        cmp     sprh_oldright
        beq     @skipcheck
        bcs     @docheck
@skipcheck:
        jmp     @checks_done
@docheck:

        ; Rebuild the old image's own bytes for every row from the cache
        ; the draw saved.  The destination check masks them row by row:
        ; the sprite does not block itself, while other sprites drawn over
        ; the old rectangle still do.
        jsr     sprh_undo_ptr
        lda     #0
        sta     sprh_r
@oldrow:
        ; oldrows row pointer = sprh_oldrows + r*9
        lda     sprh_r
        asl     a
        asl     a
        asl     a
        clc
        adc     sprh_r
        clc
        adc     #<sprh_oldrows
        sta     sprh_p
        lda     #>sprh_oldrows
        adc     #0
        sta     sprh_p+1
        lda     sprh_ink,x
        ldy     #0
        sta     (sprh_p),y

        ; cache row pointer = sprh_imgbase + r*7
        lda     sprh_r
        asl     a
        asl     a
        asl     a
        sec
        sbc     sprh_r
        clc
        adc     sprh_imgbase
        sta     sprh_src
        lda     sprh_imgbase+1
        adc     #0
        sta     sprh_src+1

        ldy     #0
@oldbyte:
        lda     (sprh_src),y
        iny
        sta     (sprh_p),y
        cpy     sprh_oldcnt
        bne     @oldbyte
        lda     sprh_bgink
        iny
        sta     (sprh_p),y
        inc     sprh_r
        lda     sprh_r
        cmp     sprh_h,x
        bne     @oldrow

        ; Check the destination against the background, masking out the
        ; sprite's own old ink so it does not block itself.
        lda     #1
        sta     sprh_check_old
        lda     sprh_dx
        beq     @checky
        lda     sprh_newx
        sta     sprh_nx
        lda     sprh_oldy
        sta     sprh_ny
        jsr     sprh_check
        bcs     @xok
        lda     sprh_oldx
        sta     sprh_newx
        lda     sprh_flags_tmp
        ora     #SPRH_BLOCKX
        sta     sprh_flags_tmp
@xok:
@checky:
        lda     sprh_dy
        beq     @checks_done
        lda     sprh_newy
        sta     sprh_ny
        lda     sprh_newx
        sta     sprh_nx
        jsr     sprh_check
        bcs     @yok
        lda     sprh_oldy
        sta     sprh_newy
        lda     sprh_flags_tmp
        ora     #SPRH_BLOCKY
        sta     sprh_flags_tmp
@yok:
@checks_done:
        lda     #0
        sta     sprh_check_old

        ; The check left the shifted bytes of the rows it tested; the draw
        ; can use them when it lands on exactly those rows.
        sta     sprh_cache
        lda     sprh_newx
        cmp     sprh_nx
        bne     @nocache
        lda     sprh_newy
        cmp     sprh_ny
        bne     @nocache
        lda     #1
        sta     sprh_cache
@nocache:
        lda     sprh_newx
        cmp     sprh_oldx
        bne     @moved2
        lda     sprh_newy
        cmp     sprh_oldy
        bne     @moved2
        lda     sprh_flags_tmp
        rts
@moved2:
        ; Draw the new image over the old one.
        lda     sprh_newx
        sta     sprh_x,x
        lda     sprh_newy
        sta     sprh_y,x
        jsr     sprh_draw_one

        ; The new undo buffer saved the old sprite in the overlap; replace
        ; those bytes with the real background from the old undo buffer.
        lda     sprh_oldleft
        cmp     sprh_newleft
        bcs     @ol
        lda     sprh_newleft
@ol:
        sta     sprh_rc_x0
        lda     sprh_oldright
        cmp     sprh_newright
        bcc     @or
        lda     sprh_newright
@or:
        sta     sprh_rc_x1
        lda     sprh_oldy
        cmp     sprh_newy
        bcs     @oy
        lda     sprh_newy
@oy:
        sta     sprh_rc_y0
        lda     sprh_oldy
        clc
        adc     sprh_h,x
        sta     sprh_tmp
        lda     sprh_newy
        clc
        adc     sprh_h,x
        cmp     sprh_tmp
        bcs     @oy1
        sta     sprh_tmp
@oy1:
        lda     sprh_tmp
        sta     sprh_rc_y1
        lda     sprh_rc_x0
        cmp     sprh_rc_x1
        bcs     @no_overlap
        lda     sprh_rc_y0
        cmp     sprh_rc_y1
        bcs     @no_overlap
        jsr     sprh_rect_undo
@no_overlap:

        ; Restore the old bytes the new image does not cover.
        ; Top band: old rows above the new rectangle.
        lda     sprh_newy
        cmp     sprh_oldy
        bcc     @top_done
        beq     @top_done
        lda     sprh_oldy
        clc
        adc     sprh_h,x
        sta     sprh_tmp
        lda     sprh_newy
        cmp     sprh_tmp
        bcc     @top_y1
        lda     sprh_tmp
@top_y1:
        sta     sprh_rc_y1
        lda     sprh_oldy
        sta     sprh_rc_y0
        lda     sprh_oldleft
        sta     sprh_rc_x0
        lda     sprh_oldright
        sta     sprh_rc_x1
        jsr     sprh_rect_screen
@top_done:

        ; Bottom band: old rows below the new rectangle.
        lda     sprh_oldy
        clc
        adc     sprh_h,x
        sta     sprh_rc_y1
        lda     sprh_newy
        clc
        adc     sprh_h,x
        cmp     sprh_oldy
        bcs     @bot_y0
        lda     sprh_oldy
@bot_y0:
        sta     sprh_rc_y0
        lda     sprh_rc_y0
        cmp     sprh_rc_y1
        bcs     @bot_done
        lda     sprh_oldleft
        sta     sprh_rc_x0
        lda     sprh_oldright
        sta     sprh_rc_x1
        jsr     sprh_rect_screen
@bot_done:

        ; Middle band: old rows the new rectangle overlaps.
        lda     sprh_oldy
        cmp     sprh_newy
        bcs     @my0
        lda     sprh_newy
@my0:
        sta     sprh_rc_y0
        lda     sprh_oldy
        clc
        adc     sprh_h,x
        sta     sprh_tmp
        lda     sprh_newy
        clc
        adc     sprh_h,x
        cmp     sprh_tmp
        bcs     @my1
        sta     sprh_tmp
@my1:
        lda     sprh_tmp
        sta     sprh_rc_y1
        lda     sprh_rc_y0
        cmp     sprh_rc_y1
        bcs     @mid_done

        ; Left part: old columns left of the new rectangle.
        lda     sprh_oldleft
        sta     sprh_rc_x0
        lda     sprh_oldright
        cmp     sprh_newleft
        bcc     @ml1
        lda     sprh_newleft
@ml1:
        sta     sprh_rc_x1
        lda     sprh_rc_x0
        cmp     sprh_rc_x1
        bcs     @ml_done
        jsr     sprh_rect_screen
@ml_done:

        ; Right part: old columns right of the new rectangle.
        lda     sprh_oldleft
        cmp     sprh_newright
        bcs     @mr0
        lda     sprh_newright
@mr0:
        sta     sprh_rc_x0
        lda     sprh_oldright
        sta     sprh_rc_x1
        lda     sprh_rc_x0
        cmp     sprh_rc_x1
        bcs     @mid_done
        jsr     sprh_rect_screen
@mid_done:
        lda     sprh_flags_tmp
        rts
.endproc

; Copy a rectangle from the saved old background to the screen.
;   sprh_rc_x0/y0 = top-left, sprh_rc_x1/y1 = exclusive bottom-right.
.proc sprh_rect_screen
        lda     sprh_rc_x1
        cmp     sprh_rc_x0
        bcs     @xok
        rts
@xok:
        bne     @xok2
        rts
@xok2:
        sec
        sbc     sprh_rc_x0
        sta     sprh_rc_cols
        lda     sprh_rc_y1
        cmp     sprh_rc_y0
        bcs     @yok
        rts
@yok:
        bne     @yok2
        rts
@yok2:
        sec
        sbc     sprh_rc_y0
        sta     sprh_rc_rows
        jsr     sprh_calc_off
        lda     #<sprh_oldundo
        clc
        adc     sprh_rc_off
        sta     sprh_src
        lda     #>sprh_oldundo
        adc     #0
        sta     sprh_src+1
        lda     sprh_oldw
        sta     sprh_rc_srcstride
        lda     sprh_rc_y0
        jsr     sprh_rowbase
        lda     sprh_p
        clc
        adc     sprh_rc_x0
        sta     sprh_dst
        lda     sprh_p+1
        adc     #0
        sta     sprh_dst+1
        lda     #SPRH_COLS
        sta     sprh_rc_dststride
        jsr     sprh_copy_rect
        rts
.endproc

; Copy a rectangle from the saved old background into the new undo buffer.
.proc sprh_rect_undo
        lda     sprh_rc_x1
        cmp     sprh_rc_x0
        bcs     @xok
        rts
@xok:
        bne     @xok2
        rts
@xok2:
        sec
        sbc     sprh_rc_x0
        sta     sprh_rc_cols
        lda     sprh_rc_y1
        cmp     sprh_rc_y0
        bcs     @yok
        rts
@yok:
        bne     @yok2
        rts
@yok2:
        sec
        sbc     sprh_rc_y0
        sta     sprh_rc_rows
        jsr     sprh_calc_off
        lda     #<sprh_oldundo
        clc
        adc     sprh_rc_off
        sta     sprh_src
        lda     #>sprh_oldundo
        adc     #0
        sta     sprh_src+1
        lda     sprh_oldw
        sta     sprh_rc_srcstride
        lda     sprh_rc_y0
        sec
        sbc     sprh_newy
        beq     @norows
        sta     sprh_rc_tmp
        lda     #0
        sta     sprh_rc_off2
@mul:
        lda     sprh_rc_off2
        clc
        adc     sprh_neww
        sta     sprh_rc_off2
        dec     sprh_rc_tmp
        bne     @mul
        jmp     @addx
@norows:
        lda     #0
        sta     sprh_rc_off2
@addx:
        lda     sprh_rc_x0
        sec
        sbc     sprh_newleft
        clc
        adc     sprh_rc_off2
        sta     sprh_rc_off2
        jsr     sprh_undo_ptr
        lda     sprh_undo
        clc
        adc     sprh_rc_off2
        sta     sprh_dst
        lda     sprh_undo+1
        adc     #0
        sta     sprh_dst+1
        lda     sprh_neww
        sta     sprh_rc_dststride
        jsr     sprh_copy_rect
        rts
.endproc

; sprh_rc_off = (sprh_rc_y0 - sprh_oldy) * sprh_oldw + (sprh_rc_x0 - sprh_oldleft)
.proc sprh_calc_off
        lda     sprh_rc_y0
        sec
        sbc     sprh_oldy
        beq     @norows
        sta     sprh_rc_tmp
        lda     #0
        sta     sprh_rc_off
@mul:
        lda     sprh_rc_off
        clc
        adc     sprh_oldw
        sta     sprh_rc_off
        dec     sprh_rc_tmp
        bne     @mul
        jmp     @addx
@norows:
        lda     #0
        sta     sprh_rc_off
@addx:
        lda     sprh_rc_x0
        sec
        sbc     sprh_oldleft
        clc
        adc     sprh_rc_off
        sta     sprh_rc_off
        rts
.endproc

; Copy sprh_rc_cols bytes x sprh_rc_rows rows from (sprh_rc_src) to
; (sprh_rc_dst), advancing by the given strides.
.proc sprh_copy_rect
        lda     sprh_rc_rows
        sta     sprh_rc_r
@row:
        ldy     #0
        lda     (sprh_src),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_rc_cols
        beq     @next
        lda     (sprh_src),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_rc_cols
        beq     @next
        lda     (sprh_src),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_rc_cols
        beq     @next
        lda     (sprh_src),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_rc_cols
        beq     @next
        lda     (sprh_src),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_rc_cols
        beq     @next
        lda     (sprh_src),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_rc_cols
        beq     @next
        lda     (sprh_src),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_rc_cols
        beq     @next
        lda     (sprh_src),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_rc_cols
        beq     @next
        lda     (sprh_src),y
        sta     (sprh_dst),y
@next:
        lda     sprh_src
        clc
        adc     sprh_rc_srcstride
        sta     sprh_src
        lda     sprh_src+1
        adc     #0
        sta     sprh_src+1
        lda     sprh_dst
        clc
        adc     sprh_rc_dststride
        sta     sprh_dst
        lda     sprh_dst+1
        adc     #0
        sta     sprh_dst+1
        dec     sprh_rc_r
        bne     @row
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
; sprh_setpos
;   in:  X = slot, A = x (pixel column), Y = y (pixel row)
;   out: A = 1 if the position is valid, 0 otherwise
; Sets the slot position directly.  Call between sprh_begin and sprh_end so
; the old image is erased; this does not repaint the screen itself.
; ---------------------------------------------------------------------------
.proc sprh_setpos
        sta     sprh_nx
        sty     sprh_ny

        lda     sprh_nx
        cmp     #SPRH_XMIN
        bcc     @bad

        ; x <= 234 - 6*w
        lda     sprh_w,x
        asl     a
        sta     sprh_tmp
        asl     a
        clc
        adc     sprh_tmp
        sta     sprh_tmp
        lda     #SPRH_XRIGHT
        sec
        sbc     sprh_tmp
        cmp     sprh_nx
        bcc     @bad

        lda     sprh_ny
        clc
        adc     sprh_h,x
        bcs     @bad            ; y wrapped past 255
        cmp     #SPRH_ROWS+1
        bcs     @bad

        lda     sprh_nx
        sta     sprh_x,x
        lda     sprh_ny
        sta     sprh_y,x
        lda     #1
        rts
@bad:
        lda     #0
        rts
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
; The horizontal test uses the pixel position and 6*w width; the vertical
; test uses rows.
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
        asl     a
        sta     sprh_tmp
        asl     a
        clc
        adc     sprh_tmp
        sta     sprh_aw
        lda     sprh_h,x
        sta     sprh_ah

        ldx     sprh_j
        lda     sprh_x,x
        sta     sprh_bx
        lda     sprh_y,x
        sta     sprh_by
        lda     sprh_w,x
        asl     a
        sta     sprh_tmp
        asl     a
        clc
        adc     sprh_tmp
        sta     sprh_bw
        lda     sprh_h,x
        sta     sprh_bh

        ; aend = ax + aw, bend = bx + bw (16-bit).
        lda     sprh_ax
        sta     sprh_aend
        lda     #0
        sta     sprh_aend+1
        lda     sprh_aw
        clc
        adc     sprh_aend
        sta     sprh_aend
        lda     sprh_aend+1
        adc     #0
        sta     sprh_aend+1

        lda     sprh_bx
        sta     sprh_bend
        lda     #0
        sta     sprh_bend+1
        lda     sprh_bw
        clc
        adc     sprh_bend
        sta     sprh_bend
        lda     sprh_bend+1
        adc     #0
        sta     sprh_bend+1

        lda     sprh_ax
        cmp     sprh_bend
        lda     #0
        sbc     sprh_bend+1
        bcs     @no
        lda     sprh_bx
        cmp     sprh_aend
        lda     #0
        sbc     sprh_aend+1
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

; X = slot -> sprh_undo = undo table + slot*72,
;              sprh_imgbase = image table + slot*56.
.proc sprh_undo_ptr
        txa
        asl     a
        sta     sprh_tmp        ; 2 * slot
        asl     a
        asl     a
        sta     sprh_p          ; 8 * slot
        lda     sprh_tmp
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a               ; 64 * slot, C = bit 8
        sta     sprh_tmp2       ; low byte of 64 * slot
        lda     #0
        rol     a
        sta     sprh_tmp        ; high byte of 64 * slot

        ; 72 * slot = 64 * slot + 8 * slot
        lda     sprh_tmp2
        clc
        adc     sprh_p
        sta     sprh_undo
        lda     sprh_tmp
        adc     #0
        sta     sprh_undo+1
        lda     sprh_undo
        clc
        adc     #<sprh_undo_tab
        sta     sprh_undo
        lda     sprh_undo+1
        adc     #>sprh_undo_tab
        sta     sprh_undo+1

        ; 56 * slot = 64 * slot - 8 * slot
        lda     sprh_tmp2
        sec
        sbc     sprh_p
        sta     sprh_imgbase
        lda     sprh_tmp
        sbc     #0
        sta     sprh_imgbase+1
        lda     sprh_imgbase
        clc
        adc     #<sprh_img_tab
        sta     sprh_imgbase
        lda     sprh_imgbase+1
        adc     #>sprh_img_tab
        sta     sprh_imgbase+1
        rts
.endproc

; A = pixel x -> sprh_col = x/6, sprh_phase = x%6.  Y is clobbered.
.proc sprh_div6
        ldy     #0
@loop:
        cmp     #6
        bcc     @done
        sbc     #6
        iny
        bne     @loop
@done:
        sta     sprh_phase
        sty     sprh_col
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

; A = bitmap byte index -> A = byte shifted right by sprh_phase pixels.
; Uses sprh_src, sprh_w, sprh_phase.  X and Y are clobbered.
; The phase is constant for a sprite, so each phase has its own unrolled
; shift instead of a counter loop; this is the hot path of the draw.
.proc sprh_shift_byte
        sta     sprh_tmp
        lda     #0
        sta     sprh_lo
        sta     sprh_hi
        ldy     sprh_tmp
        cpy     sprh_w
        bcs     @nocur
        lda     (sprh_src),y
        sta     sprh_hi          ; current source byte
@nocur:
        cpy     #0
        beq     @phase
        dey
        lda     (sprh_src),y
        sta     sprh_lo          ; previous source byte
@phase:
        lda     sprh_phase
        beq     sprh_shift0
        cmp     #1
        beq     sprh_shift1
        cmp     #2
        beq     sprh_shift2
        cmp     #3
        beq     sprh_shift3
        cmp     #4
        beq     sprh_shift4
        jmp     sprh_shift5

sprh_shift0:
        lda     sprh_hi
        and     #$3F
        rts

sprh_shift1:
        lda     sprh_hi
        asl     a
        and     #$3F
        sta     sprh_acc
        lda     sprh_lo
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        ora     sprh_acc
        and     #$3F
        rts

sprh_shift2:
        lda     sprh_hi
        asl     a
        asl     a
        and     #$3F
        sta     sprh_acc
        lda     sprh_lo
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        ora     sprh_acc
        and     #$3F
        rts

sprh_shift3:
        lda     sprh_hi
        asl     a
        asl     a
        asl     a
        and     #$3F
        sta     sprh_acc
        lda     sprh_lo
        lsr     a
        lsr     a
        lsr     a
        ora     sprh_acc
        and     #$3F
        rts

sprh_shift4:
        lda     sprh_hi
        asl     a
        asl     a
        asl     a
        asl     a
        and     #$3F
        sta     sprh_acc
        lda     sprh_lo
        lsr     a
        lsr     a
        ora     sprh_acc
        and     #$3F
        rts

sprh_shift5:
        lda     sprh_hi
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a
        and     #$3F
        sta     sprh_acc
        lda     sprh_lo
        lsr     a
        ora     sprh_acc
        and     #$3F
        rts

.endproc

; Erase slot X using its saved bytes.
.proc sprh_erase_one
        jsr     sprh_undo_ptr
        lda     sprh_x,x
        jsr     sprh_div6
        lda     sprh_w,x
        sta     sprh_cnt
        lda     sprh_phase
        beq     @nophase
        inc     sprh_cnt
@nophase:
        lda     #0
        sta     sprh_r
@row:
        lda     sprh_y,x
        clc
        adc     sprh_r
        jsr     sprh_rowbase
        lda     sprh_p
        clc
        adc     sprh_col
        sta     sprh_dst
        lda     sprh_p+1
        adc     #0
        sta     sprh_dst+1
        lda     sprh_dst
        sec
        sbc     #1
        sta     sprh_dst
        lda     sprh_dst+1
        sbc     #0
        sta     sprh_dst+1

        lda     sprh_cnt
        clc
        adc     #2
        sta     sprh_tmp2

        ldy     #0
@copy:
        lda     (sprh_undo),y
        sta     (sprh_dst),y
        iny
        cpy     sprh_tmp2
        bne     @copy

        lda     sprh_undo
        clc
        adc     sprh_tmp2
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
        lda     sprh_x,x
        jsr     sprh_div6
        lda     sprh_w,x
        sta     sprh_cnt
        lda     sprh_phase
        beq     @nophase
        inc     sprh_cnt
@nophase:
        lda     #0
        sta     sprh_r
@row:
        lda     sprh_y,x
        clc
        adc     sprh_r
        jsr     sprh_rowbase
        lda     sprh_p
        clc
        adc     sprh_col
        sta     sprh_dst
        lda     sprh_p+1
        adc     #0
        sta     sprh_dst+1

        ; Save pointer = data pointer - 1 (the ink attribute cell).
        lda     sprh_dst
        sec
        sbc     #1
        sta     sprh_p
        lda     sprh_dst+1
        sbc     #0
        sta     sprh_p+1

        lda     sprh_cnt
        clc
        adc     #2
        sta     sprh_tmp2

        ldy     #0
@save:
        lda     (sprh_p),y
        sta     (sprh_undo),y
        iny
        cpy     sprh_tmp2
        bne     @save

        lda     sprh_ink,x
        ldy     #0
        sta     (sprh_p),y

        ; Point sprh_p at this row's image cache.  sprh_imgbase advances
        ; by one 7-byte row per iteration.
        lda     sprh_imgbase
        sta     sprh_p
        lda     sprh_imgbase+1
        sta     sprh_p+1

        lda     sprh_cache
        bne     @pxcached

        lda     #0
        sta     sprh_i
@px:
        lda     sprh_i
        jsr     sprh_shift_byte
        ora     #$40
        ldy     sprh_i
        sta     (sprh_dst),y
        sta     (sprh_p),y
        inc     sprh_i
        lda     sprh_i
        cmp     sprh_cnt
        bne     @px
        jmp     @pxdone

        ; The destination check already shifted this row.
@pxcached:
        lda     sprh_r
        asl     a
        asl     a
        asl     a
        clc
        adc     #<sprh_rowmask
        sta     sprh_src
        lda     #>sprh_rowmask
        adc     #0
        sta     sprh_src+1

        lda     #0
        sta     sprh_i
@pxc:
        ldy     sprh_i
        lda     (sprh_src),y
        sta     (sprh_dst),y
        sta     (sprh_p),y
        inc     sprh_i
        lda     sprh_i
        cmp     sprh_cnt
        bne     @pxc
@pxdone:

        lda     sprh_bgink
        ldy     sprh_cnt
        sta     (sprh_dst),y

        lda     sprh_imgbase
        clc
        adc     #7
        sta     sprh_imgbase
        lda     sprh_imgbase+1
        adc     #0
        sta     sprh_imgbase+1

        lda     sprh_src
        clc
        adc     sprh_w,x
        sta     sprh_src
        lda     sprh_src+1
        adc     #0
        sta     sprh_src+1

        lda     sprh_undo
        clc
        adc     sprh_tmp2
        sta     sprh_undo
        lda     sprh_undo+1
        adc     #0
        sta     sprh_undo+1

        inc     sprh_r
        lda     sprh_r
        cmp     sprh_h,x
        beq     @done
        jmp     @row
@done:
        lda     #0
        sta     sprh_cache
        lda     sprh_flags,x
        ora     #SPRH_VIS
        sta     sprh_flags,x
        rts
.endproc

; Can slot X occupy pixel x = sprh_nx, row sprh_ny?  C=1 clear.
.proc sprh_check
        lda     sprh_nx
        cmp     #SPRH_XMIN
        bcs     @xok
        jmp     @fail
@xok:

        lda     sprh_w,x
        asl     a
        sta     sprh_tmp
        asl     a
        clc
        adc     sprh_tmp
        sta     sprh_tmp
        lda     #SPRH_XRIGHT
        sec
        sbc     sprh_tmp
        cmp     sprh_nx
        bcs     @xok2
        jmp     @fail
@xok2:

        lda     sprh_ny
        clc
        adc     sprh_h,x
        bcc     @nowrap
        jmp     @fail            ; y wrapped past 255
@nowrap:
        cmp     #SPRH_ROWS+1
        bcc     @yok
        jmp     @fail
@yok:

        lda     sprh_shape_lo,x
        sta     sprh_src
        lda     sprh_shape_hi,x
        sta     sprh_src+1

        lda     sprh_nx
        jsr     sprh_div6
        lda     sprh_w,x
        sta     sprh_cnt
        lda     sprh_phase
        beq     @nophase
        inc     sprh_cnt
@nophase:
        lda     #0
        sta     sprh_r
@row:
        lda     sprh_ny
        clc
        adc     sprh_r
        jsr     sprh_rowbase
        lda     sprh_p
        clc
        adc     sprh_col
        sta     sprh_dst
        lda     sprh_p+1
        adc     #0
        sta     sprh_dst+1

        lda     sprh_ny
        clc
        adc     sprh_r
        sta     sprh_ck_row

        ; Copy this screen row's old-image bytes and build the column mask
        ; that hides them.  Rows the old image did not cover have none.
        lda     sprh_check_old
        beq     @nomask
        lda     sprh_ck_row
        sec
        sbc     sprh_oldy
        bcc     @nooldrow
        cmp     sprh_h,x
        bcs     @nooldrow
        sta     sprh_tmp
        asl     a
        asl     a
        asl     a
        clc
        adc     sprh_tmp
        clc
        adc     #<sprh_oldrows
        sta     sprh_p
        lda     #>sprh_oldrows
        adc     #0
        sta     sprh_p+1
        ldy     #8
@copyold:
        lda     (sprh_p),y
        sta     sprh_oldmask,y
        dey
        bpl     @copyold
        jmp     @ckmask
@nooldrow:
        ldy     #8
        lda     #$FF
@fillold:
        sta     sprh_oldmask,y
        dey
        bpl     @fillold
@ckmask:
        lda     #0
        sta     sprh_i
@ckloop:
        lda     #$FF
        sta     sprh_tmp
        lda     sprh_col
        clc
        adc     sprh_i
        cmp     sprh_oldleft
        bcc     @ckstore
        cmp     sprh_oldright
        bcs     @ckstore
        sec
        sbc     sprh_oldleft
        tay
        lda     sprh_oldmask,y
        eor     #$FF
        sta     sprh_tmp
@ckstore:
        ldy     sprh_i
        lda     sprh_tmp
        sta     sprh_ckmask,y
        inc     sprh_i
        lda     sprh_i
        cmp     sprh_cnt
        bne     @ckloop
@nomask:

        ; Shift this row's bitmap bytes once for the whole row and keep
        ; them, so the draw can reuse them when it covers the same rows.
        lda     sprh_r
        asl     a
        asl     a
        asl     a
        clc
        adc     #<sprh_rowmask
        sta     sprh_undo
        lda     #>sprh_rowmask
        adc     #0
        sta     sprh_undo+1

        lda     #0
        sta     sprh_i
@newmask:
        lda     sprh_i
        jsr     sprh_shift_byte
        ora     #$40
        ldy     sprh_i
        sta     (sprh_undo),y
        inc     sprh_i
        lda     sprh_i
        cmp     sprh_cnt
        bne     @newmask

        ; The ink cell on the left and the restore cell on the right are
        ; overwritten by drawing, so a destination whose margins contain
        ; solid background would destroy it.  Treat those cells as solid.
        lda     sprh_dst
        sec
        sbc     #1
        sta     sprh_p
        lda     sprh_dst+1
        sbc     #0
        sta     sprh_p+1

        lda     sprh_col
        sec
        sbc     #1
        sta     sprh_ck_col
        ldy     #0
        lda     (sprh_p),y
        jsr     sprh_check_byte
        and     #$60
        beq     @lmok
        lda     (sprh_p),y
        jsr     sprh_check_byte
        and     #$3F
        beq     @lmok
        jmp     @fail
@lmok:
        lda     sprh_col
        clc
        adc     sprh_cnt
        sta     sprh_ck_col
        ldy     sprh_cnt
        lda     (sprh_dst),y
        jsr     sprh_check_byte
        and     #$60
        beq     @rmok
        lda     (sprh_dst),y
        jsr     sprh_check_byte
        and     #$3F
        beq     @rmok
        jmp     @fail
@rmok:

        ; Rows outside the old rectangle must see the screen unaltered, so
        ; sprh_p points at the neutral mask unless this row is inside it.
        lda     #<sprh_ffmask
        sta     sprh_p
        lda     #>sprh_ffmask
        sta     sprh_p+1
        lda     sprh_check_old
        beq     @rowmask
        lda     sprh_ck_row
        sec
        sbc     sprh_oldy
        bcc     @rowmask
        cmp     sprh_h,x
        bcs     @rowmask
        lda     #<sprh_ckmask
        sta     sprh_p
        lda     #>sprh_ckmask
        sta     sprh_p+1
@rowmask:

        lda     #0
        sta     sprh_i
@col:
        ldy     sprh_i
        lda     (sprh_dst),y
        and     (sprh_p),y
        and     #$60
        beq     @clear
        and     #$3F
        and     (sprh_undo),y
        bne     @fail
@clear:
        inc     sprh_i
        lda     sprh_i
        cmp     sprh_cnt
        bne     @col

        lda     sprh_src
        clc
        adc     sprh_w,x
        sta     sprh_src
        lda     sprh_src+1
        adc     #0
        sta     sprh_src+1

        inc     sprh_r
        lda     sprh_r
        cmp     sprh_h,x
        beq     @done
        jmp     @row
@done:
        sec
        rts
@fail:
        clc
        rts
.endproc

; A = screen byte at sprh_ck_col/sprh_ck_row.  When sprh_check_old is set,
; the sprite's own old ink is masked out of a coordinate inside the old
; rectangle, so a composite move does not block on its own image but still
; sees other sprites drawn over it.
.proc sprh_check_byte
        sta     sprh_ck_val
        lda     sprh_check_old
        beq     @done
        lda     sprh_ck_col
        cmp     sprh_oldleft
        bcc     @done
        cmp     sprh_oldright
        bcs     @done
        lda     sprh_ck_row
        cmp     sprh_oldy
        bcc     @done
        sec
        sbc     sprh_oldy
        cmp     sprh_h,x
        bcs     @done
        lda     sprh_ck_col
        sec
        sbc     sprh_oldleft
        tay
        lda     sprh_oldmask,y
        eor     #$FF
        and     sprh_ck_val
        sta     sprh_ck_val
@done:
        lda     sprh_ck_val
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
sprh_cnt:       .byte 0
sprh_flags_tmp: .byte 0
sprh_slot:      .byte 0
sprh_oldx:      .byte 0
sprh_oldy:      .byte 0
sprh_oldphase:  .byte 0
sprh_newx:      .byte 0
sprh_newy:      .byte 0
sprh_oldvis:    .byte 0
sprh_oldcol:    .byte 0
sprh_newcol:    .byte 0
sprh_oldcnt:    .byte 0
sprh_newcnt:    .byte 0
sprh_oldw:      .byte 0
sprh_neww:      .byte 0
sprh_oldleft:   .byte 0
sprh_newleft:   .byte 0
sprh_oldright:  .byte 0
sprh_newright:  .byte 0
sprh_rc_x0:     .byte 0
sprh_rc_y0:     .byte 0
sprh_rc_x1:     .byte 0
sprh_rc_y1:     .byte 0
sprh_rc_cols:   .byte 0
sprh_rc_rows:   .byte 0
sprh_rc_r:      .byte 0
sprh_rc_tmp:    .byte 0
sprh_rc_off:    .byte 0
sprh_rc_off2:   .byte 0
sprh_rc_srcstride: .byte 0
sprh_rc_dststride: .byte 0
sprh_check_old: .byte 0
sprh_ck_col:    .byte 0
sprh_ck_row:    .byte 0
sprh_ck_val:    .byte 0
sprh_oldmask:   .res 9
sprh_oldrows:   .res 72
sprh_rowmask:   .res 64
sprh_cache:     .byte 0
sprh_ckmask:    .res 9
sprh_ffmask:    .res 9, $FF
sprh_oldundo:   .res 72
sprh_imgbase:   .word 0
sprh_nx:        .byte 0
sprh_ny:        .byte 0
sprh_tmp:       .byte 0
sprh_tmp2:      .byte 0
sprh_phase:     .byte 0
sprh_col:       .byte 0
sprh_shcnt:     .byte 0
sprh_acc:       .byte 0
sprh_lo:        .byte 0
sprh_hi:        .byte 0
sprh_base:      .word 0

sprh_ax:        .byte 0
sprh_ay:        .byte 0
sprh_aw:        .byte 0
sprh_ah:        .byte 0
sprh_bx:        .byte 0
sprh_by:        .byte 0
sprh_bw:        .byte 0
sprh_bh:        .byte 0
sprh_aend:      .word 0
sprh_bend:      .word 0

.segment "SPRHTAB"
sprh_undo_tab:
        .res    576
sprh_img_tab:
        .res    448
