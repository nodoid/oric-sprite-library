/* ---------------------------------------------------------------------------
 * Oric Sprite Library - HIRES C example
 *
 * Two HIRES sprites bounce around the screen.  Builds as a raw binary at
 * $0500 (bin/sprcdemoh.bin) and a machine-code tape (bin/sprcdemoh.tap).
 * ------------------------------------------------------------------------- */

#include "sprhires.h"

static const unsigned char ship[] = {
    60, 80, 3, 2, 2,             /* x, y, w (bytes), h, ink */
    0x00, 0x07, 0x00,            /* row 0, six pixels per byte */
    0x3F, 0x3F, 0x3F             /* row 1 */
};

static const unsigned char rock[] = {
    180, 120, 3, 2, 4,
    0x3F, 0x3F, 0x3F,
    0x3F, 0x3F, 0x3F
};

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

    for (;;) {
        sprh_begin();
        hit = sprh_move(ship_slot, dx, dy);
        if (hit & SPRH_BLOCKX)
            dx = -dx;
        if (hit & SPRH_BLOCKY)
            dy = -dy;
        sprh_move(rock_slot, -dx, dy);
        sprh_end();
    }
}
