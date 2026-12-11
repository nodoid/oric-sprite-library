; ---------------------------------------------------------------------------
; Oric Sprite Library - editor import demo
;
; Expects a sprite-editor collection at $9C00, loaded with CLOAD.  The
; collection header chooses the backend; every record is registered with
; spr_load (text) or sprh_load (HIRES), then all sprites bounce around the
; screen.  A missing or invalid collection shows a message in text mode.
;
; The release tape holds a two-sprite/sample collection followed by this
; code, so CLOAD"" twice runs the whole demonstration.
; ---------------------------------------------------------------------------

.include "sprlib.inc"
.include "sprhires.inc"

.import spr_init, spr_load, spr_begin, spr_end, spr_move
.import spr_dx, spr_dy
.import sprh_init, sprh_load, sprh_begin, sprh_end, sprh_move
.import sprh_dx, sprh_dy

.setcpu "6502"

; Exposed for the automated test harness.
.export i_count, i_mode, frame_text, frame_hires

COL     = $9C00                 ; collection start (editor save address)

; Demo scratch (the libraries use $E8-$EF and $F0-$F7).
i_ptr   = $20                   ; current record pointer
i_count = $22                   ; number of records
i_mode  = $23                   ; collection mode
i_idx   = $24                   ; record index
i_tmp   = $25
i_dx    = $26                   ; per-slot X direction, 8 bytes
i_dy    = $2E                   ; per-slot Y direction, 8 bytes

.segment "STARTUP"

start:
        cld
        sei                     ; no interrupts needed
        ldx     #$FF
        txs

        lda     COL             ; "SP" magic
        cmp     #'S'
        bne     @bad
        lda     COL+1
        cmp     #'P'
        bne     @bad
        lda     COL+2           ; version 1
        cmp     #1
        bne     @bad

        lda     COL+4           ; record count 1..6
        beq     @bad
        cmp     #7
        bcs     @bad
        sta     i_count

        lda     COL+3           ; 1 = text, 2 = HIRES
        sta     i_mode
        cmp     #1
        beq     text
        cmp     #2
        beq     hires
@bad:
        jmp     no_file

; ---------------------------------------------------------------------------
; Text collection
; ---------------------------------------------------------------------------
text:
        jsr     spr_init

        lda     #<(COL+5)
        sta     i_ptr
        lda     #>(COL+5)
        sta     i_ptr+1
        lda     #0
        sta     i_idx
@load:
        lda     i_idx
        cmp     i_count
        bcs     @done
        ldx     i_ptr
        ldy     i_ptr+1
        jsr     spr_load
        cmp     #$FF
        beq     @done
        tax                     ; A = slot
        lda     #1
        sta     i_dx,x
        sta     i_dy,x

        lda     i_ptr
        clc
        adc     #149            ; next record
        sta     i_ptr
        bcc     @nohi
        inc     i_ptr+1
@nohi:
        inc     i_idx
        jmp     @load
@done:
        lda     i_idx
        sta     i_count
        bne     @have
        jmp     no_file
@have:

frame_text:
        jsr     spr_begin
        jsr     move_text
        jsr     spr_end
        jsr     delay
        jmp     frame_text

; ---------------------------------------------------------------------------
; HIRES collection
; ---------------------------------------------------------------------------
hires:
        jsr     sprh_init

        lda     #<(COL+5)
        sta     i_ptr
        lda     #>(COL+5)
        sta     i_ptr+1
        lda     #0
        sta     i_idx
@load:
        lda     i_idx
        cmp     i_count
        bcs     @done
        ldx     i_ptr
        ldy     i_ptr+1
        jsr     sprh_load
        cmp     #$FF
        beq     @done
        tax
        lda     #1
        sta     i_dx,x
        sta     i_dy,x

        lda     i_ptr
        clc
        adc     #149
        sta     i_ptr
        bcc     @nohi
        inc     i_ptr+1
@nohi:
        inc     i_idx
        jmp     @load
@done:
        lda     i_idx
        sta     i_count
        bne     @have
        jmp     no_file
@have:

frame_hires:
        jsr     sprh_begin
        jsr     move_hires
        jsr     sprh_end
        jsr     delay
        jmp     frame_hires

; ---------------------------------------------------------------------------
; Movement: every sprite moves one step per frame and reverses on a block.
; ---------------------------------------------------------------------------
.proc move_text
        ldx     #0
@loop:
        cpx     i_count
        bcs     @done
        lda     i_dx,x
        sta     spr_dx
        lda     i_dy,x
        sta     spr_dy
        jsr     spr_move
        sta     i_tmp
        and     #SPR_BLOCKX
        beq     @nox
        lda     i_dx,x
        eor     #$FF
        clc
        adc     #1
        sta     i_dx,x
@nox:
        lda     i_tmp
        and     #SPR_BLOCKY
        beq     @noy
        lda     i_dy,x
        eor     #$FF
        clc
        adc     #1
        sta     i_dy,x
@noy:
        inx
        jmp     @loop
@done:
        rts
.endproc

.proc move_hires
        ldx     #0
@loop:
        cpx     i_count
        bcs     @done
        lda     i_dx,x
        sta     sprh_dx
        lda     i_dy,x
        sta     sprh_dy
        jsr     sprh_move
        sta     i_tmp
        and     #SPRH_BLOCKX
        beq     @nox
        lda     i_dx,x
        eor     #$FF
        clc
        adc     #1
        sta     i_dx,x
@nox:
        lda     i_tmp
        and     #SPRH_BLOCKY
        beq     @noy
        lda     i_dy,x
        eor     #$FF
        clc
        adc     #1
        sta     i_dy,x
@noy:
        inx
        jmp     @loop
@done:
        rts
.endproc

; ---------------------------------------------------------------------------
; No collection: switch to text and report it.
; ---------------------------------------------------------------------------
.proc no_file
        lda     #SPRH_TEXTMODE
        sta     SPRH_MODE
        jsr     spr_init
        lda     #7                  ; ink 7 for the message row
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
        .byte   "NO SPRITE COLLECTION AT $9C00",0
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
