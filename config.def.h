/* See LICENSE file for copyright and license details. */

/* appearance */
static const unsigned int refresh_rate    = 180;
static const unsigned int enable_noborder = 1;
/* Cursor warp disabled by default; change the value below to 1 if you want to activate it */
static const int cursorwarp               = 0;
static const unsigned int snap            = 26;
static const int swallowfloating          = 1;
static const int showbar                  = 1;
static const int topbar                   = 1;
#define ICONSIZE 17
#define ICONSPACING 5
#define SHOWWINICON 1
static const char *fonts[] = { "JetBrainsMono Nerd Font Medium:size=11", "NotoColorEmoji:pixelsize=14" };

/* tagging */
static const char *tags[] = { "1", "2", "3", "4", "5", "6" };

/* rules */
static const Rule rules[] = {
	/* class        instance  title       tags mask  isfloating  isterminal  noswallow  monitor */
	{ "Ghostty",    NULL,     NULL,       0,         0,          1,          0,         -1 },
	{ "firefox",    NULL,     NULL,       0,         0,          0,          1,         -1 },
	{ "Thunar",     NULL,     NULL,       0,         1,          0,          0,         -1 },
};

/* layout(s) */
static const float mfact        = 0.55;
static const int nmaster        = 1;
static const int resizehints    = 1;

static const Layout layouts[] = {
	{ "[]=",  tile   },  /* first entry is default */
	{ "><>",  NULL   },  /* no layout = floating */
	{ "[M]",  monocle },
};

/* key definitions */
#define MODKEY Mod4Mask
#define STATUSBAR "dwmblocks"

/* Key bindings and mouse buttons are loaded at runtime from ~/.config/dwm-tudor/hotkeys.toml */
