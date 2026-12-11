/* ---------------------------------------------------------------------------
 * Oric Sprite Library - C binding for OSDK (text mode)
 *
 * The module at $9800 exposes the same parameter block and jump table as
 * the BASIC interface.  This file writes the block and calls the entries
 * by address, so it needs no assembly and no linker segments: OSDK's
 * compiler can build it as ordinary C.
 * ------------------------------------------------------------------------- */

#include "sprlib_osdk.h"

#define PB          ((volatile unsigned char *)(SPRB_BASE + 0x40))
#define ENTRY(n)    ((void (*)(void))(SPRB_BASE + 3 * (n)))

#define PB_SLOT     0
#define PB_SLOT2    1
#define PB_X        2
#define PB_Y        3
#define PB_INK      6
#define PB_DIR      0x17
#define PB_DX       0x18
#define PB_DY       0x19
#define PB_CODE     0x1A
#define PB_STATUS   0x1B
#define PB_PTR      0x1C
#define PB_GLYPH    0x1E

static void set_ptr(const void *p)
{
    unsigned int a = (unsigned int)p;

    PB[PB_PTR] = (unsigned char)a;
    PB[PB_PTR + 1] = (unsigned char)(a >> 8);
}

SPR_DECL(void, spr_init, (void))
{
    ENTRY(0)();
}

SPR_DECL(unsigned char, spr_new, (const void *def))
{
    set_ptr(def);
    ENTRY(12)();
    return PB[PB_STATUS];
}

SPR_DECL(unsigned char, spr_load, (const void *block))
{
    set_ptr(block);
    ENTRY(2)();
    return PB[PB_STATUS];
}

SPR_DECL(void, spr_delete, (unsigned char slot))
{
    PB[PB_SLOT] = slot;
    ENTRY(3)();
}

SPR_DECL(void, spr_begin, (void))
{
    ENTRY(4)();
}

SPR_DECL(void, spr_end, (void))
{
    ENTRY(5)();
}

SPR_DECL(unsigned char, spr_move,
         (unsigned char slot, signed char dx, signed char dy))
{
    PB[PB_SLOT] = slot;
    PB[PB_DX] = (unsigned char)dx;
    PB[PB_DY] = (unsigned char)dy;
    ENTRY(6)();
    return PB[PB_STATUS];
}

SPR_DECL(unsigned char, spr_move_dir,
         (unsigned char slot, unsigned char dir))
{
    PB[PB_SLOT] = slot;
    PB[PB_DIR] = dir;
    ENTRY(7)();
    return PB[PB_STATUS];
}

SPR_DECL(unsigned char, spr_setpos,
         (unsigned char slot, unsigned char x, unsigned char y))
{
    PB[PB_SLOT] = slot;
    PB[PB_X] = x;
    PB[PB_Y] = y;
    ENTRY(8)();
    return PB[PB_STATUS];
}

SPR_DECL(unsigned char, spr_colour, (unsigned char slot, unsigned char ink))
{
    PB[PB_SLOT] = slot;
    PB[PB_INK] = ink;
    ENTRY(9)();
    return PB[PB_STATUS];
}

SPR_DECL(unsigned char, spr_touch,
         (unsigned char slot_a, unsigned char slot_b))
{
    PB[PB_SLOT] = slot_a;
    PB[PB_SLOT2] = slot_b;
    ENTRY(10)();
    return PB[PB_STATUS];
}

SPR_DECL(void, spr_glyph, (unsigned char code, const void *glyph))
{
    const unsigned char *src = (const unsigned char *)glyph;
    unsigned char i;

    PB[PB_CODE] = code;
    for (i = 0; i < 8; ++i)
        PB[PB_GLYPH + i] = src[i];
    ENTRY(11)();
}
