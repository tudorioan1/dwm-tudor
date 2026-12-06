/*
 * dwm-lock - small X11 screen locker for dwm-tudor
 *
 * - picks a random wallpaper from ~/Pictures/backgrounds (full quality, slightly darkened)
 * - big clock + date, rounded password box with dots
 * - unlocks through PAM (your normal login password)
 *
 * Usage:  dwm-lock [-n] [--detach] [-d DIR]
 *   -n        stay in the foreground (debugging)
 *   --detach  fork immediately and lock from the background (used by the power menu,
 *             so rofi can close and release its keyboard grab first)
 *   -d DIR    use wallpapers from DIR instead of ~/Pictures/backgrounds
 *   -o PCT    opacity of the background, 0-100 (default 45): with a compositor (picom) the
 *             windows underneath stay visible through the rest. 100 = fully opaque.
 *             Also read from ~/.config/dwm-tudor/lock-opacity when -o is not given.
 *             Without a compositor the background is always opaque.
 *
 * By default dwm-lock forks into the background as soon as the screen is locked and
 * drawn, like i3lock, so "dwm-lock && systemctl suspend" style callers can wait for it.
 *
 * Emergency exit: switch to a text console (Ctrl+Alt+F2), log in and run: pkill dwm-lock
 */
#define _GNU_SOURCE
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/keysym.h>
#include <X11/extensions/Xinerama.h>
#include <cairo/cairo.h>
#include <cairo/cairo-xlib.h>
#include <gdk-pixbuf/gdk-pixbuf.h>
#include <security/pam_appl.h>
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <locale.h>
#include <math.h>
#include <pwd.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/file.h>
#include <sys/select.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define FONT        "JetBrainsMono Nerd Font"
#define MAX_SCREENS 8
#define PASS_MAX    256

typedef struct { int x, y, w, h; } Rect;
enum { IDLE, CHECKING, FAILED };

static Display *dpy;
static int scr;
static Window root, win;
static int W, H;                       /* whole X screen */
static Rect screens[MAX_SCREENS];
static int nscreens;
static cairo_surface_t *bg;            /* cached background, W x H */
static Visual *vis;
static int depth;
static Colormap cmap;
static int use_argb;                   /* translucent background (needs a compositor) */
static double bg_opacity = 0.45;
static cairo_surface_t *buf;           /* frame buffer, W x H */
static cairo_surface_t *wsurf;         /* the lock window */
static char passwd[PASS_MAX];
static int plen, ndots;
static int state = IDLE;
static time_t failed_at;
static const char *pam_service;
static char username[128];

static void
die(const char *msg)
{
	fprintf(stderr, "dwm-lock: %s\n", msg);
	exit(1);
}

/* Drop inherited file descriptors. A caller that reads our stdout until EOF (rofi does that
 * with its mode scripts) would otherwise wait for as long as the screen stays locked, and
 * keep its own keyboard grab, which would stop us from grabbing the keyboard. Errors go to
 * a log file in the runtime dir instead. */
static void
detach_stdio(void)
{
	const char *rt = getenv("XDG_RUNTIME_DIR");
	char logpath[512];
	int fd, i;

	snprintf(logpath, sizeof logpath, "%s/dwm-lock.log", rt && *rt ? rt : "/tmp");
	fd = open("/dev/null", O_RDWR);
	if (fd >= 0) {
		dup2(fd, 0);
		dup2(fd, 1);
		if (fd > 2)
			close(fd);
	}
	fd = open(logpath, O_WRONLY | O_CREAT | O_TRUNC, 0600);
	if (fd >= 0) {
		dup2(fd, 2);
		if (fd > 2)
			close(fd);
	}
	for (i = 3; i < 256; i++)
		close(i);
}

/* ── wallpaper ─────────────────────────────────────────── */

static int
has_image_ext(const char *name)
{
	static const char *ext[] = { ".jpg", ".jpeg", ".png", ".webp", ".bmp" };
	const char *dot = strrchr(name, '.');
	size_t i;

	if (!dot)
		return 0;
	for (i = 0; i < sizeof ext / sizeof *ext; i++)
		if (!strcasecmp(dot, ext[i]))
			return 1;
	return 0;
}

/* Returns a malloc'ed path of a random readable image in dir, or NULL */
static char *
random_wallpaper(const char *dir)
{
	DIR *d = opendir(dir);
	struct dirent *e;
	char **list = NULL, *pick = NULL;
	size_t n = 0, cap = 0, i;
	int tries;

	if (!d)
		return NULL;
	while ((e = readdir(d))) {
		char *p;
		if (e->d_name[0] == '.' || !has_image_ext(e->d_name))
			continue;
		if (asprintf(&p, "%s/%s", dir, e->d_name) < 0)
			continue;
		if (n == cap) {
			char **nl = realloc(list, (cap ? cap * 2 : 64) * sizeof *list);
			if (!nl) { free(p); break; }
			list = nl;
			cap = cap ? cap * 2 : 64;
		}
		list[n++] = p;
	}
	closedir(d);

	for (tries = 0; n && tries < 10 && !pick; tries++) {
		i = (size_t)rand() % n;
		if (gdk_pixbuf_get_file_info(list[i], NULL, NULL))
			pick = strdup(list[i]);
	}
	for (i = 0; i < n; i++)
		free(list[i]);
	free(list);
	return pick;
}

/* Loads path scaled so that it covers w x h (aspect ratio kept, centre crop later) */
static GdkPixbuf *
load_cover(const char *path, int w, int h)
{
	int iw, ih, tw, th;
	double s;
	GError *err = NULL;
	GdkPixbuf *pb;

	if (!gdk_pixbuf_get_file_info(path, &iw, &ih) || iw <= 0 || ih <= 0)
		return NULL;
	s = fmax((double)w / iw, (double)h / ih);
	tw = (int)ceil(iw * s);
	th = (int)ceil(ih * s);
	pb = gdk_pixbuf_new_from_file_at_scale(path, tw, th, FALSE, &err);
	if (err)
		g_error_free(err);
	return pb;
}

static cairo_surface_t *
surface_from_pixbuf(const GdkPixbuf *pb)
{
	int w = gdk_pixbuf_get_width(pb), h = gdk_pixbuf_get_height(pb);
	int nc = gdk_pixbuf_get_n_channels(pb), rs = gdk_pixbuf_get_rowstride(pb);
	const unsigned char *src = gdk_pixbuf_get_pixels(pb);
	cairo_surface_t *s = cairo_image_surface_create(CAIRO_FORMAT_RGB24, w, h);
	unsigned char *dst;
	int ds, x, y;

	if (cairo_surface_status(s) != CAIRO_STATUS_SUCCESS) {
		cairo_surface_destroy(s);
		return NULL;
	}
	cairo_surface_flush(s);
	dst = cairo_image_surface_get_data(s);
	ds = cairo_image_surface_get_stride(s);
	for (y = 0; y < h; y++) {
		uint32_t *row = (uint32_t *)(dst + (size_t)y * ds);
		const unsigned char *p = src + (size_t)y * rs;
		for (x = 0; x < w; x++, p += nc) {
			unsigned r = p[0], g = p[1], b = p[2];
			if (nc == 4) {                      /* flatten alpha over black */
				r = r * p[3] / 255; g = g * p[3] / 255; b = b * p[3] / 255;
			}
			row[x] = (r << 16) | (g << 8) | b;
		}
	}
	cairo_surface_mark_dirty(s);
	return s;
}

static void
build_bg(const char *path)
{
	cairo_t *cr;
	cairo_surface_t *tmp = cairo_image_surface_create(CAIRO_FORMAT_RGB24, W, H);
	int i;

	cr = cairo_create(tmp);
	cairo_set_source_rgb(cr, 0.05, 0.05, 0.07);
	cairo_paint(cr);

	for (i = 0; path && i < nscreens; i++) {
		Rect s = screens[i];
		/* the wallpaper is scaled once to cover exactly this monitor's resolution and is
		 * drawn 1:1 at whole-pixel offsets, so nothing is resampled (= no softness) */
		GdkPixbuf *pb = load_cover(path, s.w, s.h);
		cairo_surface_t *img;
		int iw, ih;

		if (!pb)
			continue;
		iw = gdk_pixbuf_get_width(pb);
		ih = gdk_pixbuf_get_height(pb);
		img = surface_from_pixbuf(pb);
		g_object_unref(pb);
		if (!img)
			continue;
		cairo_save(cr);
		cairo_rectangle(cr, s.x, s.y, s.w, s.h);
		cairo_clip(cr);
		cairo_set_source_surface(cr, img, s.x + (s.w - iw) / 2, s.y + (s.h - ih) / 2);
		cairo_paint(cr);
		cairo_restore(cr);
		cairo_surface_destroy(img);
	}
	cairo_set_source_rgba(cr, 0, 0, 0, 0.30);   /* slight darkening so the text stays readable */
	cairo_paint(cr);
	cairo_destroy(cr);

	if (use_argb) {                           /* let the desktop show through the rest */
		bg = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, W, H);
		cr = cairo_create(bg);
		cairo_set_source_surface(cr, tmp, 0, 0);
		cairo_paint_with_alpha(cr, bg_opacity);
		cairo_destroy(cr);
		cairo_surface_destroy(tmp);
	} else {
		bg = tmp;
	}
}

/* ── drawing ───────────────────────────────────────────── */

static void
rrect(cairo_t *cr, double x, double y, double w, double h, double r)
{
	cairo_new_sub_path(cr);
	cairo_arc(cr, x + w - r, y + r, r, -M_PI / 2, 0);
	cairo_arc(cr, x + w - r, y + h - r, r, 0, M_PI / 2);
	cairo_arc(cr, x + r, y + h - r, r, M_PI / 2, M_PI);
	cairo_arc(cr, x + r, y + r, r, M_PI, 3 * M_PI / 2);
	cairo_close_path(cr);
}

static void
text_c(cairo_t *cr, const char *s, double cx, double y, double size, int bold,
       double r, double g, double b, double a)
{
	cairo_text_extents_t e;
	double x;

	cairo_select_font_face(cr, FONT, CAIRO_FONT_SLANT_NORMAL,
	                       bold ? CAIRO_FONT_WEIGHT_BOLD : CAIRO_FONT_WEIGHT_NORMAL);
	cairo_set_font_size(cr, size);
	cairo_text_extents(cr, s, &e);
	x = cx - e.width / 2 - e.x_bearing;
	cairo_set_source_rgba(cr, 0, 0, 0, 0.55 * a);            /* soft shadow */
	cairo_move_to(cr, x + size * 0.03, y + size * 0.03);
	cairo_show_text(cr, s);
	cairo_set_source_rgba(cr, r, g, b, a);
	cairo_move_to(cr, x, y);
	cairo_show_text(cr, s);
}

static void
draw_ui(cairo_t *cr, Rect r)
{
	double sc = r.h / 1080.0, cx = r.x + r.w / 2.0;
	double bw, bh, bx, by, gap, dotr;
	char t[64], d[128];
	time_t now = time(NULL);
	struct tm tm;
	int maxdots, n, i;

	if (sc < 0.6) sc = 0.6;
	if (sc > 2.0) sc = 2.0;

	localtime_r(&now, &tm);
	strftime(t, sizeof t, "%H:%M", &tm);
	strftime(d, sizeof d, "%A, %-d %B %Y", &tm);
	text_c(cr, t, cx, r.y + r.h * 0.38, 170 * sc, 1, 1, 1, 1, 0.96);
	text_c(cr, d, cx, r.y + r.h * 0.38 + 56 * sc, 30 * sc, 0, 1, 1, 1, 0.80);

	bw = 400 * sc; bh = 60 * sc;
	bx = cx - bw / 2; by = r.y + r.h * 0.58;

	if (username[0])
		text_c(cr, username, cx, by - 22 * sc, 24 * sc, 0, 1, 1, 1, 0.75);

	/* the box */
	rrect(cr, bx, by, bw, bh, 16 * sc);
	cairo_set_source_rgba(cr, 0, 0, 0, 0.30);
	cairo_fill_preserve(cr);
	cairo_set_source_rgba(cr, 1, 1, 1, state == CHECKING ? 0.20 : 0.12);
	cairo_fill_preserve(cr);
	cairo_set_line_width(cr, 2 * sc);
	if (state == FAILED)
		cairo_set_source_rgba(cr, 0.95, 0.35, 0.38, 0.95);
	else
		cairo_set_source_rgba(cr, 1, 1, 1, 0.38);
	cairo_stroke(cr);

	if (ndots == 0 && state != CHECKING) {
		text_c(cr, "Password", cx, by + bh / 2 + 8 * sc, 22 * sc, 0, 1, 1, 1, 0.50);
	} else {
		gap = 24 * sc; dotr = 6.5 * sc;
		maxdots = (int)((bw - 70 * sc) / gap);
		n = ndots > maxdots ? maxdots : ndots;
		for (i = 0; i < n; i++) {
			double x = cx - (n - 1) * gap / 2 + i * gap;
			cairo_arc(cr, x, by + bh / 2, dotr, 0, 2 * M_PI);
			cairo_set_source_rgba(cr, 1, 1, 1, 0.95);
			cairo_fill(cr);
		}
	}

	if (state == FAILED)
		text_c(cr, "Wrong password", cx, by + bh + 42 * sc, 22 * sc, 0, 1, 0.55, 0.58, 0.95);
	else if (state == CHECKING)
		text_c(cr, "Checking...", cx, by + bh + 42 * sc, 22 * sc, 0, 1, 1, 1, 0.75);
}

static void
draw(void)
{
	cairo_t *cr = cairo_create(buf);
	int i;

	cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE);
	cairo_set_source_surface(cr, bg, 0, 0);
	cairo_paint(cr);
	cairo_set_operator(cr, CAIRO_OPERATOR_OVER);
	for (i = 0; i < nscreens; i++)
		draw_ui(cr, screens[i]);
	cairo_destroy(cr);

	cr = cairo_create(wsurf);
	cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE);
	cairo_set_source_surface(cr, buf, 0, 0);
	cairo_paint(cr);
	cairo_destroy(cr);
	cairo_surface_flush(wsurf);
	XFlush(dpy);
}

/* ── authentication ────────────────────────────────────── */

static int
pam_conv_fn(int n, const struct pam_message **msg, struct pam_response **resp, void *data)
{
	struct pam_response *r = calloc(n, sizeof *r);
	int i;

	if (!r)
		return PAM_BUF_ERR;
	for (i = 0; i < n; i++) {
		if (msg[i]->msg_style == PAM_PROMPT_ECHO_OFF ||
		    msg[i]->msg_style == PAM_PROMPT_ECHO_ON) {
			r[i].resp = strdup((const char *)data);
			if (!r[i].resp) {
				while (i-- > 0)
					free(r[i].resp);
				free(r);
				return PAM_BUF_ERR;
			}
		}
	}
	*resp = r;
	return PAM_SUCCESS;
}

static int
authenticate(void)
{
	struct pam_conv conv = { pam_conv_fn, passwd };
	pam_handle_t *h = NULL;
	int rc = pam_start(pam_service, username, &conv, &h);

	if (rc == PAM_SUCCESS) {
		rc = pam_authenticate(h, 0);
		if (rc == PAM_SUCCESS)
			pam_setcred(h, PAM_REFRESH_CRED);
	}
	if (h)
		pam_end(h, rc);
	return rc == PAM_SUCCESS;
}

static void
wipe(void)
{
	explicit_bzero(passwd, sizeof passwd);
	plen = ndots = 0;
}

/* Returns 1 when the screen should be unlocked */
static int
handle_key(XKeyEvent *ev, XIC xic)
{
	char kb[64];
	KeySym ks = NoSymbol;
	Status st;
	int n;

	if (xic)
		n = Xutf8LookupString(xic, ev, kb, sizeof kb - 1, &ks, &st);
	else
		n = XLookupString(ev, kb, sizeof kb - 1, &ks, NULL);
	if (n < 0)
		n = 0;
	kb[n] = '\0';

	if (ks >= XK_KP_0 && ks <= XK_KP_9)
		ks = (ks - XK_KP_0) + XK_0;

	switch (ks) {
	case XK_Return:
	case XK_KP_Enter:
		if (ndots == 0)
			return 0;
		state = CHECKING;
		draw();
		XSync(dpy, False);
		if (authenticate()) {
			wipe();
			return 1;
		}
		wipe();
		state = FAILED;
		failed_at = time(NULL);
		return 0;
	case XK_Escape:
		wipe();
		state = IDLE;
		return 0;
	case XK_BackSpace:
		if (plen > 0) {
			while (plen > 0 && (passwd[plen - 1] & 0xC0) == 0x80)
				passwd[--plen] = '\0';
			passwd[--plen] = '\0';
			ndots--;
		}
		state = IDLE;
		return 0;
	default:
		break;
	}

	if (n > 0 && !iscntrl((unsigned char)kb[0]) && plen + n < PASS_MAX - 1) {
		int i;
		memcpy(passwd + plen, kb, n);
		plen += n;
		passwd[plen] = '\0';
		for (i = 0; i < n; i++)
			if (((unsigned char)kb[i] & 0xC0) != 0x80)
				ndots++;
		state = IDLE;
	}
	return 0;
}

/* ── main ──────────────────────────────────────────────── */

static int
compositor_running(void)
{
	char name[32];

	snprintf(name, sizeof name, "_NET_WM_CM_S%d", scr);
	return XGetSelectionOwner(dpy, XInternAtom(dpy, name, False)) != None;
}

/* ~/.config/dwm-tudor/lock-opacity holds one number, 0-100 */
static int
opacity_from_file(void)
{
	const char *xdg = getenv("XDG_CONFIG_HOME"), *home = getenv("HOME");
	char path[512];
	FILE *f;
	int v = -1;

	if (xdg && *xdg)
		snprintf(path, sizeof path, "%s/dwm-tudor/lock-opacity", xdg);
	else if (home && *home)
		snprintf(path, sizeof path, "%s/.config/dwm-tudor/lock-opacity", home);
	else
		return -1;
	if ((f = fopen(path, "r"))) {
		if (fscanf(f, "%d", &v) != 1)
			v = -1;
		fclose(f);
	}
	return v;
}

static void
usage(void)
{
	fprintf(stderr, "usage: dwm-lock [-n] [--detach] [-d wallpaper-dir] [-o opacity-percent]\n");
	exit(1);
}

int
main(int argc, char **argv)
{
	const char *dir = NULL;
	int opct = -1;
	char defdir[1024], lockpath[512], *wall;
	int nofork = 0, detach = 0, lfd, i, nxi = 0, xfd;
	struct passwd *pw;
	XSetWindowAttributes wa;
	XineramaScreenInfo *xi = NULL;
	XIM xim = NULL;
	XIC xic = NULL;
	Cursor cur;
	Pixmap pm;
	XColor black;
	static char nodata[1] = { 0 };
	time_t last_sec = 0;
	const char *rt;

	for (i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "-n"))
			nofork = 1;
		else if (!strcmp(argv[i], "--detach"))
			detach = 1;
		else if (!strcmp(argv[i], "-d") && i + 1 < argc)
			dir = argv[++i];
		else if (!strcmp(argv[i], "-o") && i + 1 < argc)
			opct = atoi(argv[++i]);
		else
			usage();
	}

	setlocale(LC_ALL, "");
	srand((unsigned)(time(NULL) ^ (getpid() << 8)));

	pw = getpwuid(getuid());
	if (pw)
		snprintf(username, sizeof username, "%s", pw->pw_name);
	else
		die("cannot find the current user");

	/* Pick a PAM service that exists: a missing service falls back to the "other"
	 * stack, which usually denies everything and would lock you out. */
	if (access("/etc/pam.d/dwm-lock", R_OK) == 0)
		pam_service = "dwm-lock";
	else if (access("/etc/pam.d/login", R_OK) == 0)
		pam_service = "login";
	else
		die("no usable PAM service (/etc/pam.d/dwm-lock or login) - not locking");

	if (!dir) {
		const char *home = getenv("HOME");
		if (!home || !*home)
			home = pw->pw_dir;
		snprintf(defdir, sizeof defdir, "%s/Pictures/backgrounds", home);
		dir = defdir;
	}

	if (detach) {                         /* let the caller (rofi) exit before we grab input */
		pid_t p = fork();
		if (p < 0)
			die("fork failed");
		if (p > 0)
			_exit(0);
		setsid();
		detach_stdio();
		usleep(250000);                   /* let rofi finish closing */
		nofork = 1;
	}

	/* one locker at a time */
	rt = getenv("XDG_RUNTIME_DIR");
	snprintf(lockpath, sizeof lockpath, "%s/dwm-lock-%u.lock", rt && *rt ? rt : "/tmp", getuid());
	lfd = open(lockpath, O_CREAT | O_RDWR, 0600);
	if (lfd >= 0 && flock(lfd, LOCK_EX | LOCK_NB) < 0 && errno == EWOULDBLOCK)
		return 0;                         /* already locked */

	XSetLocaleModifiers("@im=none");
	if (!(dpy = XOpenDisplay(NULL)))
		die("cannot open display");
	scr = DefaultScreen(dpy);
	root = RootWindow(dpy, scr);
	W = DisplayWidth(dpy, scr);
	H = DisplayHeight(dpy, scr);

	if (XineramaIsActive(dpy) && (xi = XineramaQueryScreens(dpy, &nxi)) && nxi > 0) {
		for (i = 0; i < nxi && i < MAX_SCREENS; i++) {
			screens[i].x = xi[i].x_org; screens[i].y = xi[i].y_org;
			screens[i].w = xi[i].width; screens[i].h = xi[i].height;
		}
		nscreens = i;
	} else {
		screens[0] = (Rect){ 0, 0, W, H };
		nscreens = 1;
	}
	if (xi)
		XFree(xi);

	/* translucent background only when a compositor can blend it, otherwise opaque */
	if (opct < 0)
		opct = opacity_from_file();
	if (opct < 0)
		opct = 45;
	if (opct > 100)
		opct = 100;
	bg_opacity = opct / 100.0;
	vis = DefaultVisual(dpy, scr);
	depth = DefaultDepth(dpy, scr);
	cmap = DefaultColormap(dpy, scr);
	if (opct < 100 && compositor_running()) {
		XVisualInfo vi;
		if (XMatchVisualInfo(dpy, scr, 32, TrueColor, &vi)) {
			vis = vi.visual;
			depth = 32;
			cmap = XCreateColormap(dpy, root, vis, AllocNone);
			use_argb = 1;
		}
	}

	wa.override_redirect = True;
	wa.background_pixel = use_argb ? 0 : BlackPixel(dpy, scr);
	wa.border_pixel = 0;
	wa.colormap = cmap;
	wa.event_mask = ExposureMask | KeyPressMask | VisibilityChangeMask;
	win = XCreateWindow(dpy, root, 0, 0, W, H, 0, depth, InputOutput, vis,
	                    CWOverrideRedirect | CWBackPixel | CWBorderPixel | CWColormap | CWEventMask, &wa);
	{   /* lets the compositor config (picom) recognise this window */
		XClassHint ch = { "dwm-lock", "dwm-lock" };
		XSetClassHint(dpy, win, &ch);
	}

	memset(&black, 0, sizeof black);
	pm = XCreateBitmapFromData(dpy, root, nodata, 1, 1);
	cur = XCreatePixmapCursor(dpy, pm, pm, &black, &black, 0, 0);
	XFreePixmap(dpy, pm);
	XDefineCursor(dpy, win, cur);

	xim = XOpenIM(dpy, NULL, NULL, NULL);
	if (xim)
		xic = XCreateIC(xim, XNInputStyle, XIMPreeditNothing | XIMStatusNothing,
		                XNClientWindow, win, XNFocusWindow, win, NULL);

	/* Grab the keyboard on the root window BEFORE showing anything: if another program still
	 * holds it (rofi closing), we just wait up to 5 s and the desktop stays visible instead of
	 * turning into a black screen. */
	for (i = 0; i < 500; i++) {
		if (XGrabKeyboard(dpy, root, False, GrabModeAsync, GrabModeAsync, CurrentTime) == GrabSuccess)
			break;
		usleep(10000);
	}
	if (i == 500)
		die("cannot grab the keyboard (another program holds it) - not locking");
	for (i = 0; i < 100; i++) {
		if (XGrabPointer(dpy, root, False, ButtonPressMask | ButtonReleaseMask | PointerMotionMask,
		                 GrabModeAsync, GrabModeAsync, None, cur, CurrentTime) == GrabSuccess)
			break;
		usleep(10000);
	}

	XMapRaised(dpy, win);
	XSync(dpy, False);
	/* we own the grab now, so moving it to our window (to receive the key events) cannot fail */
	XGrabKeyboard(dpy, win, False, GrabModeAsync, GrabModeAsync, CurrentTime);

	buf = cairo_image_surface_create(use_argb ? CAIRO_FORMAT_ARGB32 : CAIRO_FORMAT_RGB24, W, H);
	wsurf = cairo_xlib_surface_create(dpy, win, vis, W, H);
	wall = random_wallpaper(dir);
	build_bg(wall);
	free(wall);
	draw();
	XSync(dpy, False);

	if (!nofork) {                        /* locked and drawn: let the caller continue */
		pid_t p = fork();
		if (p < 0)
			die("fork failed");
		if (p > 0)
			_exit(0);
		setsid();
		/* keep the X connection (xfd), drop everything else inherited */
		{
			int xc = ConnectionNumber(dpy), fd;
			fd = open("/dev/null", O_RDWR);
			if (fd >= 0) { dup2(fd, 0); dup2(fd, 1); if (fd > 2) close(fd); }
			for (fd = 3; fd < 256; fd++)
				if (fd != xc && fd != lfd)
					close(fd);
		}
	}

	xfd = ConnectionNumber(dpy);
	for (;;) {
		fd_set fds;
		struct timespec ts;
		struct timeval tv;
		int dirty = 0, unlock = 0;
		long ms;

		clock_gettime(CLOCK_REALTIME, &ts);
		ms = 1000 - ts.tv_nsec / 1000000;
		tv.tv_sec = 0;
		tv.tv_usec = ms * 1000;
		FD_ZERO(&fds);
		FD_SET(xfd, &fds);
		if (!XPending(dpy))
			select(xfd + 1, &fds, NULL, NULL, &tv);

		while (XPending(dpy)) {
			XEvent ev;
			XNextEvent(dpy, &ev);
			if (XFilterEvent(&ev, None))
				continue;
			switch (ev.type) {
			case Expose:
				dirty = 1;
				break;
			case VisibilityNotify:
				if (ev.xvisibility.state != VisibilityUnobscured)
					XRaiseWindow(dpy, win);
				break;
			case KeyPress:
				if (handle_key(&ev.xkey, xic))
					unlock = 1;
				dirty = 1;
				break;
			}
			if (unlock)
				break;
		}
		if (unlock)
			break;

		if (state == FAILED && time(NULL) - failed_at >= 3)
			state = IDLE;
		if (dirty || time(NULL) != last_sec) {
			draw();
			last_sec = time(NULL);
		}
	}

	XUngrabKeyboard(dpy, CurrentTime);
	XUngrabPointer(dpy, CurrentTime);
	XDestroyWindow(dpy, win);
	XCloseDisplay(dpy);
	return 0;
}
