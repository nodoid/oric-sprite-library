/* ---------------------------------------------------------------------------
 * Oric Sprite Library - HIRES low-screen example
 *
 * Two sprites in rows 128-199 move vertically and bounce, exercising the
 * Y clamp above row 127.  Builds as a raw binary at $0500 (bin/sprlow.bin)
 * and a machine-code tape (bin/sprlow.tap).
 * ------------------------------------------------------------------------- */

#include "sprhires.h"

static const unsigned char low_up[] = {
    40, 130, 3, 8, 2,             /* x, y, w (bytes), h, ink */
    0x00, 0x0C, 0x00,
    0x00, 0x1E, 0x00,
    0x00, 0x3F, 0x00,
    0x0C, 0x3F, 0x0C,
    0x1E, 0x3F, 0x1E,
    0x3F, 0x3F, 0x3F,
    0x00, 0x3F, 0x00,
    0x00, 0x3F, 0x00
};

static const unsigned char low_down[] = {
    160, 160, 3, 8, 4,
    0x00, 0x3F, 0x00,
    0x00, 0x3F, 0x00,
    0x3F, 0x3F, 0x3F,
    0x1E, 0x3F, 0x1E,
    0x0C, 0x3F, 0x0C,
    0x00, 0x3F, 0x00,
    0x00, 0x1E, 0x00,
    0x00, 0x0C, 0x00
};

/* Roughly one frame at 1 MHz, matching the assembly demos' delay. */
static void frame_delay(void)
{
    volatile unsigned char i, j;

    for (i = 0; i < 20; ++i)
        for (j = 0; j < 255; ++j)
            ;
}

void main(void)
{
    unsigned char up_slot, down_slot, hit;
    signed char du = -1, dd = 1;

    sprh_init();
    up_slot = sprh_new(low_up);
    down_slot = sprh_new(low_down);
    if (up_slot == SPRH_NONE || down_slot == SPRH_NONE) {
        for (;;)
            ;
    }

    sprh_begin();
    sprh_end();

    for (;;) {
        hit = sprh_move_solid(up_slot, 0, du);
        if (hit & SPRH_BLOCKY)
            du = -du;
        hit = sprh_move_solid(down_slot, 0, dd);
        if (hit & SPRH_BLOCKY)
            dd = -dd;
        frame_delay();
    }
}
