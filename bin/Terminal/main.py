#!/usr/bin/env python3
"""NeedForTerminal: an endless pseudo-3D racer for the terminal.

Flow:     Loading (RAM fill and defrag)  ->  Map select  ->  Mode select  ->  Play

Controls:
  Loading     Q quit
  Map select  W/S or Up/Down choose, Enter select, Q quit
  Mode select W/S or Up/Down choose, Enter start, B or Esc back, Q quit
  Racing     Beat the AI rival over 600m. Bumping the rival costs you speed.
  Driving     A/D or Left/Right steer, W/S or Up/Down speed, P pause,
              R retry after a crash, M map select, Q quit

The track never ends. Each map lasts a few hundred metres before the
scenery moves on to the next map. Racing mode is a 600m sprint against an
AI rival with rubber-banded pace; bumping the rival costs you speed.
Needs a real terminal (curses), a UTF-8 locale and ideally a 256-colour
terminal. Windows: pip install windows-curses
"""
import curses
import locale
import math
import random
import time

GAME_TITLE = "N E E D   F O R   T E R M I N A L"
MIN_W, MIN_H = 50, 20
PLAYER_W, PLAYER_H = 15, 8
BLOCK = "\u2580"                  # upper half block: two pixels per cell
BIOME_LENGTH = 800                # metres of track before the scenery moves on
SPACING = 1.25                    # min gap between cars, as a multiple of car size
RACE_LENGTH = 600                 # metres in a racing-mode sprint
FPS = 30                          # target frame rate

# Player car is orange, which no map uses for its road, rumble strips or grass.
PLAYER_BODY = (255, 120, 0)
HUD_FG, HUD_BG = (255, 220, 80), (25, 25, 35)

BIOMES = [
    {
        "name": "Coastal Highway",
        "sky": [(70, 150, 230), (120, 190, 245), (180, 220, 250),
                (250, 220, 160), (255, 170, 110)],
        "hill": (30, 90, 50),
        "grass": ((70, 170, 80), (55, 140, 65)),
        "road": ((95, 95, 100), (82, 82, 88)),
        "rum": ((220, 40, 40), (245, 245, 245)),
        "dash": (250, 250, 210),
        "cars": [(40, 110, 235), (250, 210, 30), (235, 80, 220), (40, 220, 230)],
        "traffic": 0.4, "curve": 0.5,
    },
    {
        "name": "Desert Canyon",
        "sky": [(90, 140, 220), (160, 190, 235), (240, 200, 150),
                (250, 150, 80), (200, 90, 50)],
        "hill": (150, 90, 50),
        "grass": ((214, 170, 100), (196, 150, 84)),
        "road": ((70, 60, 55), (60, 50, 47)),
        "rum": ((250, 250, 250), (160, 40, 40)),
        "dash": (250, 230, 120),
        "cars": [(40, 110, 235), (60, 220, 90), (235, 80, 220), (40, 220, 230)],
        "traffic": 0.6, "curve": 0.9,
    },
    {
        "name": "Night City",
        "sky": [(4, 4, 20), (15, 10, 40), (40, 15, 70),
                (90, 20, 90), (150, 30, 110)],
        "hill": (20, 15, 35),
        "grass": ((40, 20, 60), (30, 15, 48)),
        "road": ((45, 50, 60), (38, 42, 52)),
        "rum": ((255, 40, 160), (40, 230, 255)),
        "dash": (255, 240, 120),
        "cars": [(60, 255, 120), (255, 230, 40), (255, 60, 120), (60, 200, 255)],
        "traffic": 0.9, "curve": 0.7,
    },
    {
        "name": "Mountain Pass",
        "sky": [(40, 70, 140), (90, 130, 190), (200, 220, 240),
                (230, 235, 245), (180, 200, 220)],
        "hill": (60, 80, 90),
        "grass": ((235, 240, 245), (205, 215, 225)),
        "road": ((80, 80, 85), (70, 70, 76)),
        "rum": ((230, 40, 40), (245, 245, 245)),
        "dash": (255, 250, 200),
        "cars": [(40, 110, 235), (250, 210, 30), (60, 220, 90), (235, 80, 220)],
        "traffic": 1.0, "curve": 1.3,
    },
]

# ---------- car sprites ----------
CAR_ART = [
    "...ddddddddd...",
    "..dwwwwwwwwwd..",
    ".dwwwwwwwwwwwd.",
    "rrrbbbbbbbbbrrr",
    "rrbbbbbbbbbbbrr",
    "bbbbbbbbbbbbbbb",
    "kkbbbbbbbbbbbkk",
    ".kk.kkkkkkk.kk.",
]


def car_pal(body):
    dark = tuple(int(c * 0.45) for c in body)
    return {"d": dark, "w": (70, 120, 160), "r": (255, 70, 50),
            "b": body, "k": (20, 20, 22)}


PLAYER_PAL = car_pal(PLAYER_BODY)
RIVAL_BODY = (240, 240, 245)
RIVAL_PAL = car_pal(RIVAL_BODY)
BIOME_PALS = [[car_pal(c) for c in b["cars"]] for b in BIOMES]

# ---------- half-block logo (pixel font, 5x5 glyphs + 1 blank row) ----------
GLYPHS = {
    "N": ["#   #", "##  #", "# # #", "#  ##", "#   #"],
    "E": ["#####", "#    ", "#### ", "#    ", "#####"],
    "D": ["#### ", "#   #", "#   #", "#   #", "#### "],
    "F": ["#####", "#    ", "#### ", "#    ", "#    "],
    "O": [" ### ", "#   #", "#   #", "#   #", " ### "],
    "R": ["#### ", "#   #", "#### ", "#  # ", "#   #"],
    "T": ["#####", "  #  ", "  #  ", "  #  ", "  #  "],
    "M": ["#   #", "## ##", "# # #", "#   #", "#   #"],
    "I": ["#####", "  #  ", "  #  ", "  #  ", "#####"],
    "A": [" ### ", "#   #", "#####", "#   #", "#   #"],
    "L": ["#    ", "#    ", "#    ", "#    ", "#####"],
}


def logo_pixels(text):
    rows = [""] * 6
    for ch in text:
        for r in range(6):
            if ch == " ":
                rows[r] += "   "
            else:
                glyph = GLYPHS[ch][r] if r < 5 else " " * 5
                rows[r] += glyph + " "
    return [row.rstrip() for row in rows]


LOGO_PX = logo_pixels("NEED FOR") + ["", ""] + logo_pixels("TERMINAL")   # 14 pixel rows
LOGO_PX_W = max(len(r) for r in LOGO_PX)

# ---------- colour plumbing ----------
BASIC8 = [(0, 0, 0), (205, 0, 0), (0, 205, 0), (205, 205, 0),
          (0, 0, 238), (205, 0, 205), (0, 205, 205), (229, 229, 229)]
PAIRS = {}


def term_color(rgb):
    if curses.COLORS >= 256:
        r, g, b = (round(c / 255 * 5) for c in rgb)
        return 16 + 36 * r + 6 * g + b
    return min(range(8), key=lambda i: sum((a - b) ** 2 for a, b in zip(BASIC8[i], rgb)))


def attr_for(fg, bg):
    """Return a curses attribute for a foreground/background RGB pair.
    Pairs are keyed on the terminal's colour index and cached for the whole
    session, so steady-state frames reuse pairs instead of re-initialising
    them (which caused flicker and wasted work)."""
    fi, bi = term_color(fg), term_color(bg)
    key = (fi, bi)
    pair = PAIRS.get(key)
    if pair is None:
        if len(PAIRS) + 1 >= curses.COLOR_PAIRS:
            # Pool is full: reuse an existing pair with the same background.
            for (fi2, bi2), p2 in PAIRS.items():
                if bi2 == bi:
                    return curses.color_pair(p2)
            return 0
        pair = len(PAIRS) + 1
        curses.init_pair(pair, fi, bi)
        PAIRS[key] = pair
    return curses.color_pair(pair)


def sky_color(u, stops):
    pos = u * (len(stops) - 1)
    i = min(int(pos), len(stops) - 2)
    f = pos - i
    a, b = stops[i], stops[i + 1]
    return tuple(int(a[k] + (b[k] - a[k]) * f) for k in range(3))


def invert(rgb):
    return tuple(255 - c for c in rgb)


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def scale(g):
    return 0.25 + 0.75 * g


def put(scr, y, x, text, attr, w, h):
    if y < 0 or y >= h or x < 0 or x >= w:
        return
    try:
        scr.addstr(y, x, text[:w - x], attr)
    except curses.error:
        pass


def hud_bar(scr, text, w, h):
    put(scr, 0, 0, text.ljust(w - 1), attr_for(HUD_FG, HUD_BG), w, h)


def small_terminal(scr, w, h):
    scr.erase()
    put(scr, 0, 0, f"Enlarge terminal: {w}x{h} (need {MIN_W}x{MIN_H}). Q quits.", 0, w, h)
    scr.refresh()


# ---------- game state ----------
class Game:
    def __init__(self, traffic=True, start=0):
        self.start = start                # map the run begins on
        self.score = 0
        self.dodged = 0
        self.speed = 3
        self.scroll = 0.0
        self.distance = 0.0
        self.curve = 0.0
        self.curve_target = 0.0
        self.px = 0.0
        self.traffic_mult = 1.0 if traffic else 0.0
        self.enemies = []                 # [lane, z, palette_index]; z 1=horizon, 0=player
        self.over = False
        self.paused = False
        # racing mode
        self.race = False
        self.race_dist = 6.0              # rival starts a few metres ahead
        self.rival_px = 0.35              # ...in a different lane
        self.rival_speed = 5.0
        self.race_over = False
        self.race_won = False
        self.bump_cooldown = 0.0

    @property
    def biome_index(self):
        return (self.start + int(self.distance // BIOME_LENGTH)) % len(BIOMES)

    @property
    def biome(self):
        return BIOMES[self.biome_index]

    @property
    def pal(self):
        return BIOME_PALS[self.biome_index]

    def ground_geom(self, g, pw):
        hw = max(2.0, g * pw * 0.36)
        cen = pw / 2 + self.curve * pw * 0.25 * (1 - g) ** 2
        return cen, hw

    def player_cx(self, pw):
        cen, hw = self.ground_geom(1.0, pw)
        return cen + self.px * hw

    def spacing_ok(self, g_new, PH):
        """True if a car at ground fraction g_new keeps at least SPACING x its
        own size from every existing car."""
        K = PH - 1 - int(PH * 0.22)
        for _, z, _ in self.enemies:
            g_o = 1 - z
            near, far = max(g_new, g_o), min(g_new, g_o)
            h_near = max(2, round(PLAYER_H * scale(near)))
            gap = (near - far) * K - h_near
            if gap < SPACING * h_near:
                return False
        return True

    def step(self, pw, PH, dt=1.0):
        B = self.biome
        self.scroll += 0.5 * self.speed * dt
        self.distance += self.speed / 10 * dt
        if random.random() < 0.01 * dt:
            self.curve_target = random.uniform(-B["curve"], B["curve"])
        self.curve += (self.curve_target - self.curve) * min(1.0, 0.03 * dt)
        self.px -= self.curve * 0.02 * self.speed / 3 * dt

        for e in self.enemies:
            e[1] -= 0.008 * self.speed * dt
        still = []
        for e in self.enemies:
            if e[1] <= 0:
                self.dodged += 1
                self.score += 10 * self.speed
            else:
                still.append(e)
        self.enemies = still

        if random.random() < (0.015 + 0.01 * self.speed) * B["traffic"] * self.traffic_mult * dt:
            if self.spacing_ok(0.0, PH):
                lane = random.uniform(-0.7, 0.7)
                self.enemies.append([lane, 1.0, random.randrange(len(self.pal))])

        self.score += self.speed * dt
        if self.race:
            self._race_step(pw, dt)
        self.check_crash(pw)

    def _race_step(self, pw, dt):
        """Advance the AI rival: rubber-banded pace, gentle lane drift, and
        bump physics when the two cars overlap."""
        gap = self.distance - self.race_dist
        target = clamp(5.5 + gap * 0.03, 3.5, 8.0)
        self.rival_speed += (target - self.rival_speed) * min(1.0, 0.05 * dt)
        self.race_dist += self.rival_speed / 10 * dt
        self.rival_px = clamp(self.rival_px + random.uniform(-0.02, 0.02) * dt
                              - self.rival_px * 0.01 * dt, -0.7, 0.7)
        self.bump_cooldown = max(0.0, self.bump_cooldown - dt)

        rel = self.race_dist - self.distance          # >0: rival ahead
        if abs(rel) < 6.0:
            cen, hw = self.ground_geom(1.0, pw)
            rival_cx = cen + self.rival_px * hw
            if abs(rival_cx - self.player_cx(pw)) < PLAYER_W * 0.8:
                if self.bump_cooldown <= 0.0:
                    self.speed = max(1, self.speed - 2)
                    self.rival_speed += 1.0
                    self.bump_cooldown = 30.0   # ~1s at 30fps
                # push the cars apart sideways
                push = 0.03 * dt * (1 if self.px >= self.rival_px else -1)
                self.px = clamp(self.px + push, -1.0, 1.0)
                self.rival_px = clamp(self.rival_px - push, -0.8, 0.8)

        if not self.race_over:
            if self.distance >= RACE_LENGTH:
                self.race_over, self.race_won = True, True
            elif self.race_dist >= RACE_LENGTH:
                self.race_over, self.race_won = True, False

    def check_crash(self, pw):
        cen, hw = self.ground_geom(1.0, pw)
        pcx = self.player_cx(pw)
        if pcx - PLAYER_W / 2 < cen - hw or pcx + PLAYER_W / 2 > cen + hw:
            self.over = True
            return
        for lane, z, _ in self.enemies:
            if z < 0.04:
                g = 1 - z
                ecen, ehw = self.ground_geom(g, pw)
                ex = ecen + lane * ehw
                ew = max(3, round(PLAYER_W * scale(g)))
                if abs(ex - pcx) < (ew + PLAYER_W) / 2:
                    self.over = True
                    return


# ---------- attract mode: an AI car driving behind the menus ----------
class Attract:
    def __init__(self, start=0):
        self.start = start
        self.game = self._new()

    def _new(self):
        g = Game(traffic=False, start=self.start)
        g.speed = 5
        return g

    def set_start(self, start):
        if start != self.start:
            self.start = start
            self.game = self._new()

    def update(self, w, h):
        g = self.game
        if g.over:
            self.game = g = self._new()
        g.px = clamp(g.px + 0.02 * g.curve - 0.03 * g.px, -0.8, 0.8)
        g.step(w - 1, 2 * (h - 1))


# ---------- rendering to a pixel framebuffer ----------
def draw_sprite(fb, pw, PH, cx, bottom_y, w, h, art, pal):
    x0 = round(cx - w / 2)
    y0 = bottom_y - h + 1
    for dy in range(h):
        Y = y0 + dy
        if not 0 <= Y < PH:
            continue
        sy = dy * len(art) // h
        for dx in range(w):
            ch = art[sy][dx * len(art[0]) // w]
            if ch == "." or ch not in pal:
                continue
            X = x0 + dx
            if 0 <= X < pw:
                fb[Y][X] = pal[ch]


def build_frame(game, pw, PH):
    L = game.biome
    hz = int(PH * 0.22)
    hills = []
    for x in range(pw):
        wave = 0.5 + 0.5 * math.sin(x * 0.09 + game.curve * 2.0)
        wave += 0.3 * math.sin(x * 0.23 + 1.3)
        hills.append(hz - int(PH * 0.05 + PH * 0.05 * wave))

    fb = []
    for y in range(PH):
        if y < hz:
            c = sky_color(y / max(1, hz), L["sky"])
            row = [L["hill"] if y >= hills[x] else c for x in range(pw)]
        else:
            g = max(0.02, (y - hz) / max(1, PH - 1 - hz))
            cen, hw = game.ground_geom(g, pw)
            stripe = int(game.scroll + 4 / (g + 0.05)) % 2
            rum = max(1.0, hw * 0.12)
            grass = L["grass"][stripe]
            road = L["road"][stripe]
            rumc = L["rum"][stripe]
            row = []
            for x in range(pw):
                if x < cen - hw or x > cen + hw:
                    col = grass
                elif abs(x - (cen - hw)) <= rum or abs(x - (cen + hw)) <= rum:
                    col = rumc
                elif abs(x - cen) < max(0.6, hw * 0.03) and stripe == 0:
                    col = L["dash"]
                else:
                    col = road
                row.append(col)
        fb.append(row)

    if game.race:
        rel = game.race_dist - game.distance          # >0: rival ahead
        if abs(rel) < 40.0:
            g = clamp(1.0 - rel / 40.0, 0.15, 1.0)
            bottom = hz + int(g * (PH - 1 - hz))
            rcen, rhw = game.ground_geom(g, pw)
            s = scale(g)
            draw_sprite(fb, pw, PH, rcen + game.rival_px * rhw, bottom,
                        max(3, round(PLAYER_W * s)), max(2, round(PLAYER_H * s)),
                        CAR_ART, RIVAL_PAL)

    for lane, z, pal_i in sorted(game.enemies, key=lambda e: -e[1]):
        g = 1 - z
        bottom = hz + int(g * (PH - 1 - hz))
        ecen, ehw = game.ground_geom(g, pw)
        s = scale(g)
        draw_sprite(fb, pw, PH, ecen + lane * ehw, bottom,
                    max(3, round(PLAYER_W * s)), max(2, round(PLAYER_H * s)),
                    CAR_ART, game.pal[pal_i])

    draw_sprite(fb, pw, PH, game.player_cx(pw), PH - 2,
                PLAYER_W, PLAYER_H, CAR_ART, PLAYER_PAL)
    return fb


def draw_logo(fb, pw, PH, top_pixel):
    """Draw the logo by inverting the colour of each logo pixel against the scene."""
    x0 = max(0, (pw - LOGO_PX_W) // 2)
    for i, row in enumerate(LOGO_PX):
        Y = top_pixel + i
        if not 0 <= Y < PH:
            continue
        for j, ch in enumerate(row):
            X = x0 + j
            if ch == "#" and 0 <= X < pw:
                fb[Y][X] = invert(fb[Y][X])


def reset_pairs():
    """Forget all cached colour pairs. Called on map/mode transitions so the
    pair pool is not exhausted by accumulated palettes across maps."""
    PAIRS.clear()


def draw_fb(scr, fb, w, h):
    """Paint the pixel framebuffer into the terminal, two pixels per cell."""
    pw = w - 1
    for r in range(h - 1):
        top, bot = fb[2 * r], fb[2 * r + 1]
        x = 0
        while x < pw:
            fg, bg = top[x], bot[x]
            j = x + 1
            while j < pw and top[j] == fg and bot[j] == bg:
                j += 1
            if fg == bg:
                text, attr = " " * (j - x), attr_for(bg, bg)
            else:
                text, attr = BLOCK * (j - x), attr_for(fg, bg)
            put(scr, r + 1, x, text, attr, w, h)
            x = j


def draw_scene(scr, attract, w, h, logo=False):
    scr.erase()
    fb = build_frame(attract.game, w - 1, 2 * (h - 1))
    if logo:
        draw_logo(fb, w - 1, 2 * (h - 1), 0)
    draw_fb(scr, fb, w, h)
    return fb


def label(scr, fb, y, text, fg, w, h, x=None):
    """Bold text drawn over the scene, using the pixel behind it as background."""
    if not 1 <= y < h:
        return
    bot = fb[2 * (y - 1) + 1]
    if x is None:
        x = max(0, (w - len(text)) // 2)
    for i, ch in enumerate(text):
        cx = x + i
        if 0 <= cx < w - 1 and ch != " ":
            put(scr, y, cx, ch, attr_for(fg, bot[cx]) | curses.A_BOLD, w, h)


def cell(scr, fb, y, x, ch, fg, w, h):
    """One coloured character over the scene (used for memory blocks)."""
    if not (1 <= y < h and 0 <= x < w - 1):
        return
    bot = fb[2 * (y - 1) + 1]
    put(scr, y, x, ch, attr_for(fg, bot[x]) | curses.A_BOLD, w, h)


def logo_fits(w, h):
    return w >= LOGO_PX_W + 4 and h >= 22


def draw_game(scr, fb, game, w, h):
    scr.erase()
    if game.race:
        rel = game.race_dist - game.distance
        pos = "P1" if rel <= 0 else "P2"
        gap = abs(rel)
        hud_bar(scr, f" {game.biome['name']}  RACE {min(int(game.distance), RACE_LENGTH):03d}/{RACE_LENGTH}m  "
                     f"{pos}  GAP {gap:04.1f}m  SPEED {game.speed:02d}  "
                     f"A/D steer  W/S speed  P pause  M maps  Q quit ", w, h)
    else:
        mode = "TRAFFIC" if game.traffic_mult else "EMPTY ROAD"
        hud_bar(scr, f" {game.biome['name']}  {mode}  DISTANCE {int(game.distance):05d}m  "
                     f"SCORE {game.score:06.0f}  SPEED {game.speed:02d}  "
                     f"A/D steer  W/S speed  P pause  M maps  Q quit ", w, h)
    draw_fb(scr, fb, w, h)

    if game.over:
        lines = ["*** CRASH! ***", f"Distance {int(game.distance)}m   Score {game.score}",
                 "R = retry   M = maps   Q = quit"]
    elif game.race and game.race_over:
        if game.race_won:
            lines = ["*** YOU WIN! ***", f"You took the flag at {RACE_LENGTH}m",
                     "R = retry   M = maps   Q = quit"]
        else:
            lines = ["*** RIVAL WINS ***", f"The rival took the flag at {RACE_LENGTH}m",
                     "R = retry   M = maps   Q = quit"]
    elif game.paused:
        lines = ["PAUSED", "P to resume"]
    else:
        lines = []
    top_line = h // 2 - len(lines) // 2
    for k, text in enumerate(lines):
        label(scr, fb, top_line + k, text, (255, 255, 255), w, h)
    scr.refresh()


# ---------- 1. loading: fill RAM chunks, then defragment them ----------
MEM_ROWS, MEM_COLS = 4, 32
MEM_COLORS = [(255, 120, 0), (40, 110, 235), (250, 210, 30),
              (60, 220, 90), (235, 80, 220), (80, 220, 240)]
FILL_SECONDS, DEFRAG_SECONDS = 2.0, 2.0


def loading_screen(scr):
    """Fill a RAM grid with chunks, then defragment it. Returns False on Q."""
    attract = Attract(0)
    memory = [None] * (MEM_ROWS * MEM_COLS)   # None = free, else a colour index
    start = time.monotonic()
    total = FILL_SECONDS + DEFRAG_SECONDS
    while True:
        h, w = scr.getmaxyx()
        if h < MIN_H or w < MIN_W:
            small_terminal(scr, w, h)
            if scr.getch() in (ord("q"), ord("Q")):
                return False
            time.sleep(0.05)
            continue

        t = time.monotonic() - start
        if t < FILL_SECONDS:
            phase = "Allocating RAM chunks..."
            target = int(len(memory) * 0.6 * t / FILL_SECONDS)
            used = sum(v is not None for v in memory)
            for _ in range(max(1, (target - used) // 2 + 1)):
                free = [i for i, v in enumerate(memory) if v is None]
                if used < target and free:
                    memory[random.choice(free)] = random.randrange(len(MEM_COLORS))
                    used += 1
        elif t < total:
            phase = "Defragmenting memory..."
            for _ in range(3):
                free = next((i for i, v in enumerate(memory) if v is None), None)
                used = next((i for i in range(len(memory) - 1, -1, -1)
                             if memory[i] is not None), None)
                if free is not None and used is not None and used > free:
                    memory[free], memory[used] = memory[used], None
        else:
            phase = "Ready!"

        attract.update(w, h)
        logo = logo_fits(w, h)
        fb = draw_scene(scr, attract, w, h, logo=logo)

        top = 9 if logo else 2
        label(scr, fb, top, GAME_TITLE, (255, 255, 255), w, h)
        label(scr, fb, top + 1, "MEMORY", (255, 255, 255), w, h)
        gx = max(0, (w - MEM_COLS) // 2)
        for r in range(MEM_ROWS):
            for c in range(MEM_COLS):
                v = memory[r * MEM_COLS + c]
                if v is None:
                    cell(scr, fb, top + 2 + r, gx + c, "\u00b7", (120, 120, 140), w, h)
                else:
                    cell(scr, fb, top + 2 + r, gx + c, "\u2588", MEM_COLORS[v], w, h)
        label(scr, fb, top + 2 + MEM_ROWS + 1, phase, (255, 255, 255), w, h)

        pct = min(1.0, t / total)
        bar_w = min(44, w - 10)
        filled = int(bar_w * pct)
        bar = "[" + "#" * filled + "-" * (bar_w - filled) + "]"
        label(scr, fb, h // 2 + 3, bar, (120, 255, 120), w, h)
        label(scr, fb, h // 2 + 4, f"{int(pct * 100):3d}%", (255, 255, 255), w, h)
        label(scr, fb, h - 2, "Press Q to quit", (255, 255, 255), w, h)
        scr.refresh()

        if scr.getch() in (ord("q"), ord("Q")):
            return False
        if t >= total + 0.4:
            return True
        time.sleep(0.03)


# ---------- 2. map select (HUD) ----------
def map_select(scr, sel):
    """Returns the chosen map index, or None to quit."""
    n = len(BIOMES)
    attract = Attract(sel)
    while True:
        h, w = scr.getmaxyx()
        if h < MIN_H or w < MIN_W:
            small_terminal(scr, w, h)
            if scr.getch() in (ord("q"), ord("Q")):
                return None
            time.sleep(0.05)
            continue

        attract.set_start(sel)
        attract.update(w, h)
        logo = logo_fits(w, h)
        fb = draw_scene(scr, attract, w, h, logo=logo)
        hud_bar(scr, " SELECT MAP   W/S choose   Enter select   Q quit ", w, h)

        first = 9 if logo else 3
        for i, B in enumerate(BIOMES):
            y = first + i * 2
            text = f"> {i + 1}. {B['name']} <" if i == sel else f"  {i + 1}. {B['name']}  "
            label(scr, fb, y, text, (255, 230, 60) if i == sel else (255, 255, 255), w, h)
            # swatch: the map's sky, grass, road, rumble and car colours
            sx = max(0, (w - 40) // 2) + 40 - 12
            for k, col in enumerate([B["sky"][2], B["grass"][0], B["road"][0],
                                     B["rum"][0], B["cars"][0]]):
                cell(scr, fb, y, sx + k * 2, "\u2588", col, w, h)
                cell(scr, fb, y, sx + k * 2 + 1, "\u2588", col, w, h)
        label(scr, fb, first + n * 2 + 1, BIOMES[sel]["name"] + " - the road changes "
              "colour as you drive on.", (120, 220, 255), w, h)
        scr.refresh()

        key = scr.getch()
        if key in (curses.KEY_UP, ord("w"), ord("W")):
            sel = (sel - 1) % n
        elif key in (curses.KEY_DOWN, ord("s"), ord("S")):
            sel = (sel + 1) % n
        elif ord("1") <= key <= ord("9") and key - ord("1") < n:
            return key - ord("1")
        elif key in (10, 13, curses.KEY_ENTER):
            return sel
        elif key in (ord("q"), ord("Q")):
            return None
        time.sleep(0.03)


# ---------- 3. mode select ----------
def mode_select(scr, map_idx):
    """Returns 'traffic', 'empty', 'race', 'back', or None to quit."""
    options = [("START WITH TRAFFIC", "traffic"),
               ("START EMPTY ROAD (no traffic)", "empty"),
               ("RACING MODE (beat the rival, 600m)", "race"),
               ("BACK TO MAP SELECT", "back")]
    sel = 0
    attract = Attract(map_idx)
    while True:
        h, w = scr.getmaxyx()
        if h < MIN_H or w < MIN_W:
            small_terminal(scr, w, h)
            if scr.getch() in (ord("q"), ord("Q")):
                return None
            time.sleep(0.05)
            continue

        attract.set_start(map_idx)
        attract.update(w, h)
        logo = logo_fits(w, h)
        fb = draw_scene(scr, attract, w, h, logo=logo)
        hud_bar(scr, f" MAP: {BIOMES[map_idx]['name']}   SELECT MODE   "
                     f"W/S choose   Enter start   B back   Q quit ", w, h)

        first = 9 if logo else 3
        for i, (text, _) in enumerate(options):
            if i == sel:
                label(scr, fb, first + i * 2, f"> {text} <", (255, 230, 60), w, h)
            else:
                label(scr, fb, first + i * 2, f"  {text}  ", (255, 255, 255), w, h)
        desc = ["Cars come at you. Keep your distance.",
                "Just you and the road. Practise your lines.",
                "600m sprint against an AI rival. Bumping costs you speed. No traffic.",
                "Pick a different map."][sel]
        label(scr, fb, first + len(options) * 2 + 1, desc, (120, 220, 255), w, h)
        scr.refresh()

        key = scr.getch()
        if key in (curses.KEY_UP, ord("w"), ord("W")):
            sel = (sel - 1) % len(options)
        elif key in (curses.KEY_DOWN, ord("s"), ord("S")):
            sel = (sel + 1) % len(options)
        elif key in (ord("b"), ord("B"), 27):
            return "back"
        elif key in (10, 13, curses.KEY_ENTER):
            return options[sel][1]
        elif key in (ord("q"), ord("Q")):
            return None
        time.sleep(0.03)


# ---------- 4. play ----------
def play(scr, mode, map_idx):
    """Drive the track. mode is 'traffic', 'empty' or 'race'.
    Returns 'menu' (back to map select) or 'quit'."""
    def new_game():
        g = Game(mode == "traffic", map_idx)
        if mode == "race":
            g.race = True
            g.speed = 4
        return g

    reset_pairs()
    game = new_game()
    last = time.monotonic()
    while True:
        h, w = scr.getmaxyx()
        if h < MIN_H or w < MIN_W:
            small_terminal(scr, w, h)
            if scr.getch() in (ord("q"), ord("Q")):
                return "quit"
            time.sleep(0.05)
            last = time.monotonic()
            continue

        # drain every pending key so input never lags behind the frame rate
        while True:
            key = scr.getch()
            if key == -1:
                break
            if key in (ord("q"), ord("Q")):
                return "quit"
            elif key in (ord("m"), ord("M")):
                return "menu"
            elif key in (ord("r"), ord("R")) and (game.over or game.race_over):
                game = new_game()
                last = time.monotonic()
            elif key in (ord("p"), ord("P")) and not game.over and not game.race_over:
                game.paused = not game.paused
            elif key in (curses.KEY_LEFT, ord("a"), ord("A")) and not game.paused and not game.over and not game.race_over:
                game.px -= 0.08
            elif key in (curses.KEY_RIGHT, ord("d"), ord("D")) and not game.paused and not game.over and not game.race_over:
                game.px += 0.08
            elif key in (curses.KEY_UP, ord("w"), ord("W")) and not game.race_over:
                game.speed = min(9, game.speed + 1)
            elif key in (curses.KEY_DOWN, ord("s"), ord("S")) and not game.race_over:
                game.speed = max(0, game.speed - 1)

        now = time.monotonic()
        elapsed = now - last
        if not game.over and not game.paused and not game.race_over and elapsed > 0:
            # dt is measured in units of the original per-frame step, so the
            # speed curve feels the same but is frame-rate independent
            frame_dur = max(0.03, 0.14 - 0.01 * game.speed)
            dt = min(3.0, elapsed / frame_dur)
            game.step(w - 1, 2 * (h - 1), dt=dt)
        last = now

        fb = build_frame(game, w - 1, 2 * (h - 1))
        draw_game(scr, fb, game, w, h)
        # cap the frame rate; sleep the remainder of the frame budget
        spent = time.monotonic() - now
        time.sleep(max(0.001, 1.0 / FPS - spent))


# ---------- flow ----------
def run(scr):
    curses.curs_set(0)
    scr.nodelay(True)
    scr.keypad(True)
    if curses.has_colors():
        curses.start_color()

    if not loading_screen(scr):                       # 1. loading
        return
    map_idx = 0
    while True:
        reset_pairs()
        chosen = map_select(scr, map_idx)              # 2. HUD: select map
        if chosen is None:
            return
        map_idx = chosen
        while True:
            reset_pairs()
            mode = mode_select(scr, map_idx)           # 3. select mode
            if mode is None:
                return
            if mode == "back":
                break
            if play(scr, mode, map_idx) == "quit":     # 4. play
                return
            break                                      # M from play -> map select


def main():
    locale.setlocale(locale.LC_ALL, "")
    curses.wrapper(run)


if __name__ == "__main__":
    main()
