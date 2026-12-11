/* ---------------------------------------------------------------------------
 * Oric Sprite Library - C wrappers (text mode)
 *
 * Each function stores its arguments in the parameter block of sprbasic.s
 * and calls the matching bridge entry.  Keeping the marshalling in C means
 * the compiler's own calling convention is used, and the wrapper code does
 * not depend on the layout of the C stack.
 * ------------------------------------------------------------------------- */

#include "sprlib.h"

extern void sprb_init(void);
extern unsigned char sprb_new(void);
extern unsigned char sprb_load(void);
extern void sprb_delete(void);
extern void sprb_begin(void);
extern void sprb_end(void);
extern unsigned char sprb_move(void);
extern unsigned char sprb_move_dir(void);
extern unsigned char sprb_setpos(void);
extern unsigned char sprb_colour(void);
extern unsigned char sprb_touch(void);
extern void sprb_glyph(void);

extern unsigned char sprb_slot, sprb_slot2;
extern unsigned char sprb_x, sprb_y, sprb_ink, sprb_dir, sprb_dx, sprb_dy;
extern unsigned char sprb_code, sprb_status;
extern unsigned char sprb_glyphbuf[8];
extern void *sprb_ptr;

void SPR_FASTCALL spr_init(void)
{
    sprb_init();
}

unsigned char SPR_FASTCALL spr_new(const void *def)
{
    sprb_ptr = (void *)def;
    sprb_new();
    return sprb_status;
}

unsigned char SPR_FASTCALL spr_load(const void *block)
{
    sprb_ptr = (void *)block;
    sprb_load();
    return sprb_status;
}

void SPR_FASTCALL spr_delete(unsigned char slot)
{
    sprb_slot = slot;
    sprb_delete();
}

void SPR_FASTCALL spr_begin(void)
{
    sprb_begin();
}

void SPR_FASTCALL spr_end(void)
{
    sprb_end();
}

unsigned char SPR_FASTCALL spr_move(unsigned char slot,
                                    signed char dx, signed char dy)
{
    sprb_slot = slot;
    sprb_dx = (unsigned char)dx;
    sprb_dy = (unsigned char)dy;
    sprb_move();
    return sprb_status;
}

unsigned char SPR_FASTCALL spr_move_dir(unsigned char slot,
                                        unsigned char dir)
{
    sprb_slot = slot;
    sprb_dir = dir;
    sprb_move_dir();
    return sprb_status;
}

unsigned char SPR_FASTCALL spr_setpos(unsigned char slot,
                                     unsigned char x, unsigned char y)
{
    sprb_slot = slot;
    sprb_x = x;
    sprb_y = y;
    sprb_setpos();
    return sprb_status;
}

unsigned char SPR_FASTCALL spr_colour(unsigned char slot, unsigned char ink)
{
    sprb_slot = slot;
    sprb_ink = ink;
    sprb_colour();
    return sprb_status;
}

unsigned char SPR_FASTCALL spr_touch(unsigned char slot_a,
                                     unsigned char slot_b)
{
    sprb_slot = slot_a;
    sprb_slot2 = slot_b;
    sprb_touch();
    return sprb_status;
}

void SPR_FASTCALL spr_glyph(unsigned char code, const void *glyph)
{
    const unsigned char *src = (const unsigned char *)glyph;
    unsigned char i;

    sprb_code = code;
    for (i = 0; i < 8; ++i)
        sprb_glyphbuf[i] = src[i];
    sprb_glyph();
}
