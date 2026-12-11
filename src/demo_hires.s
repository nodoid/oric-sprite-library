; ---------------------------------------------------------------------------
; Oric Sprite Library - HIRES demonstration program
;
; A 3-byte by 5-row pixel ship moved with the cursor keys, three bouncing
; aliens, a solid HIRES border for background collision, and colour
; feedback when the ship touches an alien.
;
; Builds to an autostarting machine-code tape for Oric-1/Atmos, and to a
; raw binary for Telestrat/Stratos.
; ---------------------------------------------------------------------------

.include "sprhires.inc"

.import sprh_init, sprh_new, sprh_begin, sprh_end, sprh_move
.import sprh_touch, sprh_colour, sprh_dx, sprh_dy

.setcpu "6502"

; Exposed for the automated test harness (and for curious callers).
.export hits

; Demo zero page scratch (the HIRES library uses $E8-$EF).
h_ptr   = $20
h_q     = $22
h_dst   = $24
h_x     = $26
h_y     = $27
h_w     = $28
h_h     = $29
h_val   = $2A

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
        jsr     sprh_init
        jsr     draw_walls
        jsr     key_init
        jsr     create_sprites
        jsr     sprh_end        ; first draw

main:
        jsr     sprh_begin
        jsr     read_keys
        dec     tick
        bne     no_update
        lda     #3
        sta     tick
        jsr     update_player
        jsr     update_enemies
no_update:
        jsr     check_hits
        jsr     sprh_end
        jsr     delay
        jmp     main

; ---------------------------------------------------------------------------
; Sprite creation
; ---------------------------------------------------------------------------
.proc create_sprites
        ldx     #<def_player
        ldy     #>def_player
        jsr     sprh_new
        ldx     #<def_enemy
        ldy     #>def_enemy
        jsr     sprh_new
        ldx     #<def_enemy2
        ldy     #>def_enemy2
        jsr     sprh_new
        ldx     #<def_enemy3
        ldy     #>def_enemy3
        jsr     sprh_new
        rts
.endproc

; ---------------------------------------------------------------------------
; HIRES background: a solid border around the play area.
; ---------------------------------------------------------------------------
.proc draw_walls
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
        jsr     fill_rect
        rts
.endproc

; x=h_x, y=h_y, w=h_w, h=h_h, fill byte=h_val.
.proc fill_rect
        lda     h_y
        sta     h_ptr
        lda     #0
        sta     h_ptr+1
        asl     h_ptr
        rol     h_ptr+1
        asl     h_ptr
        rol     h_ptr+1
        asl     h_ptr
        rol     h_ptr+1         ; y * 8
        lda     h_ptr
        sta     h_q
        lda     h_ptr+1
        sta     h_q+1
        asl     h_ptr
        rol     h_ptr+1
        asl     h_ptr
        rol     h_ptr+1         ; y * 32
        lda     h_ptr
        clc
        adc     h_q
        sta     h_ptr
        lda     h_ptr+1
        adc     h_q+1
        sta     h_ptr+1         ; y * 40

        lda     h_ptr
        clc
        adc     #<SPRH_SCREEN
        sta     h_dst
        lda     h_ptr+1
        adc     #>SPRH_SCREEN
        sta     h_dst+1

        lda     h_dst
        clc
        adc     h_x
        sta     h_dst
        lda     h_dst+1
        adc     #0
        sta     h_dst+1

@row:
        ldx     h_w
        ldy     #0
        lda     h_val
@col:
        sta     (h_dst),y
        iny
        dex
        bne     @col

        lda     h_dst
        clc
        adc     #SPRH_COLS
        sta     h_dst
        lda     h_dst+1
        adc     #0
        sta     h_dst+1
        dec     h_h
        bne     @row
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
        sta     sprh_dx
        sta     sprh_dy

        lda     keys
        and     #4
        beq     @nr
        lda     #$FE            ; two pixels left
        sta     sprh_dx
@nr:
        lda     keys
        and     #8
        beq     @nl
        lda     #2              ; two pixels right
        sta     sprh_dx
@nl:
        lda     keys
        and     #1
        beq     @nd
        dec     sprh_dy
@nd:
        lda     keys
        and     #2
        beq     @nu
        inc     sprh_dy
@nu:
        ldx     #PLR
        jsr     sprh_move
        rts
.endproc

.proc update_enemies
        ldx     #EN1
@loop:
        stx     en_slot
        lda     en_dx-1,x
        sta     sprh_dx
        lda     en_dy-1,x
        sta     sprh_dy
        jsr     sprh_move
        sta     h_flags
        ldx     en_slot

        lda     h_flags
        and     #SPRH_BLOCKX
        beq     @nx
        lda     en_dx-1,x
        eor     #$FF
        clc
        adc     #1
        sta     en_dx-1,x
@nx:
        lda     h_flags
        and     #SPRH_BLOCKY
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
        jsr     sprh_touch
        beq     @nexten
        ldx     en_slot
        lda     en_cool-1,x
        bne     @nexten

        lda     #20
        sta     en_cool-1,x
        inc     hits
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
        jsr     sprh_colour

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

def_player:
        .byte 108, 150, 3, 5, 6
        .byte $00, $07, $00
        .byte $00, $1F, $00
        .byte $3F, $3F, $3F
        .byte $0F, $3F, $0F
        .byte $03, $0F, $03
def_enemy:
        .byte 180, 150, 2, 3, 2
        .byte $0F, $3C
        .byte $3F, $3F
        .byte $33, $33
def_enemy2:
        .byte  36,  40, 2, 3, 5
        .byte $0F, $3C
        .byte $3F, $3F
        .byte $33, $33
def_enemy3:
        .byte 108,  90, 3, 3, 3
        .byte $0C, $3F, $30
        .byte $3F, $3F, $3F
        .byte $30, $3F, $0C

.segment "DATA"

en_slot:        .byte 1
keys:           .byte 0
tick:           .byte 3
hits:           .byte 0
h_flags:        .byte 0
en_dx:          .byte $FE, 3, 2
en_dy:          .byte 0, 1, $FF
en_ink:         .byte 2, 5, 3
en_cool:        .byte 0, 0, 0
