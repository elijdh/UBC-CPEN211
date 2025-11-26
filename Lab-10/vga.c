#include <unistd.h>
#include <stdio.h>
#include <stdint.h>
#include "address_map_niosv.h"
/* Clock settings */
#define clock_rate 100000000
#define quarter_clock (clock_rate / 4)
typedef long long int64;

/* VGA types / game objects */
typedef uint16_t pixel_t;
volatile pixel_t *pVGA = (pixel_t *)FPGA_PIXEL_BUF_BASE;

/* Simple color values */
const pixel_t blk = 0x0000;
const pixel_t wht = 0xFFFF;
const pixel_t red = 0xF800;
const pixel_t blu = 0x001F;

/* Player state */
typedef struct
{
    int x, y;
    int dx, dy;
    pixel_t color;
} Player;

/* Interrupt setup prototypes */
static void handler(void) __attribute__((interrupt("machine")));
void set_mtimer(void);
void set_itimer(void);
void set_KEY(void);
void SWI_ISR(void);
void mtimer_ISR(void);
void itimer_ISR(void);
void KEY_ISR(void);

/* Global variables */
volatile int counter = 0;
volatile int digit = 0;
volatile int KEY_dir = 1;

volatile int game_running = 0;
volatile int round_result = 0; // ISR writes this, main loop checks it
volatile int pendingTurn = 0;  // KEY ISR sets this, timer ISR uses it

Player p1;
Player bot;

volatile int score1 = 0;
volatile int score2 = 0;

/* HW pointers */
volatile int *LEDR_ptr = (int *)LEDR_BASE;
volatile int *HEX03 = (int *)HEX3_HEX0_BASE;
volatile int *HEX45 = (int *)HEX5_HEX4_BASE;
volatile int *KEY_ptr = (int *)KEY_BASE;
volatile int *SW_ptr = (int *)SW_BASE;
volatile int *mtime_ptr = (int *)MTIME_BASE;

/* 7-segment score display */
uint8_t HEX_DIGITS[10] = {
    0x3F, 0x06, 0x5B, 0x4F, 0x66,
    0x6D, 0x7D, 0x07, 0x7F, 0x67};

void writeScores()
{
    *HEX03 = HEX_DIGITS[score1];
    *HEX45 = HEX_DIGITS[score2];
}

/* VGA drawing helpers */
void drawPixel(int y, int x, pixel_t c)
{
    pVGA[(y << YSHIFT) + x] = c;
}

void rect(int y1, int y2, int x1, int x2, pixel_t c)
{
    for (int y = y1; y < y2; y++)
        for (int x = x1; x < x2; x++)
            drawPixel(y, x, c);
}

/* Check boundaries + check for any non-black pixel */
int isCollision(int y, int x)
{
    if (x <= 0 || x >= MAX_X - 1)
        return 1;
    if (y <= 0 || y >= MAX_Y - 1)
        return 1;
    return (pVGA[(y << YSHIFT) + x] != blk);
}

int movePlayer(Player *p)
{
    int nx = p->x + p->dx;
    int ny = p->y + p->dy;
    if (isCollision(ny, nx))
        return 1;
    p->x = nx;
    p->y = ny;
    drawPixel(ny, nx, p->color);
    return 0;
}

/* Very basic bot movement: go forward if possible, else try left, else right */
void robotAI(Player *b)
{
    int fx = b->x + b->dx, fy = b->y + b->dy;
    int lx = b->x - b->dy, ly = b->y + b->dx;
    int rx = b->x + b->dy, ry = b->y - b->dx;

    if (!isCollision(fy, fx))
        return;

    if (!isCollision(ly, lx))
    {
        int t = b->dx;
        b->dx = -b->dy;
        b->dy = t;
        return;
    }
    if (!isCollision(ry, rx))
    {
        int t = b->dx;
        b->dx = b->dy;
        b->dy = -t;
        return;
    }
}

/* Arena + round setup */
void resetArena()
{
    rect(0, MAX_Y, 0, MAX_X, blk);

    /* Border */
    for (int x = 0; x < MAX_X; x++)
    {
        drawPixel(0, x, wht);
        drawPixel(MAX_Y - 1, x, wht);
    }
    for (int y = 0; y < MAX_Y; y++)
    {
        drawPixel(y, 0, wht);
        drawPixel(y, MAX_X - 1, wht);
    }

    /* Obstacles */
    rect(30, 40, 50, 70, wht);
    rect(70, 75, 20, 140, wht);
    rect(10, 100, 5, 7, wht);
}

void startRound()
{
    resetArena();

    p1.x = MAX_X / 3;
    p1.y = MAX_Y / 2;
    p1.dx = 1;
    p1.dy = 0;
    p1.color = red;
    drawPixel(p1.y, p1.x, p1.color);

    bot.x = 2 * MAX_X / 3;
    bot.y = MAX_Y / 2;
    bot.dx = -1;
    bot.dy = 0;
    bot.color = blu;
    drawPixel(bot.y, bot.x, bot.color);

    pendingTurn = 0;
    round_result = 0;
    game_running = 1;
    *LEDR_ptr = 0;
}

/* Apply a pending turn requested by the KEY ISR */
void applyTurn(Player *p)
{
    if (!pendingTurn)
        return;

    int dx = p->dx, dy = p->dy;

    if (pendingTurn == +1)
    { // right
        p->dx = dy;
        p->dy = -dx;
    }
    else if (pendingTurn == -1)
    { // left
        p->dx = -dy;
        p->dy = dx;
    }

    pendingTurn = 0;
    *LEDR_ptr = 0;
}

/* Main interrupt dispatcher */
void handler()
{
    int mcause;
    __asm__ volatile("csrr %0, mcause" : "=r"(mcause));

    if (mcause == 0x80000003)
        SWI_ISR();
    else if (mcause == 0x80000007)
        mtimer_ISR();
    else if (mcause == 0x80000010)
        itimer_ISR();
    else if (mcause == 0x80000012)
        KEY_ISR();
}

/* Software interrupt (not used) */
void SWI_ISR()
{
    volatile int *mtime = (int *)MTIME_BASE;
    counter = 0b1111111100;
    mtime[4] = 0;
}

/* Timer ISR - moves players + checks crashes */
void mtimer_ISR()
{
    volatile unsigned int *mtime = (unsigned int *)MTIME_BASE;
    int64 cmp = (((int64)mtime[3]) << 32) | mtime[2];

    int sw = *SW_ptr & 0x3FF;
    if (sw < 1)
        sw = 1;

    /* Adjust timing so main loop still runs */
    int64 step = ((int64)quarter_clock * 6) / sw;

    cmp += step;
    mtime[2] = (unsigned)cmp;
    mtime[3] = (unsigned)(cmp >> 32);

    counter++;

    if (!game_running || round_result != 0)
        return;

    int p1Dead = 0, p2Dead = 0;

    applyTurn(&p1);
    if (movePlayer(&p1))
        p1Dead = 1;

    robotAI(&bot);
    if (movePlayer(&bot))
        p2Dead = 1;

    if (p1Dead || p2Dead)
    {
        if (p1Dead && !p2Dead)
            round_result = 1;
        else if (!p1Dead && p2Dead)
            round_result = 2;
        else
            round_result = 3;

        game_running = 0;
    }
}

/* Interval timer (not used by the game) */
void itimer_ISR()
{
    volatile int *timer = (int *)TIMER_BASE;
    timer[0] = 0;

    int nd = digit + KEY_dir;
    if (nd >= 0 && nd < 10)
        digit = nd;
}

/* KEY ISR - handles left/right presses */
void KEY_ISR()
{
    int pressed = KEY_ptr[3];
    KEY_ptr[3] = pressed;

    if (pressed & 0x1)
        pendingTurn = (pendingTurn == +1 ? 0 : +1);
    if (pressed & 0x2)
        pendingTurn = (pendingTurn == -1 ? 0 : -1);

    /* Show pending direction on LEDs */
    *LEDR_ptr = (pendingTurn == +1 ? 1 : 0) |
                (pendingTurn == -1 ? 2 : 0);
}

/* Timer / KEY config */
void set_mtimer()
{
    volatile int *mt = (int *)MTIME_BASE;
    unsigned h, l, carry, L;

    do
    {
        h = mt[1];
        l = mt[0];
    } while (mt[1] != h);

    L = l + quarter_clock;
    carry = (L < l) ? 1 : 0;
    mt[2] = L;
    mt[3] = h + carry;
}

void set_itimer()
{
    volatile int *t = (int *)TIMER_BASE;
    int load = clock_rate;
    t[2] = load & 0xFFFF;
    t[3] = load >> 16;
    t[1] = 0x7;
}

void set_KEY()
{
    KEY_ptr[3] = 0xF;
    KEY_ptr[2] = 0xF;
}

/* "Useless work" - draw a small moving color strip + blink LED9 */
static int fract_y = 0;

pixel_t fractColor(int x, int y, int frame)
{
    int r = ((x + frame) & 15);
    int g = ((y + frame / 2) & 15);
    int b = ((x + y + frame) & 15);
    return (pixel_t)((r << 11) | (g << 5) | b);
}

int iterate(int x, int y)
{
    return (x ^ y) & 31;
}

void drawFractalRow(int y, int frame)
{
    for (int x = 0; x < MAX_X; x++)
        pVGA[(y << YSHIFT) + x] = fractColor(x, y, frame);
}

void useless_work()
{
    static int frame = 0;

    /* Only draw a few rows at the top */
    drawFractalRow(fract_y, frame);

    fract_y++;
    if (fract_y >= 5)
        fract_y = 0;

    frame++;

    /* blink LED9 */
    static int blink = 0;
    blink++;
    if (blink > 20000)
    {
        *LEDR_ptr ^= (1 << 9);
        blink = 0;
    }
}

/* Main program */
int main()
{
    printf("start\n");

    set_mtimer();
    set_itimer();
    set_KEY();

    int mstatus_value = 0b1000;
    int mtvec_value = (int)&handler;
    int mie_value;

    __asm__ volatile("csrc mstatus,%0" ::"r"(mstatus_value));
    __asm__ volatile("csrw mtvec,%0" ::"r"(mtvec_value));

    __asm__ volatile("csrr %0, mie" : "=r"(mie_value));
    __asm__ volatile("csrc mie,%0" ::"r"(mie_value));

    mie_value = 0x50088;
    __asm__ volatile("csrs mie,%0" ::"r"(mie_value));
    __asm__ volatile("csrs mstatus,%0" ::"r"(mstatus_value));

    mtime_ptr[4] = 1;

    score1 = 0;
    score2 = 0;
    writeScores();
    startRound();

    while (1)
    {
        useless_work();

        /* Check if ISR ended the round */
        if (round_result != 0)
        {
            if (round_result == 1)
                score2++;
            else if (round_result == 2)
                score1++;

            writeScores();

            if (score1 == 9 || score2 == 9)
            {
                pixel_t win = (score1 == 9 ? red : blu);
                rect(0, MAX_Y, 0, MAX_X, win);
                printf("GAME OVER\n");
                while (1)
                    ;
            }

            startRound();
        }
    }
}
