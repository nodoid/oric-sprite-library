; ---------------------------------------------------------------------------
; Oric Sprite Library - collection game example
;
; Loads a designer collection from $9C00, uses record 0 as the player and
; every other record as a collectible.  Move with the arrow keys; touching
; an item moves it to a new spot and adds to the score.  After every item
; has been touched once, the round resets without reloading the collection.
; Text collections show SCORE and stars on the top row; HIRES collections
; show the score on the left and the best score on the right.
;
; The release tape chains a BASIC loader, a sample collection and this code.
; ---------------------------------------------------------------------------

.include "sprlib.inc"
.include "sprhires.inc"

.import spr_init, spr_load, spr_setpos, spr_begin, spr_end, spr_move, spr_touch
.import spr_dx, spr_dy
.import sprh_init, sprh_load, sprh_setpos, sprh_begin, sprh_end, sprh_move
.import sprh_touch, sprh_dx, sprh_dy

.setcpu "6502"

.export g_count, g_mode, g_score, g_hits, g_hi, g_round
.export gframe_text, gframe_hires

COL     = $9C00

; Game scratch (libraries use $E8-$EF and $F0-$F7).
g_ptr       = $20
g_count     = $22
g_mode      = $23
g_idx       = $24
g_keys      = $25
g_hits      = $26
g_score     = $27
g_slot      = $28
g_tmp       = $29
g_hi        = $4B               ; best score this session
g_round     = $4C               ; round reset pending
g_base      = $4D               ; HUD number column
g_dx        = $2A               ; per-slot X direction, 8 bytes
g_dy        = $32               ; per-slot Y direction, 8 bytes
g_hp        = $42               ; HUD screen pointer
g_src       = $44               ; HUD font pointer
g_col       = $46               ; HUD digit column
g_d1        = $48               ; HUD digits: hundreds, tens, ones
g_d2        = $49
g_d3        = $4A

.segment "STARTUP"

start:
        cld
        sei
        ldx     #$FF
        txs
        jsr     key_init

        lda     COL
        cmp     #'S'
        bne     @bad
        lda     COL+1
        cmp     #'P'
        bne     @bad
        lda     COL+2
        cmp     #1
        bne     @bad
        lda     COL+4           ; need a player and at least one item
        cmp     #2
        bcc     @bad
        cmp     #7
        bcs     @bad
        sta     g_count
        lda     #0
        sta     g_hi
        sta     g_round
        lda     COL+3
        sta     g_mode
        cmp     #1
        beq     text
        cmp     #2
        beq     hires
@bad:
        jmp     no_game

; ---------------------------------------------------------------------------
; Text collection
; ---------------------------------------------------------------------------
text:
        jsr     spr_init
        jsr     load_text
        jsr     hud_text
gframe_text:
        jsr     spr_begin
        lda     g_round
        beq     @play
        jsr     new_round_text
@play:
        jsr     read_keys
        jsr     move_player_text
        jsr     move_items_text
        jsr     collect_text
        jsr     spr_end
        jsr     delay
        jmp     gframe_text

; ---------------------------------------------------------------------------
; HIRES collection
; ---------------------------------------------------------------------------
hires:
        jsr     sprh_init
        jsr     load_hires
        jsr     hud_hires
gframe_hires:
        jsr     sprh_begin
        lda     g_round
        beq     @play
        jsr     new_round_hires
@play:
        jsr     read_keys
        jsr     move_player_hires
        jsr     move_items_hires
        jsr     collect_hires
        jsr     sprh_end
        jsr     delay
        jmp     gframe_hires

; ---------------------------------------------------------------------------
; Record loading
; ---------------------------------------------------------------------------
.proc load_text
        lda     #<(COL+5)
        sta     g_ptr
        lda     #>(COL+5)
        sta     g_ptr+1
        lda     #0
        sta     g_idx
@load:
        lda     g_idx
        cmp     g_count
        bcs     @done
        ldx     g_ptr
        ldy     g_ptr+1
        jsr     spr_load
        cmp     #$FF
        beq     @done
        tax
        lda     #1
        sta     g_dx,x
        sta     g_dy,x

        lda     g_ptr
        clc
        adc     #149
        sta     g_ptr
        bcc     @nohi
        inc     g_ptr+1
@nohi:
        inc     g_idx
        jmp     @load
@done:
        lda     g_idx
        sta     g_count
        cmp     #2
        bcs     @ok
        jmp     no_game
@ok:
        sec
        sbc     #1
        sta     g_hits
        rts
.endproc

.proc load_hires
        lda     #<(COL+5)
        sta     g_ptr
        lda     #>(COL+5)
        sta     g_ptr+1
        lda     #0
        sta     g_idx
@load:
        lda     g_idx
        cmp     g_count
        bcs     @done
        ldx     g_ptr
        ldy     g_ptr+1
        jsr     sprh_load
        cmp     #$FF
        beq     @done
        tax
        lda     #1
        sta     g_dx,x
        sta     g_dy,x

        lda     g_ptr
        clc
        adc     #149
        sta     g_ptr
        bcc     @nohi
        inc     g_ptr+1
@nohi:
        inc     g_idx
        jmp     @load
@done:
        lda     g_idx
        sta     g_count
        cmp     #2
        bcs     @ok
        jmp     no_game
@ok:
        sec
        sbc     #1
        sta     g_hits
        rts
.endproc

; ---------------------------------------------------------------------------
; Player movement: arrow keys, one cell/pixel per frame
; ---------------------------------------------------------------------------
.proc move_player_text
        lda     #0
        sta     spr_dx
        sta     spr_dy
        lda     g_keys
        and     #4
        beq     @nr
        dec     spr_dx
@nr:
        lda     g_keys
        and     #8
        beq     @nl
        inc     spr_dx
@nl:
        lda     g_keys
        and     #1
        beq     @nd
        dec     spr_dy
@nd:
        lda     g_keys
        and     #2
        beq     @nu
        inc     spr_dy
@nu:
        ldx     #0
        jsr     spr_move
        rts
.endproc

.proc move_player_hires
        lda     #0
        sta     sprh_dx
        sta     sprh_dy
        lda     g_keys
        and     #4
        beq     @nr
        dec     sprh_dx
@nr:
        lda     g_keys
        and     #8
        beq     @nl
        inc     sprh_dx
@nl:
        lda     g_keys
        and     #1
        beq     @nd
        dec     sprh_dy
@nd:
        lda     g_keys
        and     #2
        beq     @nu
        inc     sprh_dy
@nu:
        ldx     #0
        jsr     sprh_move
        rts
.endproc

; ---------------------------------------------------------------------------
; Items bounce around
; ---------------------------------------------------------------------------
.proc move_items_text
        lda     #1
        sta     g_slot
@loop:
        lda     g_slot
        cmp     g_count
        bcs     @done
        ldx     g_slot
        lda     g_dx,x
        sta     spr_dx
        lda     g_dy,x
        sta     spr_dy
        jsr     spr_move
        sta     g_tmp
        and     #SPR_BLOCKX
        beq     @nox
        lda     g_dx,x
        eor     #$FF
        clc
        adc     #1
        sta     g_dx,x
@nox:
        lda     g_tmp
        and     #SPR_BLOCKY
        beq     @noy
        lda     g_dy,x
        eor     #$FF
        clc
        adc     #1
        sta     g_dy,x
@noy:
@next:
        inc     g_slot
        jmp     @loop
@done:
        rts
.endproc

.proc move_items_hires
        lda     #1
        sta     g_slot
@loop:
        lda     g_slot
        cmp     g_count
        bcs     @done
        ldx     g_slot
        lda     g_dx,x
        sta     sprh_dx
        lda     g_dy,x
        sta     sprh_dy
        jsr     sprh_move
        sta     g_tmp
        and     #SPRH_BLOCKX
        beq     @nox
        lda     g_dx,x
        eor     #$FF
        clc
        adc     #1
        sta     g_dx,x
@nox:
        lda     g_tmp
        and     #SPRH_BLOCKY
        beq     @noy
        lda     g_dy,x
        eor     #$FF
        clc
        adc     #1
        sta     g_dy,x
@noy:
@next:
        inc     g_slot
        jmp     @loop
@done:
        rts
.endproc

; ---------------------------------------------------------------------------
; Collection: player slot 0 against every live item slot
; ---------------------------------------------------------------------------
.proc collect_text
        lda     #1
        sta     g_slot
@loop:
        lda     g_slot
        cmp     g_count
        bcs     @done
        ldx     #0
        ldy     g_slot
        jsr     spr_touch
        beq     @next
        inc     g_score
        jsr     respawn_text
        dec     g_hits
        bne     @hud
        lda     #1
        sta     g_round
@hud:
        jsr     hud_text
@next:
        inc     g_slot
        jmp     @loop
@done:
        rts
.endproc

.proc collect_hires
        lda     #1
        sta     g_slot
@loop:
        lda     g_slot
        cmp     g_count
        bcs     @done
        ldx     #0
        ldy     g_slot
        jsr     sprh_touch
        beq     @next
        inc     g_score
        jsr     respawn_hires
        dec     g_hits
        bne     @hud
        lda     #1
        sta     g_round
@hud:
        jsr     hud_hires
@next:
        inc     g_slot
        jmp     @loop
@done:
        rts
.endproc

; ---------------------------------------------------------------------------
; Respawn one item at a spawn point; alternates with score parity.
; ---------------------------------------------------------------------------
.proc respawn_text
        lda     g_slot
        sec
        sbc     #1
        sta     g_tmp
        lda     g_score
        and     #1
        beq     @index
        lda     g_tmp
        clc
        adc     #3
        sta     g_tmp
@index:
        ldx     g_tmp
        cpx     #6
        bcc     @ok
        txa
        sec
        sbc     #6
        tax
@ok:
        lda     spawn_y,x
        tay
        lda     spawn_x,x
        ldx     g_slot
        jsr     spr_setpos
        rts
.endproc

.proc respawn_hires
        lda     g_slot
        sec
        sbc     #1
        sta     g_tmp
        lda     g_score
        and     #1
        beq     @index
        lda     g_tmp
        clc
        adc     #3
        sta     g_tmp
@index:
        ldx     g_tmp
        cpx     #6
        bcc     @ok
        txa
        sec
        sbc     #6
        tax
@ok:
        lda     spawn_hy,x
        tay
        lda     spawn_hx,x
        ldx     g_slot
        jsr     sprh_setpos
        rts
.endproc

; ---------------------------------------------------------------------------
; Round reset: bank the best score, zero the score and reposition everything
; with setpos (no collection reload).
; ---------------------------------------------------------------------------
.proc new_round_text
        lda     g_score
        cmp     g_hi
        bcc     @hi
        sta     g_hi
@hi:
        lda     #0
        sta     g_score
        sta     g_round
        lda     g_count
        sec
        sbc     #1
        sta     g_hits

        lda     COL+5
        ldy     COL+6
        ldx     #0
        jsr     spr_setpos

        lda     #1
        sta     g_slot
@items:
        lda     g_slot
        cmp     g_count
        bcs     @done
        sec
        sbc     #1
        tax
        lda     spawn_y,x
        tay
        lda     spawn_x,x
        ldx     g_slot
        jsr     spr_setpos
        inc     g_slot
        jmp     @items
@done:
        jsr     hud_text
        rts
.endproc

.proc new_round_hires
        lda     g_score
        cmp     g_hi
        bcc     @hi
        sta     g_hi
@hi:
        lda     #0
        sta     g_score
        sta     g_round
        lda     g_count
        sec
        sbc     #1
        sta     g_hits

        lda     COL+5
        ldy     COL+6
        ldx     #0
        jsr     sprh_setpos

        lda     #1
        sta     g_slot
@items:
        lda     g_slot
        cmp     g_count
        bcs     @done
        sec
        sbc     #1
        tax
        lda     spawn_hy,x
        tay
        lda     spawn_hx,x
        ldx     g_slot
        jsr     sprh_setpos
        inc     g_slot
        jmp     @items
@done:
        jsr     hud_hires
        rts
.endproc

; ---------------------------------------------------------------------------
; Text HUD: SCORE followed by one star per item (up to 20)
; ---------------------------------------------------------------------------
.proc hud_text
        lda     g_mode
        cmp     #1
        bne     @done
        lda     #7
        sta     SPR_SCREEN
        ldx     #0
@label:
        lda     hud_label,x
        beq     @stars
        sta     SPR_SCREEN+1,x
        inx
        bne     @label
@stars:
        ldy     #0
@write:
        cpy     g_score
        bcs     @clear
        lda     #'*'
        sta     SPR_SCREEN+7,y
        iny
        cpy     #20
        bcc     @write
@clear:
        lda     #' '
        sta     SPR_SCREEN+7,y
        iny
        cpy     #20
        bcc     @clear
@done:
        rts
hud_label:
        .byte   "SCORE ",0
.endproc

; ---------------------------------------------------------------------------
; HIRES HUD: score at columns 0-2, best score at columns 4-6
; ---------------------------------------------------------------------------
.proc hud_hires
        lda     g_mode
        cmp     #2
        bne     @done

        ; Clear seven 6-pixel columns over eight rows.
        lda     #<$A000
        sta     g_hp
        lda     #>$A000
        sta     g_hp+1
        ldx     #8
@clear:
        ldy     #0
        lda     #$40
@clrcol:
        sta     (g_hp),y
        iny
        cpy     #7
        bne     @clrcol
        lda     g_hp
        clc
        adc     #40
        sta     g_hp
        bcc     @nohi
        inc     g_hp+1
@nohi:
        dex
        bne     @clear

        lda     g_score
        ldx     #0
        jsr     draw_number
        lda     g_hi
        ldx     #4
        jsr     draw_number
@done:
        rts
.endproc

; A = value, X = starting byte column
.proc draw_number
        stx     g_base
        ldx     #0
@hundreds:
        cmp     #100
        bcc     @h_done
        sbc     #100
        inx
        jmp     @hundreds
@h_done:
        stx     g_d1
        ldx     #0
@tens:
        cmp     #10
        bcc     @t_done
        sbc     #10
        inx
        jmp     @tens
@t_done:
        stx     g_d2
        sta     g_d3

        lda     g_d1
        ldx     g_base
        jsr     draw_digit
        lda     g_d2
        ldx     g_base
        inx
        jsr     draw_digit
        lda     g_d3
        ldx     g_base
        inx
        inx
        jsr     draw_digit
        rts
.endproc

; A = digit 0..9, X = byte column
.proc draw_digit
        stx     g_col
        asl     a
        asl     a
        asl     a
        clc
        adc     #<hud_font
        sta     g_src
        lda     #>hud_font
        adc     #0
        sta     g_src+1

        lda     #<$A000
        clc
        adc     g_col
        sta     g_hp
        lda     #>$A000
        adc     #0
        sta     g_hp+1

        ldy     #0
@rows:
        lda     (g_src),y
        ora     #$40
        ldx     #0
        sta     (g_hp,x)
        lda     g_hp
        clc
        adc     #40
        sta     g_hp
        bcc     @nohi
        inc     g_hp+1
@nohi:
        iny
        cpy     #8
        bne     @rows
        rts
.endproc

.segment "RODATA"
hud_font:
        .byte $0E, $11, $13, $15, $19, $11, $0E, $00 ; 0
        .byte $04, $06, $04, $04, $04, $04, $0E, $00 ; 1
        .byte $0E, $11, $01, $02, $04, $08, $1F, $00 ; 2
        .byte $1F, $01, $02, $04, $02, $01, $1F, $00 ; 3
        .byte $02, $06, $0A, $12, $1F, $02, $02, $00 ; 4
        .byte $1F, $01, $0F, $10, $10, $11, $0E, $00 ; 5
        .byte $0E, $01, $01, $0F, $11, $11, $0E, $00 ; 6
        .byte $1F, $10, $02, $04, $08, $08, $08, $00 ; 7
        .byte $0E, $11, $11, $0E, $11, $11, $0E, $00 ; 8
        .byte $0E, $11, $11, $1E, $10, $08, $06, $00 ; 9

spawn_x:
        .byte 2, 35, 5, 30, 18, 8
spawn_y:
        .byte 3, 3, 20, 22, 8, 15
spawn_hx:
        .byte 12, 200, 30, 180, 100, 60
spawn_hy:
        .byte 20, 20, 100, 120, 60, 160

; ---------------------------------------------------------------------------
; Keyboard: Oric row 4, columns 3 (up), 6 (down), 5 (left), 7 (right)
; ---------------------------------------------------------------------------
.proc key_init
        lda     #$FF
        sta     $0303
        lda     #$F7
        sta     $0302
        lda     #$FF
        sta     $0300

        lda     #7
        jsr     psg_select
        lda     #$FF
        jsr     psg_write

        lda     #14
        jsr     psg_select
        lda     #$FF
        jsr     psg_write
        rts
.endproc

.proc psg_select
        sta     $030F
        lda     #$EE
        sta     $030C
        lda     #$CC
        sta     $030C
        rts
.endproc

.proc psg_write
        sta     $030F
        lda     #$EC
        sta     $030C
        lda     #$CC
        sta     $030C
        rts
.endproc

.proc scan_key
        pha
        lda     #14
        jsr     psg_select
        pla
        jsr     psg_write
        lda     #4
        sta     $0300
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

; Bits: 1 up, 2 down, 4 left, 8 right.
.proc read_keys
        lda     #0
        sta     g_keys

        lda     #$F7
        jsr     scan_key
        beq     @down
        lda     g_keys
        ora     #1
        sta     g_keys
@down:
        lda     #$BF
        jsr     scan_key
        beq     @left
        lda     g_keys
        ora     #2
        sta     g_keys
@left:
        lda     #$DF
        jsr     scan_key
        beq     @right
        lda     g_keys
        ora     #4
        sta     g_keys
@right:
        lda     #$7F
        jsr     scan_key
        beq     @done
        lda     g_keys
        ora     #8
        sta     g_keys
@done:
        rts
.endproc

; ---------------------------------------------------------------------------
; No usable collection
; ---------------------------------------------------------------------------
.proc no_game
        lda     #SPRH_TEXTMODE
        sta     SPRH_MODE
        jsr     spr_init
        lda     #7
        sta     SPR_SCREEN
        ldx     #0
@msg:
        lda     msg,x
        beq     @hang
        sta     SPR_SCREEN+1,x
        inx
        bne     @msg
@hang:
        jmp     @hang
msg:
        .byte   "NEED 2+ SPRITES AT $9C00",0
.endproc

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
