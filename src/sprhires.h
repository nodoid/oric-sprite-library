/* ---------------------------------------------------------------------------
 * Oric Sprite Library - C interface (HIRES mode)
 *
 * Same model as sprlib.h with sprh_ names.  Link:
 *
 *     sprhires.o  sprhb.o  sprhires_c.o
 *
 * and give SPRHTAB a page-aligned segment.  The HIRES zero page is
 * $E8-$EF; cc65's atmos/telestrat runtime claims $E2-$FB, so C programs
 * must move one of the two.  src/oric_c.cfg puts the cc65 runtime at
 * $B6-$CF.
 * ------------------------------------------------------------------------- */

#ifndef SPRHIRES_H
#define SPRHIRES_H

#if defined(__CC65__)
#  define SPRH_FASTCALL __fastcall__
#else
#  define SPRH_FASTCALL __fastcall
#endif

/* Limits and results */
#define SPRH_MAX        8
#define SPRH_WMAX       6       /* bytes, i.e. up to 36 pixels */
#define SPRH_HMAX       8       /* pixel rows */
#define SPRH_NONE       0xFF    /* sprh_new/sprh_load failure */

/* Directions for sprh_move_dir */
#define SPRH_UP         0
#define SPRH_UPRIGHT    1
#define SPRH_RIGHT      2
#define SPRH_DOWNRIGHT  3
#define SPRH_DOWN       4
#define SPRH_DOWNLEFT   5
#define SPRH_LEFT       6
#define SPRH_UPLEFT     7

/* Collision flags returned by sprh_move */
#define SPRH_BLOCKX     0x01
#define SPRH_BLOCKY     0x02

/*
 * Definition: x, y, w, h, ink, then w*h bitmap bytes.
 * x = 6..234-6*w (pixels), y = 0..199-h, w = 1..6, h = 1..8, ink = 0..7.
 * Bit 0 of each bitmap byte is the leftmost pixel.  The block stays
 * resident.
 */
void SPRH_FASTCALL sprh_init(void);
unsigned char SPRH_FASTCALL sprh_new(const void *def);
unsigned char SPRH_FASTCALL sprh_load(const void *block);
void SPRH_FASTCALL sprh_delete(unsigned char slot);
void SPRH_FASTCALL sprh_begin(void);
void SPRH_FASTCALL sprh_end(void);
unsigned char SPRH_FASTCALL sprh_move(unsigned char slot,
                                      signed char dx, signed char dy);
unsigned char SPRH_FASTCALL sprh_move_solid(unsigned char slot,
                                            signed char dx, signed char dy);
unsigned char SPRH_FASTCALL sprh_move_dir(unsigned char slot,
                                          unsigned char dir);
unsigned char SPRH_FASTCALL sprh_setpos(unsigned char slot,
                                        unsigned char x, unsigned char y);
unsigned char SPRH_FASTCALL sprh_colour(unsigned char slot, unsigned char ink);
unsigned char SPRH_FASTCALL sprh_touch(unsigned char slot_a,
                                       unsigned char slot_b);

#endif
