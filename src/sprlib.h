/* ---------------------------------------------------------------------------
 * Oric Sprite Library - C interface (text mode)
 *
 * The routines keep the assembly API's names and semantics; sprlib_c.c
 * forwards each call through the parameter block of sprbasic.s, so the
 * argument marshalling belongs to the C compiler.  Link:
 *
 *     sprlib.o  sprbasic.o  sprlib_c.o
 *
 * and give SPRTAB a page-aligned segment (see src/oric_c.cfg).  The
 * library's zero page is $F0-$F7; cc65's atmos/telestrat runtime also
 * claims $E2-$FB, so C programs must move one of the two.  src/oric_c.cfg
 * moves the cc65 runtime to $B6-$CF.
 *
 * Tested with cc65.  Compilers that use different C symbol names can
 * supply their own SPR_FASTCALL and symbol names.
 * ------------------------------------------------------------------------- */

#ifndef SPRLIB_H
#define SPRLIB_H

#if defined(__CC65__)
#  define SPR_FASTCALL __fastcall__
#else
#  define SPR_FASTCALL __fastcall
#endif

/* Limits and results */
#define SPR_MAX         8
#define SPR_WMAX        4
#define SPR_HMAX        4
#define SPR_NONE        0xFF    /* spr_new/spr_load failure */

/* Slot flag bits (not normally needed from C) */
#define SPR_LIVE        0x01
#define SPR_VIS         0x02

/* Directions for spr_move_dir */
#define SPR_UP          0
#define SPR_UPRIGHT     1
#define SPR_RIGHT       2
#define SPR_DOWNRIGHT   3
#define SPR_DOWN        4
#define SPR_DOWNLEFT    5
#define SPR_LEFT        6
#define SPR_UPLEFT      7

/* Collision flags returned by spr_move */
#define SPR_BLOCKX      0x01
#define SPR_BLOCKY      0x02

/*
 * Sprite definition block: x, y, w, h, ink, then w*h screen codes.
 * x = 1..39-w, y = 0..27-h, w = 1..4, h = 1..4, ink = 0..7.
 * The block must stay resident: the library references the shape bytes.
 */
void SPR_FASTCALL spr_init(void);
unsigned char SPR_FASTCALL spr_new(const void *def);
unsigned char SPR_FASTCALL spr_load(const void *block);
void SPR_FASTCALL spr_delete(unsigned char slot);
void SPR_FASTCALL spr_begin(void);
void SPR_FASTCALL spr_end(void);
unsigned char SPR_FASTCALL spr_move(unsigned char slot,
                                    signed char dx, signed char dy);
unsigned char SPR_FASTCALL spr_move_dir(unsigned char slot,
                                        unsigned char dir);
unsigned char SPR_FASTCALL spr_setpos(unsigned char slot,
                                      unsigned char x, unsigned char y);
unsigned char SPR_FASTCALL spr_colour(unsigned char slot, unsigned char ink);
unsigned char SPR_FASTCALL spr_touch(unsigned char slot_a,
                                     unsigned char slot_b);
void SPR_FASTCALL spr_glyph(unsigned char code, const void *glyph);

#endif
