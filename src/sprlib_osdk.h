/* ---------------------------------------------------------------------------
 * Oric Sprite Library - C interface for OSDK (text mode)
 *
 * OSDK links assembly source, not ca65 objects, so this binding talks to
 * the prebuilt text module (bin/sprbasic.bin) at $9800 instead of linking
 * sprlib.o and sprbasic.o.  Load the module first (CLOAD"" of
 * bin/sprbasic.tap, or any loader that puts it at $9800), then load and
 * run the C program.  Text-mode free memory ends at $97FF, so the module
 * sits just above the program; keep the program and its C stack below it.
 *
 * Works with OSDK RCC16 2.0 (__fastcall) and with cc65.  For an OSDK
 * version without __fastcall, define SPR_OSDK_NO_FASTCALL.
 * ------------------------------------------------------------------------- */

#ifndef SPRLIB_OSDK_H
#define SPRLIB_OSDK_H

#ifndef SPRB_BASE
#  define SPRB_BASE 0x9800
#endif

/* cc65 writes the qualifier after the return type, OSDK before it. */
#if defined(__CC65__)
#  define SPR_DECL(ret, name, args) ret __fastcall__ name args
#elif defined(SPR_OSDK_NO_FASTCALL)
#  define SPR_DECL(ret, name, args) ret name args
#else
#  define SPR_DECL(ret, name, args) __fastcall ret name args
#endif

/* Limits and results */
#define SPR_MAX         8
#define SPR_NONE        0xFF    /* spr_new/spr_load failure */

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
SPR_DECL(void, spr_init, (void));
SPR_DECL(unsigned char, spr_new, (const void *def));
SPR_DECL(unsigned char, spr_load, (const void *block));
SPR_DECL(void, spr_delete, (unsigned char slot));
SPR_DECL(void, spr_begin, (void));
SPR_DECL(void, spr_end, (void));
SPR_DECL(unsigned char, spr_move,
         (unsigned char slot, signed char dx, signed char dy));
SPR_DECL(unsigned char, spr_move_dir,
         (unsigned char slot, unsigned char dir));
SPR_DECL(unsigned char, spr_setpos,
         (unsigned char slot, unsigned char x, unsigned char y));
SPR_DECL(unsigned char, spr_colour, (unsigned char slot, unsigned char ink));
SPR_DECL(unsigned char, spr_touch,
         (unsigned char slot_a, unsigned char slot_b));
SPR_DECL(void, spr_glyph, (unsigned char code, const void *glyph));

#endif
