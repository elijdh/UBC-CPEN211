#include <unistd.h>
#include <stdio.h>

// if using CPUlator, you should copy+paste contents of the file below instead of using #include
#include "address_map_niosv.h"

typedef uint16_t pixel_t;

volatile pixel_t *pVGA = (pixel_t *)FPGA_PIXEL_BUF_BASE;

const pixel_t blk = 0x0000;
const pixel_t wht = 0xffff;
const pixel_t red = 0xf800;
const pixel_t grn = 0x07e0;
const pixel_t blu = 0x001f;

void delay(int N)
{
	for (int i = 0; i < N; i++)
		*pVGA; // read volatile memory location to waste time
}

/* STARTER CODE BELOW. FEEL FREE TO DELETE IT AND START OVER */

void drawPixel(int y, int x, pixel_t colour)
{
	*(pVGA + (y << YSHIFT) + x) = colour;
}

void rect(int y1, int y2, int x1, int x2, pixel_t c)
{
	for (int y = y1; y < y2; y++)
		for (int x = x1; x < x2; x++)
			drawPixel(y, x, c);
}

typedef struct
{
	int x;
	int y;
	int dx; // direction x
	int dy; // direction y
	pixel_t color;
} Player;

int isCollision(int y, int x)
{
	// border collision
	if (x <= 0 || x >= MAX_X - 1)
		return 1;
	if (y <= 0 || y >= MAX_Y - 1)
		return 1;

	// trail collision (non-black pixel)
	pixel_t colour = *(pVGA + (y << YSHIFT) + x);
	if (colour != blk)
		return 1;

	return 0;
}

int movePlayer(Player *p)
{
	int newX = p->x + p->dx;
	int newY = p->y + p->dy;

	if (isCollision(newY, newX))
	{
		return 1; // collision detected
	}

	p->x = newX;
	p->y = newY;

	drawPixel(p->y, p->x, p->color);
	return 0;
}

void handleHumanInput(Player *p)
{
	volatile int *keys = (int *)KEY_BASE;
	int k = *keys;

	int key0 = k & 0x1; // KEY0 = turn left
	int key1 = k & 0x2; // KEY1 = turn right

	if (key1)
	{
		int oldDx = p->dx;
		p->dx = -p->dy;
		p->dy = oldDx;
	}
	else if (key0)
	{
		int oldDx = p->dx;
		p->dx = p->dy;
		p->dy = -oldDx;
	}
}

void robotAI(Player *b)
{
	int fx = b->x + b->dx;
	int fy = b->y + b->dy;

	int lx = b->x - b->dy;
	int ly = b->y + b->dx;

	int rx = b->x + b->dy;
	int ry = b->y - b->dx;

	int forwardBlocked = isCollision(fy, fx);
	int leftBlocked = isCollision(ly, lx);
	int rightBlocked = isCollision(ry, rx);

	if (!forwardBlocked)
		return;

	if (!leftBlocked)
	{
		int oldDx = b->dx;
		b->dx = -b->dy;
		b->dy = oldDx;
		return;
	}

	if (!rightBlocked)
	{
		int oldDx = b->dx;
		b->dx = b->dy;
		b->dy = -oldDx;
		return;
	}
}

uint8_t HEX_DIGITS[10] = {
	0b00111111, // 0
	0b00000110, // 1
	0b01011011, // 2
	0b01001111, // 3
	0b01100110, // 4
	0b01101101, // 5
	0b01111101, // 6
	0b00000111, // 7
	0b01111111, // 8
	0b01101111	// 9
};

void writeScores(int s1, int s2)
{
	volatile int *hex0 = (int *)HEX3_HEX0_BASE;
	volatile int *hex4 = (int *)HEX5_HEX4_BASE;

	*hex0 = HEX_DIGITS[s1];
	*hex4 = HEX_DIGITS[s2];
}

void resetArena()
{
	rect(0, MAX_Y, 0, MAX_X, blk);

	// Obstacles
	rect(30, 40, 50, 70, wht);	// Rectangle
	rect(70, 75, 20, 140, wht); // Horizontal line
	rect(10, 100, 5, 7, wht);	// Vertical line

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
}

int key0Pressed()
{
	volatile int *keys = (int *)KEY_BASE;
	return ((*keys & 0x1) == 1);
}

int main()
{
	printf("start\n");

	int score1 = 0;
	int score2 = 0;
	writeScores(score1, score2);

	while (1)
	{
		resetArena();

		// HUMAN PLAYER
		Player p1;
		p1.x = MAX_X / 3;
		p1.y = MAX_Y / 2;
		p1.dx = 1;
		p1.dy = 0;
		p1.color = red;
		drawPixel(p1.y, p1.x, p1.color);

		// ROBOT PLAYER
		Player bot;
		bot.x = (2 * MAX_X) / 3;
		bot.y = MAX_Y / 2;
		bot.dx = -1;
		bot.dy = 0;
		bot.color = blu;
		drawPixel(bot.y, bot.x, bot.color);

		// PLAY ROUND
		int p1Dead = 0;
		int p2Dead = 0;

		while (1)
		{
			delay(1000000);

			handleHumanInput(&p1);
			if (movePlayer(&p1))
			{
				p1Dead = 1;
			}

			robotAI(&bot);
			if (movePlayer(&bot))
			{
				p2Dead = 1;
			}

			if (p1Dead || p2Dead)
				break;
		}

		// DETERMINE ROUND WINNER
		if (p1Dead && !p2Dead)
			score2++;
		else if (p2Dead && !p1Dead)
			score1++;

		writeScores(score1, score2);

		// CHECK FOR GAME WINNER (FIRST TO 9)
		if (score1 == 9 || score2 == 9)
		{
			pixel_t winColor = (score1 == 9 ? red : blu);
			rect(0, MAX_Y, 0, MAX_X, winColor);
			printf("GAME OVER - press KEY0 to restart\n");

			// Wait until KEY0 is pressed
			while (!key0Pressed())
				delay(50000);

			// Reset scores & restart whole game loop
			score1 = 0;
			score2 = 0;
			writeScores(score1, score2);

			continue; // restart main while-loop
		}
	}

	return 0;
}
