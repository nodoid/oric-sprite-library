/* ---------------------------------------------------------------------------
 * Oric Sprite Library - C wrappers (HIRES mode)
 * ------------------------------------------------------------------------- */

#include "sprhires.h"

extern void sprhb_init(void);
extern unsigned char sprhb_new(void);
extern unsigned char sprhb_load(void);
extern void sprhb_delete(void);
extern void sprhb_begin(void);
extern void sprhb_end(void);
extern unsigned char sprhb_move(void);
extern unsigned char sprhb_move_solid(void);
extern unsigned char sprhb_move_dir(void);
extern unsigned char sprhb_setpos(void);
extern unsigned char sprhb_colour(void);
extern unsigned char sprhb_touch(void);

extern unsigned char sprhb_slot, sprhb_slot2, sprhb_x, sprhb_y;
extern unsigned char sprhb_ink, sprhb_dir, sprhb_dx, sprhb_dy, sprhb_status;
extern void *sprhb_ptr;

void SPRH_FASTCALL sprh_init(void)
{
    sprhb_init();
}

unsigned char SPRH_FASTCALL sprh_new(const void *def)
{
    sprhb_ptr = (void *)def;
    sprhb_new();
    return sprhb_status;
}

unsigned char SPRH_FASTCALL sprh_load(const void *block)
{
    sprhb_ptr = (void *)block;
    sprhb_load();
    return sprhb_status;
}

void SPRH_FASTCALL sprh_delete(unsigned char slot)
{
    sprhb_slot = slot;
    sprhb_delete();
}

void SPRH_FASTCALL sprh_begin(void)
{
    sprhb_begin();
}

void SPRH_FASTCALL sprh_end(void)
{
    sprhb_end();
}

unsigned char SPRH_FASTCALL sprh_move(unsigned char slot,
                                      signed char dx, signed char dy)
{
    sprhb_slot = slot;
    sprhb_dx = (unsigned char)dx;
    sprhb_dy = (unsigned char)dy;
    sprhb_move();
    return sprhb_status;
}

unsigned char SPRH_FASTCALL sprh_move_solid(unsigned char slot,
                                            signed char dx, signed char dy)
{
    sprhb_slot = slot;
    sprhb_dx = (unsigned char)dx;
    sprhb_dy = (unsigned char)dy;
    sprhb_move_solid();
    return sprhb_status;
}

unsigned char SPRH_FASTCALL sprh_move_dir(unsigned char slot,
                                          unsigned char dir)
{
    sprhb_slot = slot;
    sprhb_dir = dir;
    sprhb_move_dir();
    return sprhb_status;
}

unsigned char SPRH_FASTCALL sprh_setpos(unsigned char slot,
                                        unsigned char x, unsigned char y)
{
    sprhb_slot = slot;
    sprhb_x = x;
    sprhb_y = y;
    sprhb_setpos();
    return sprhb_status;
}

unsigned char SPRH_FASTCALL sprh_colour(unsigned char slot, unsigned char ink)
{
    sprhb_slot = slot;
    sprhb_ink = ink;
    sprhb_colour();
    return sprhb_status;
}

unsigned char SPRH_FASTCALL sprh_touch(unsigned char slot_a,
                                       unsigned char slot_b)
{
    sprhb_slot = slot_a;
    sprhb_slot2 = slot_b;
    sprhb_touch();
    return sprhb_status;
}
