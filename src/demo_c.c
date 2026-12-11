/* ---------------------------------------------------------------------------
 * Oric Sprite Library - C example
 *
 * Two text sprites bounce around the screen.  Builds as a raw binary at
 * $0500 (bin/sprcdemo.bin) and a machine-code tape (bin/sprcdemo.tap).
 * ------------------------------------------------------------------------- */

#include "sprlib.h"

static const unsigned char ship[] = {
    10, 12, 2, 2, 3,             /* x, y, w, h, ink */
    0x60, 0x61,                  /* screen codes, row by row */
    0x62, 0x63
};

static const unsigned char rock[] = {
    22, 18, 2, 2, 4,
    0x64, 0x65,
    0x66, 0x67
};

void main(void)
{
    unsigned char ship_slot, rock_slot, hit;
    signed char dx = 1, dy = 1;

    spr_init();
    ship_slot = spr_new(ship);
    rock_slot = spr_new(rock);
    if (ship_slot == SPR_NONE || rock_slot == SPR_NONE) {
        for (;;)
            ;
    }

    for (;;) {
        spr_begin();
        hit = spr_move(ship_slot, dx, dy);
        if (hit & SPR_BLOCKX)
            dx = -dx;
        if (hit & SPR_BLOCKY)
            dy = -dy;
        if (spr_touch(ship_slot, rock_slot))
            spr_colour(rock_slot, 6);
        spr_end();
    }
}
