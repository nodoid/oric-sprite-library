; ---------------------------------------------------------------------------
; Oric Sprite Library - text/HIRES mode-switch demonstration
;
; Alternates between the text backend and the HIRES backend on one tape.
; Each mode animates two sprites and draws its own border.  The HIRES
; sprite moves one pixel at a time, so its bitmap is shifted on the fly.
;
; The text character set lives inside the HIRES screen area, so it is
; uploaded again every time the demo returns to text mode.
; ---------------------------------------------------------------------------

.include "sprlib.inc"
.include "sprhires.inc"

.import spr_init, spr_new, spr_begin, spr_end, spr_move, spr_glyph
.import spr_dx, spr_dy
.import sprh_init, sprh_new, sprh_begin, sprh_end, sprh_move
.import sprh_dx, sprh_dy

.export mode

.setcpu "6502"

; Demo zero page scratch (libraries use $E8-$EF and $F0-$F7).
d_ptr   = $20
d_dst   = $22
d_q     = $24
d_row   = $26
h_x     = $27
h_y     = $28
h_w     = $29
h_h     = $2A
h_val   = $2B
d_char  = $2C
d_ink   = $2D

MODE_TEXT = 0
MODE_HIRES = 1

.segment "STARTUP"

start:
        cld
        sei
        ldx     #$FF
        txs

        lda     #MODE_TEXT
        sta     mode
        lda     #120
        sta     count
        jsr     save_charset
        jsr     enter_text

main:
        lda     mode
        beq     text_step
        jsr     hires_frame_run
        jmp     tick

text_step:
        jsr     text_frame

tick:
        dec     count
        bne     main
        lda     #120
        sta     count
        lda     mode
        eor     #1
        sta     mode
        beq     @to_text
        jsr     enter_hires
        jmp     main
@to_text:
        jsr     enter_text
        jmp     main

; ---------------------------------------------------------------------------
; Text mode
; ---------------------------------------------------------------------------
.proc enter_text
        lda     #SPRH_TEXTMODE
        sta     SPRH_MODE
        jsr     restore_charset
        jsr     spr_init
        jsr     upload_text_glyphs
        jsr     draw_text_ui
        jsr     create_text_sprites
        jsr     spr_end

        lda     #1
        sta     t_dx
        sta     t_dy
        lda     #$FF
        sta     t_dx+1
        sta     t_dy+1
        rts
.endproc

.proc text_frame
        jsr     spr_begin
        ldx     #0
        jsr     text_bounce
        ldx     #1
        jsr     text_bounce
        jsr     spr_end
        jmp     delay
.endproc

; X = slot; bounce against the text-screen bounds and top/bottom border.
.proc text_bounce
        lda     t_dx,x
        sta     spr_dx
        lda     t_dy,x
        sta     spr_dy
        jsr     spr_move
        sta     d_char
        and     #SPR_BLOCKX
        beq     @ny
        lda     t_dx,x
        eor     #$FF
        clc
        adc     #1
        sta     t_dx,x
@ny:
        lda     d_char
        and     #SPR_BLOCKY
        beq     @done
        lda     t_dy,x
        eor     #$FF
        clc
        adc     #1
        sta     t_dy,x
@done:
        rts
.endproc

.proc create_text_sprites
        ldx     #<def_tplayer
        ldy     #>def_tplayer
        jsr     spr_new
        ldx     #<def_talien
        ldy     #>def_talien
        jsr     spr_new
        rts
.endproc

.proc upload_text_glyphs
.macro LOADGLYPH code, addr
        lda     #code
        ldx     #<addr
        ldy     #>addr
        jsr     spr_glyph
.endmacro
        LOADGLYPH $60, g_ship0
        LOADGLYPH $61, g_ship1
        LOADGLYPH $62, g_ship2
        LOADGLYPH $63, g_ship3
        LOADGLYPH $64, g_alien0
        LOADGLYPH $65, g_alien1
        LOADGLYPH $66, g_alien2
        LOADGLYPH $67, g_alien3
        rts
.endproc

; ---------------------------------------------------------------------------
; HIRES mode
; ---------------------------------------------------------------------------
.proc enter_hires
        jsr     sprh_init
        jsr     draw_hires_walls
        jsr     create_hires_sprites
        jsr     sprh_end

        lda     #1
        sta     h_dx
        sta     h_dy
        lda     #$FF
        sta     h_dx+1
        sta     h_dy+1
        rts
.endproc

.proc hires_frame_run
        jsr     sprh_begin
        ldx     #0
        jsr     hires_bounce
        ldx     #1
        jsr     hires_bounce
        jsr     sprh_end
        jmp     delay
.endproc

; X = slot; bounce against the HIRES border.
.proc hires_bounce
        lda     h_dx,x
        sta     sprh_dx
        lda     h_dy,x
        sta     sprh_dy
        jsr     sprh_move
        sta     d_char
        and     #SPRH_BLOCKX
        beq     @ny
        lda     h_dx,x
        eor     #$FF
        clc
        adc     #1
        sta     h_dx,x
@ny:
        lda     d_char
        and     #SPRH_BLOCKY
        beq     @done
        lda     h_dy,x
        eor     #$FF
        clc
        adc     #1
        sta     h_dy,x
@done:
        rts
.endproc

.proc create_hires_sprites
        ldx     #<def_hplayer
        ldy     #>def_hplayer
        jsr     sprh_new
        ldx     #<def_halien
        ldy     #>def_halien
        jsr     sprh_new
        rts
.endproc

.proc draw_hires_walls
        ; Top: x=0, y=4, 40x4
        lda     #0
        sta     h_x
        lda     #4
        sta     h_y
        lda     #40
        sta     h_w
        lda     #4
        sta     h_h
        lda     #$7F
        sta     h_val
        jsr     fill_rect

        ; Bottom: x=0, y=192, 40x4
        lda     #0
        sta     h_x
        lda     #192
        sta     h_y
        lda     #40
        sta     h_w
        lda     #4
        sta     h_h
        lda     #$7F
        sta     h_val
        jsr     fill_rect

        ; Left: x=0, y=4, 2x192
        lda     #0
        sta     h_x
        lda     #4
        sta     h_y
        lda     #2
        sta     h_w
        lda     #192
        sta     h_h
        lda     #$7F
        sta     h_val
        jsr     fill_rect

        ; Right: x=38, y=4, 2x192
        lda     #38
        sta     h_x
        lda     #4
        sta     h_y
        lda     #2
        sta     h_w
        lda     #192
        sta     h_h
        lda     #$7F
        sta     h_val
        jmp     fill_rect
.endproc

; ---------------------------------------------------------------------------
; Charset save/restore.  The HIRES screen covers $B400-$BF3F, including
; the text font, so keep a copy outside the bitmap and put it back before
; returning to text mode.
; ---------------------------------------------------------------------------
.proc save_charset
        lda     #$00
        sta     d_ptr
        lda     #$B4
        sta     d_ptr+1
        lda     #<charsave
        sta     d_dst
        lda     #>charsave
        sta     d_dst+1
        ldx     #3
@page:
        ldy     #0
@copy:
        lda     (d_ptr),y
        sta     (d_dst),y
        iny
        bne     @copy
        inc     d_ptr+1
        inc     d_dst+1
        dex
        bne     @page
        rts
.endproc

.proc restore_charset
        lda     #<charsave
        sta     d_ptr
        lda     #>charsave
        sta     d_ptr+1
        lda     #$00
        sta     d_dst
        lda     #$B4
        sta     d_dst+1
        ldx     #3
@page:
        ldy     #0
@copy:
        lda     (d_ptr),y
        sta     (d_dst),y
        iny
        bne     @copy
        inc     d_ptr+1
        inc     d_dst+1
        dex
        bne     @page
        rts
.endproc

; ---------------------------------------------------------------------------
; Text-screen helpers
; ---------------------------------------------------------------------------
; A = row -> d_dst = $BB80 + row*40
.proc row_addr
        sta     d_row
        lda     d_row
        sta     d_ptr
        lda     #0
        sta     d_ptr+1
        asl     d_ptr
        rol     d_ptr+1
        asl     d_ptr
        rol     d_ptr+1
        asl     d_ptr
        rol     d_ptr+1
        lda     d_ptr
        sta     d_q
        lda     d_ptr+1
        sta     d_q+1
        asl     d_ptr
        rol     d_ptr+1
        asl     d_ptr
        rol     d_ptr+1
        lda     d_ptr
        clc
        adc     d_q
        sta     d_dst
        lda     d_ptr+1
        adc     d_q+1
        sta     d_dst+1
        lda     d_dst
        clc
        adc     #$80
        sta     d_dst
        lda     d_dst+1
        adc     #$BB
        sta     d_dst+1
        rts
.endproc

; A = row, X/Y = string, d_ink = ink.  Writes ink at column 0 and the
; string from column 1.
.proc print_line
        jsr     row_addr
        stx     d_ptr
        sty     d_ptr+1
        ldy     #0
        lda     d_ink
        sta     (d_dst),y
        lda     d_dst
        clc
        adc     #1
        sta     d_dst
        lda     d_dst+1
        adc     #0
        sta     d_dst+1
        ldy     #0
@copy:
        lda     (d_ptr),y
        beq     @done
        sta     (d_dst),y
        iny
        bne     @copy
@done:
        rts
.endproc

; A = character, X = row; fill 40 columns.
.proc fill_text_row
        sta     d_char
        txa
        jsr     row_addr
        ldy     #0
        lda     d_char
@loop:
        sta     (d_dst),y
        iny
        cpy     #40
        bne     @loop
        rts
.endproc

.proc draw_text_ui
        lda     #6
        sta     d_ink
        lda     #0
        ldx     #<s_title
        ldy     #>s_title
        jsr     print_line

        lda     #5
        sta     d_ink
        lda     #1
        ldx     #<s_help
        ldy     #>s_help
        jsr     print_line

        lda     #'#'
        ldx     #4
        jsr     fill_text_row
        lda     #'#'
        ldx     #27
        jsr     fill_text_row
        rts
.endproc

; ---------------------------------------------------------------------------
; HIRES rectangle fill: x=h_x, y=h_y, w=h_w bytes, h=h_h rows.
; ---------------------------------------------------------------------------
.proc fill_rect
        lda     h_y
        sta     d_ptr
        lda     #0
        sta     d_ptr+1
        asl     d_ptr
        rol     d_ptr+1
        asl     d_ptr
        rol     d_ptr+1
        asl     d_ptr
        rol     d_ptr+1         ; y * 8
        lda     d_ptr
        sta     d_q
        lda     d_ptr+1
        sta     d_q+1
        asl     d_ptr
        rol     d_ptr+1
        asl     d_ptr
        rol     d_ptr+1         ; y * 32
        lda     d_ptr
        clc
        adc     d_q
        sta     d_ptr
        lda     d_ptr+1
        adc     d_q+1
        sta     d_ptr+1         ; y * 40

        lda     d_ptr
        clc
        adc     #<SPRH_SCREEN
        sta     d_dst
        lda     d_ptr+1
        adc     #>SPRH_SCREEN
        sta     d_dst+1

        lda     d_dst
        clc
        adc     h_x
        sta     d_dst
        lda     d_dst+1
        adc     #0
        sta     d_dst+1

@row:
        ldx     h_w
        ldy     #0
        lda     h_val
@col:
        sta     (d_dst),y
        iny
        dex
        bne     @col

        lda     d_dst
        clc
        adc     #SPRH_COLS
        sta     d_dst
        lda     d_dst+1
        adc     #0
        sta     d_dst+1
        dec     h_h
        bne     @row
        rts
.endproc

; ---------------------------------------------------------------------------
; Timing
; ---------------------------------------------------------------------------
.proc delay
        ldx     #20
@outer:
        ldy     #0
@inner:
        dey
        bne     @inner
        dex
        bne     @outer
        rts
.endproc

; ---------------------------------------------------------------------------
; Sprite definitions and bitmaps
; ---------------------------------------------------------------------------
.segment "RODATA"

def_tplayer:
        .byte 18, 10, 2, 2, 3
        .byte $60, $61
        .byte $62, $63
def_talien:
        .byte  8, 18, 2, 2, 2
        .byte $64, $65
        .byte $66, $67

def_hplayer:
        .byte 108, 60, 3, 5, 6
        .byte $00, $07, $00
        .byte $00, $1F, $00
        .byte $3F, $3F, $3F
        .byte $0F, $3F, $0F
        .byte $03, $0F, $03
def_halien:
        .byte 150, 120, 2, 3, 5
        .byte $0F, $3C
        .byte $3F, $3F
        .byte $33, $33

s_title:
        .byte "TEXT MODE", 0
s_help:
        .byte "AUTO SWITCH TO HIRES", 0

g_ship0:
        .byte $02, $06, $0E, $1F, $3F, $1F, $0E, $08
g_ship1:
        .byte $20, $30, $38, $3E, $3F, $3E, $38, $10
g_ship2:
        .byte $0C, $0C, $0C, $0C, $0C, $12, $21, $00
g_ship3:
        .byte $0C, $0C, $0C, $0C, $0C, $12, $21, $00

g_alien0:
        .byte $08, $04, $0C, $1F, $36, $2A, $08, $14
g_alien1:
        .byte $04, $08, $0C, $3E, $1B, $15, $08, $0A
g_alien2:
        .byte $08, $08, $14, $22, $00, $08, $10, $00
g_alien3:
        .byte $04, $04, $0A, $11, $00, $04, $02, $00

.segment "DATA"

mode:           .byte MODE_TEXT
count:          .byte 120
t_dx:           .byte 1, $FF
t_dy:           .byte 1, 1
h_dx:           .byte 1, $FF
h_dy:           .byte 1, 1
charsave:       .res 768
