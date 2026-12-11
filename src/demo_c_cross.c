/* ---------------------------------------------------------------------------
 * Oric Sprite Library - HIRES crossing example
 *
 * Two arrows travel toward each other on adjacent rows and pass, using the
 * composite move so neither leaves a trail and neither is ever blank.
 * Builds as a raw binary at $0500 (bin/sprcross.bin) and a machine-code tape
 * (bin/sprcross.tap).
 * ------------------------------------------------------------------------- */

#include "sprhires.h"

static const unsigned char arrow_right[] = {
    24, 88, 3, 8, 2,             /* x, y, w (bytes), h, ink */
    0x00, 0x00, 0x00,
    0x00, 0x00, 0x00,
    0x00, 0x00, 0x0C,
    0x00, 0x00, 0x3F,
    0x3F, 0x3F, 0x3F,
    0x00, 0x00, 0x3F,
    0x00, 0x00, 0x0C,
    0x00, 0x00, 0x00
};

static const unsigned char arrow_left[] = {
    180, 96, 3, 8, 4,
    0x00, 0x00, 0x00,
    0x00, 0x00, 0x00,
    0x0C, 0x00, 0x00,
    0x3F, 0x00, 0x00,
    0x3F, 0x3F, 0x3F,
    0x3F, 0x00, 0x00,
    0x0C, 0x00, 0x00,
    0x00, 0x00, 0x00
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
    unsigned char right_slot, left_slot, hit;
    signed char dr = 1, dl = -1;

    sprh_init();
    right_slot = sprh_new(arrow_right);
    left_slot = sprh_new(arrow_left);
    if (right_slot == SPRH_NONE || left_slot == SPRH_NONE) {
        for (;;)
            ;
    }

    sprh_begin();
    sprh_end();

    for (;;) {
        hit = sprh_move_solid(right_slot, dr, 0);
        if (hit & SPRH_BLOCKX)
            dr = -dr;
        hit = sprh_move_solid(left_slot, dl, 0);
        if (hit & SPRH_BLOCKX)
            dl = -dl;
        frame_delay();
    }
}
