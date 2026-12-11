; ---------------------------------------------------------------------------
; Oric Sprite Library - demonstration program
;
; A 2x2-cell player ship moved with the cursor keys, three bouncing aliens
; in different colours, and colour-changing collision feedback.
;
; Builds to an autostarting machine-code tape:
;   CLOAD""   (Oricutron does this automatically with -t)
; ---------------------------------------------------------------------------

.include "sprlib.inc"

.import spr_init, spr_new, spr_begin, spr_end, spr_move
.import spr_touch, spr_colour, spr_glyph, spr_dx, spr_dy

.setcpu "6502"

; Demo zero page scratch (the library uses $F0-$F7).
d_ptr   = $20
d_p     = $22
d_q     = $24
d_dst   = $26
d_row   = $28
d_char  = $29
d_flags = $2A

PLR     = 0
EN1     = 1
EN2     = 2
EN3     = 3

.segment "STARTUP"

; ---------------------------------------------------------------------------
start:
        cld
        sei                     ; we poll the keyboard ourselves
        ldx     #$FF
        txs
        jsr     spr_init
        jsr     draw_ui
        jsr     key_init
        jsr     upload_glyphs
        jsr     create_sprites
        jsr     print_score
        jsr     spr_end         ; first draw

main:
        jsr     spr_begin
        jsr     read_keys
        dec     tick
        bne     no_update
        lda     #4
        sta     tick
        jsr     update_player
        jsr     update_enemies
no_update:
        jsr     check_hits
        jsr     spr_end
        jsr     delay
        jmp     main

; ---------------------------------------------------------------------------
; Sprite creation
; ---------------------------------------------------------------------------
.proc create_sprites
        ldx     #<def_player
        ldy     #>def_player
        jsr     spr_new
        ldx     #<def_enemy
        ldy     #>def_enemy
        jsr     spr_new
        ldx     #<def_enemy2
        ldy     #>def_enemy2
        jsr     spr_new
        ldx     #<def_enemy3
        ldy     #>def_enemy3
        jsr     spr_new
        rts
.endproc

; ---------------------------------------------------------------------------
; Keyboard: Oric row 4, columns 3 (up), 6 (down), 5 (left), 7 (right)
; ---------------------------------------------------------------------------
.proc key_init
        lda     #$FF
        sta     $0303           ; DDRA: PSG data bus / printer, all outputs
        lda     #$F7
        sta     $0302           ; DDRB: PB3 is the keyboard sense input
        lda     #$FF
        sta     $0300

        lda     #7              ; PSG reg 7: port A output, tones off
        jsr     psg_select
        lda     #$FF
        jsr     psg_write

        lda     #14             ; PSG reg 14: no keyboard column selected
        jsr     psg_select
        lda     #$FF
        jsr     psg_write
        rts
.endproc

.proc psg_select
        sta     $030F
        lda     #$EE            ; BDIR=1, BC1=1: latch register number
        sta     $030C
        lda     #$CC            ; inactive
        sta     $030C
        rts
.endproc

.proc psg_write
        sta     $030F
        lda     #$EC            ; BDIR=1, BC1=0: write register
        sta     $030C
        lda     #$CC
        sta     $030C
        rts
.endproc

; A = column mask (~(1<<column)); returns A=1 when pressed.
.proc scan_key
        pha
        lda     #14
        jsr     psg_select
        pla
        jsr     psg_write
        lda     #4
        sta     $0300           ; select keyboard row 4
        ldy     #20
@settle:
        dey
        bne     @settle
        lda     $0300
        and     #$08
        beq     @no
        lda     #1
        rts
@no:
        lda     #0
        rts
.endproc

; Bit 0 up, 1 down, 2 left, 3 right.
.proc read_keys
        lda     #0
        sta     keys

        lda     #$F7            ; column 3
        jsr     scan_key
        beq     @down
        lda     keys
        ora     #1
        sta     keys
@down:
        lda     #$BF            ; column 6
        jsr     scan_key
        beq     @left
        lda     keys
        ora     #2
        sta     keys
@left:
        lda     #$DF            ; column 5
        jsr     scan_key
        beq     @right
        lda     keys
        ora     #4
        sta     keys
@right:
        lda     #$7F            ; column 7
        jsr     scan_key
        beq     @done
        lda     keys
        ora     #8
        sta     keys
@done:
        rts
.endproc

; ---------------------------------------------------------------------------
; Movement
; ---------------------------------------------------------------------------
.proc update_player
        lda     #0
        sta     spr_dx
        sta     spr_dy

        lda     keys
        and     #4
        beq     @nr
        dec     spr_dx
@nr:
        lda     keys
        and     #8
        beq     @nl
        inc     spr_dx
@nl:
        lda     keys
        and     #1
        beq     @nd
        dec     spr_dy
@nd:
        lda     keys
        and     #2
        beq     @nu
        inc     spr_dy
@nu:
        ldx     #PLR
        jsr     spr_move
        rts
.endproc

.proc update_enemies
        ldx     #EN1
@loop:
        stx     en_slot
        lda     en_dx-1,x
        sta     spr_dx
        lda     en_dy-1,x
        sta     spr_dy
        jsr     spr_move
        sta     d_flags
        ldx     en_slot

        lda     d_flags
        and     #SPR_BLOCKX
        beq     @nx
        lda     en_dx-1,x
        eor     #$FF
        clc
        adc     #1
        sta     en_dx-1,x
@nx:
        lda     d_flags
        and     #SPR_BLOCKY
        beq     @ny
        lda     en_dy-1,x
        eor     #$FF
        clc
        adc     #1
        sta     en_dy-1,x
@ny:
        inx
        cpx     #EN3+1
        bne     @loop
        rts
.endproc

; ---------------------------------------------------------------------------
; Collision detection and colour change
; ---------------------------------------------------------------------------
.proc check_hits
        ldx     #0
@cool:
        lda     en_cool,x
        beq     @next
        dec     en_cool,x
@next:
        inx
        cpx     #3
        bne     @cool

        ldx     #EN1
@enemy:
        stx     en_slot
        ldy     en_slot
        ldx     #PLR
        jsr     spr_touch
        beq     @nexten
        ldx     en_slot
        lda     en_cool-1,x
        bne     @nexten

        lda     #20
        sta     en_cool-1,x
        inc     hits
        jsr     print_score
        ldx     en_slot

        ; Give the alien a new ink colour, skipping black.
        lda     en_ink-1,x
        clc
        adc     #1
        and     #7
        bne     @inkok
        lda     #1
@inkok:
        sta     en_ink-1,x
        ldx     en_slot
        jsr     spr_colour

        ; Bounce away so the hit is a single event.
        ldx     en_slot
        lda     en_dx-1,x
        eor     #$FF
        clc
        adc     #1
        sta     en_dx-1,x
        lda     en_dy-1,x
        eor     #$FF
        clc
        adc     #1
        sta     en_dy-1,x
@nexten:
        ldx     en_slot
        inx
        cpx     #EN3+1
        bne     @enemy
        rts
.endproc

; ---------------------------------------------------------------------------
; Screen helpers
; ---------------------------------------------------------------------------
; A = row -> d_dst = $BB80 + row*40
.proc row_addr
        sta     d_row
        lda     d_row
        sta     d_p
        lda     #0
        sta     d_p+1
        asl     d_p
        rol     d_p+1
        asl     d_p
        rol     d_p+1
        asl     d_p
        rol     d_p+1
        lda     d_p
        sta     d_q
        lda     d_p+1
        sta     d_q+1
        asl     d_p
        rol     d_p+1
        asl     d_p
        rol     d_p+1
        lda     d_p
        clc
        adc     d_q
        sta     d_dst
        lda     d_p+1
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

; X/Y = string, txt_row/txt_col/txt_ink set.
.proc print_at
        stx     d_ptr
        sty     d_ptr+1
        lda     txt_row
        jsr     row_addr

        ldy     #0
        lda     txt_ink
        sta     (d_dst),y       ; line colour attribute in column 0

        lda     txt_col
        clc
        adc     d_dst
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

; A = character, X = row -> fill all 40 columns.
.proc fill_row
        sta     d_char
        txa
        jsr     row_addr
        ldy     #0
@l:
        lda     d_char
        sta     (d_dst),y
        iny
        cpy     #40
        bne     @l
        rts
.endproc

; A = character, X = row -> fill columns 0 and 39.
.proc fill_col
        sta     d_char
        txa
        jsr     row_addr
        ldy     #0
        lda     d_char
        sta     (d_dst),y
        ldy     #39
        sta     (d_dst),y
        rts
.endproc

.proc print_score
        lda     hits
        ldx     #0
@tens:
        cmp     #10
        bcc     @units
        sbc     #10
        inx
        bne     @tens
@units:
        sta     d_char
        txa
        clc
        adc     #'0'
        sta     score_buf
        lda     d_char
        clc
        adc     #'0'
        sta     score_buf+1

        lda     #7
        sta     txt_ink
        lda     #2
        sta     txt_row
        lda     #6
        sta     txt_col
        ldx     #<score_buf
        ldy     #>score_buf
        jmp     print_at
.endproc

.proc draw_ui
        lda     #6
        sta     txt_ink
        lda     #0
        sta     txt_row
        lda     #2
        sta     txt_col
        ldx     #<s_title
        ldy     #>s_title
        jsr     print_at

        lda     #5
        sta     txt_ink
        lda     #1
        sta     txt_row
        lda     #1
        sta     txt_col
        ldx     #<s_help
        ldy     #>s_help
        jsr     print_at

        lda     #7
        sta     txt_ink
        lda     #2
        sta     txt_row
        lda     #1
        sta     txt_col
        ldx     #<s_hits
        ldy     #>s_hits
        jsr     print_at

        ; Border
        lda     #'#'
        ldx     #4
        jsr     fill_row
        lda     #'#'
        ldx     #27
        jsr     fill_row
        ldx     #5
@sides:
        lda     #'#'
        jsr     fill_col
        inx
        cpx     #27
        bne     @sides
        rts
.endproc

.proc upload_glyphs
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
; Sprite definitions
; ---------------------------------------------------------------------------
.segment "RODATA"

def_player:
        .byte 18, 20, 2, 2, 3
        .byte $60, $61, $62, $63
def_enemy:
        .byte  6,  6, 2, 2, 2
        .byte $64, $65, $66, $67
def_enemy2:
        .byte 32,  6, 2, 2, 6
        .byte $64, $65, $66, $67
def_enemy3:
        .byte 20, 12, 2, 2, 5
        .byte $64, $65, $66, $67

s_title:
        .byte "ORIC SPRITE LIBRARY", 0
s_help:
        .byte "ARROWS MOVE  HITS RECOLOUR", 0
s_hits:
        .byte "HITS ", 0
score_buf:
        .byte "00", 0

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

player_slot:    .byte 0
en_slot:        .byte 1
keys:           .byte 0
tick:           .byte 4
hits:           .byte 0
txt_row:        .byte 0
txt_col:        .byte 0
txt_ink:        .byte 7
en_dx:          .byte 1, $FF, 1
en_dy:          .byte 1,  1, $FF
en_ink:         .byte 2,  5, 6
en_cool:        .byte 0,  0, 0
