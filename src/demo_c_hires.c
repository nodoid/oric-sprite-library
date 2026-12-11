/* ---------------------------------------------------------------------------
 * Oric Sprite Library - HIRES C example
 *
 * Two 36 x 8 pixel HIRES sprites bounce around the screen.  Builds as a raw
 * binary at $0500 (bin/sprcdemoh.bin) and a machine-code tape
 * (bin/sprcdemoh.tap).
 * ------------------------------------------------------------------------- */

#include "sprhires.h"

static const unsigned char ship[] = {
    40, 80, 6, 8, 2,             /* x, y, w (bytes), h, ink */
    0x00, 0x00, 0x0C, 0x0C, 0x00, 0x00,
    0x00, 0x00, 0x1E, 0x1E, 0x00, 0x00,
    0x00, 0x00, 0x3F, 0x3F, 0x00, 0x00,
    0x00, 0x0F, 0x3F, 0x3F, 0x0F, 0x00,
    0x00, 0x3F, 0x3F, 0x3F, 0x3F, 0x00,
    0x0F, 0x3F, 0x3F, 0x3F, 0x3F, 0x0F,
    0x3F, 0x3F, 0x00, 0x00, 0x3F, 0x3F,
    0x3F, 0x00, 0x00, 0x00, 0x00, 0x3F
};

static const unsigned char rock[] = {
    160, 100, 6, 8, 4,
    0x00, 0x0F, 0x3F, 0x3F, 0x0F, 0x00,
    0x0F, 0x3F, 0x3F, 0x3F, 0x3F, 0x0F,
    0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F,
    0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F,
    0x3F, 0x3F, 0x3F, 0x3F, 0x3F, 0x3F,
    0x0F, 0x3F, 0x3F, 0x3F, 0x3F, 0x0F,
    0x00, 0x0F, 0x3F, 0x3F, 0x0F, 0x00,
    0x00, 0x00, 0x0F, 0x0F, 0x00, 0x00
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
    unsigned char ship_slot, rock_slot, hit;
    signed char dx = 1, dy = 1;

    sprh_init();
    ship_slot = sprh_new(ship);
    rock_slot = sprh_new(rock);
    if (ship_slot == SPRH_NONE || rock_slot == SPRH_NONE) {
        for (;;)
            ;
    }

    sprh_begin();
    sprh_end();

    for (;;) {
        hit = sprh_move_solid(ship_slot, dx, dy);
        if (hit & SPRH_BLOCKX)
            dx = -dx;
        if (hit & SPRH_BLOCKY)
            dy = -dy;
        sprh_move_solid(rock_slot, -dx, dy);
        frame_delay();
    }
}
