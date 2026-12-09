echo "Starting installation . . ."
RESOURCE_DIR="$HOME/.needforterminal/resources"
mkdir -p "$RESOURCE_DIR/Terminal" "$RESOURCE_DIR/UI"
cd "$RESOURCE_DIR"
echo "writing files . . ."
echo "writing file 1/"
cat <<'EOF' > main.py
import os
import subprocess
import sys

args = sys.argv[1:]
use_ui = sys.argv[0].endswith("ui") or (args and args[0] == "ui")

if use_ui:
    if args and args[0] == "ui":
        args = args[1:]
    target = os.path.expanduser("~/.needforterminal/resources/UI/main.py")
else:
    target = os.path.expanduser("~/.needforterminal/resources/Terminal/main.py")

subprocess.run([sys.executable, target, *args], check=False)
EOF
echo "Writing file 2/"
cat << EOF > UI/main.py
import math
import random
import time
import tkinter as tk

WIDTH, HEIGHT = 1000, 700
PIXEL = 4
PW, PH = WIDTH // PIXEL, HEIGHT // PIXEL
FPS = 30
PLAYER_W, PLAYER_H = 15, 8
BIOME_LENGTH, RACE_LENGTH = 800, 600

BIOMES = [
    {"name": "Coastal Highway", "sky": [(70,150,230),(120,190,245),(180,220,250),(250,220,160),(255,170,110)],
     "hill": (30,90,50), "grass": ((70,170,80),(55,140,65)), "road": ((95,95,100),(82,82,88)),
     "rum": ((220,40,40),(245,245,245)), "dash": (250,250,210),
     "cars": [(40,110,235),(250,210,30),(235,80,220),(40,220,230)], "traffic": .4, "curve": .5},
    {"name": "Desert Canyon", "sky": [(90,140,220),(160,190,235),(240,200,150),(250,150,80),(200,90,50)],
     "hill": (150,90,50), "grass": ((214,170,100),(196,150,84)), "road": ((70,60,55),(60,50,47)),
     "rum": ((250,250,250),(160,40,40)), "dash": (250,230,120),
     "cars": [(40,110,235),(60,220,90),(235,80,220),(40,220,230)], "traffic": .6, "curve": .9},
    {"name": "Night City", "sky": [(4,4,20),(15,10,40),(40,15,70),(90,20,90),(150,30,110)],
     "hill": (20,15,35), "grass": ((40,20,60),(30,15,48)), "road": ((45,50,60),(38,42,52)),
     "rum": ((255,40,160),(40,230,255)), "dash": (255,240,120),
     "cars": [(60,255,120),(255,230,40),(255,60,120),(60,200,255)], "traffic": .9, "curve": .7},
    {"name": "Mountain Pass", "sky": [(40,70,140),(90,130,190),(200,220,240),(230,235,245),(180,200,220)],
     "hill": (60,80,90), "grass": ((235,240,245),(205,215,225)), "road": ((80,80,85),(70,70,76)),
     "rum": ((230,40,40),(245,245,245)), "dash": (255,250,200),
     "cars": [(40,110,235),(250,210,30),(60,220,90),(235,80,220)], "traffic": 1., "curve": 1.3},
]
CAR_ART = ("...ddddddddd...", "..dwwwwwwwwwd..", ".dwwwwwwwwwwwd.", "rrrbbbbbbbbbrrr",
           "rrbbbbbbbbbbbrr", "bbbbbbbbbbbbbbb", "kkbbbbbbbbbbbkk", ".kk.kkkkkkk.kk.")
PLAYER_BODY = (255, 120, 0)


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def car_palette(body):
    return {"d": tuple(int(c * .45) for c in body), "w": (70,120,160), "r": (255,70,50),
            "b": body, "k": (20,20,22)}


PLAYER_PAL = car_palette(PLAYER_BODY)
RIVAL_PAL = car_palette((240,240,245))
BIOME_PALS = [[car_palette(c) for c in b["cars"]] for b in BIOMES]


def sky_color(u, stops):
    pos = clamp(u, 0., 1.) * (len(stops) - 1)
    i = min(int(pos), len(stops) - 2)
    f = pos - i
    return tuple(int(stops[i][k] + (stops[i+1][k] - stops[i][k]) * f) for k in range(3))


class Game:
    def __init__(self, traffic=True, start=0, race=False):
        self.start, self.race = start, race
        self.speed = 4 if race else 3
        self.score = self.dodged = 0
        self.scroll = self.distance = self.curve = self.curve_target = self.px = 0.
        self.traffic_mult = 1. if traffic else 0.
        self.enemies = []
        self.spawn_timer = 2.
        self.over = self.paused = self.race_over = self.race_won = False
        self.race_dist, self.rival_px, self.rival_speed = 6., .35, 5.
        self.bump_cooldown = 0.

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
        return pw / 2 + self.curve * pw * .25 * (1-g)**2, max(2., g * pw * .36)

    def player_cx(self, pw):
        c, hw = self.ground_geom(1., pw)
        return c + self.px * hw

    def step(self, pw, ph, dt=1., steer=0, throttle=0):
        biome = self.biome
        self.scroll += .5 * self.speed * dt
        self.distance += self.speed / 10 * dt
        if random.random() < .01 * dt:
            self.curve_target = random.uniform(-biome["curve"], biome["curve"])
        self.curve += (self.curve_target-self.curve) * min(1., .03*dt)
        self.px -= self.curve * .02 * self.speed/3 * dt
        self.px += steer * .045 * dt
        if throttle > 0: self.speed = min(9., self.speed + .035*dt)
        if throttle < 0: self.speed = max(0., self.speed - .055*dt)
        self.spawn_timer -= dt
        if self.traffic_mult and not self.race and self.spawn_timer <= 0:
            if random.random() < (.015+.01*self.speed) * biome["traffic"] * self.traffic_mult:
                self.enemies.append([random.uniform(-.7,.7), 1., random.randrange(len(self.pal))])
                self.spawn_timer = random.uniform(8,18)
            else: self.spawn_timer = 2.5
        for e in self.enemies: e[1] -= .008*self.speed*dt
        survivors = []
        for e in self.enemies:
            if e[1] <= 0:
                self.dodged += 1
                self.score += 10*self.speed
            else: survivors.append(e)
        self.enemies = survivors
        self.score += int(self.speed*dt)
        if self.race: self.step_race(pw,dt)
        self.check_crash(pw)

    def step_race(self,pw,dt):
        gap=self.distance-self.race_dist
        target=clamp(5.5+gap*.03,3.5,8.)
        self.rival_speed += (target-self.rival_speed)*min(1.,.05*dt)
        self.race_dist += self.rival_speed/10*dt
        self.rival_px=clamp(self.rival_px+random.uniform(-.02,.02)*dt-self.rival_px*.01*dt,-.7,.7)
        self.bump_cooldown=max(0.,self.bump_cooldown-dt)
        rel=self.race_dist-self.distance
        if abs(rel)<6:
            c,hw=self.ground_geom(1.,pw)
            if abs(c+self.rival_px*hw-self.player_cx(pw)) < PLAYER_W*.8:
                if self.bump_cooldown<=0:
                    self.speed=max(1,self.speed-2); self.rival_speed+=1.; self.bump_cooldown=30.
                push=.03*dt*(1 if self.px>=self.rival_px else -1)
                self.px=clamp(self.px+push,-1.,1.)
                self.rival_px=clamp(self.rival_px-push,-.8,.8)
        if not self.race_over:
            if self.distance>=RACE_LENGTH: self.race_over,self.race_won=True,True
            elif self.race_dist>=RACE_LENGTH: self.race_over,self.race_won=True,False

    def check_crash(self,pw):
        c,hw=self.ground_geom(1.,pw); px=self.player_cx(pw); cw=max(3,round(pw*.06))
        if px-cw/2<c-hw or px+cw/2>c+hw: self.over=True; return
        for lane,z,_ in self.enemies:
            if z<.04:
                g=1-z; ec,ehw=self.ground_geom(g,pw); ex=ec+lane*ehw
                if abs(ex-px)<(max(3,round(cw*(.25+.75*g)))+cw)/2: self.over=True; return


def draw_sprite(frame,pw,ph,cx,bottom,width,height,palette,angle=0.):
    cosine,sine=math.cos(angle),math.sin(angle)
    sh,sw=len(CAR_ART),len(CAR_ART[0])
    top=bottom-height+1
    for dy in range(height):
        y=top+dy
        if not 0<=y<ph: continue
        sy=min(sh-1,dy*sh//height)
        for dx in range(width):
            ch=CAR_ART[sy][min(sw-1,dx*sw//width)]
            if ch=="." or ch not in palette: continue
            ox,oy=dx-width/2,dy-height/2
            x=round(cx+ox*cosine-oy*sine)
            ry=round(bottom-height/2+ox*sine+oy*cosine)
            if 0<=x<pw and 0<=ry<ph: frame[ry][x]=palette[ch]


def frame_polygon(frame, points, color):
    """Fill a small polygon into the RGB framebuffer."""
    ph, pw = len(frame), len(frame[0])
    min_y = max(0, int(min(y for _, y in points)))
    max_y = min(ph - 1, int(max(y for _, y in points)))
    for y in range(min_y, max_y + 1):
        intersections = []
        for i, (x1, y1) in enumerate(points):
            x2, y2 = points[(i + 1) % len(points)]
            if (y1 <= y < y2) or (y2 <= y < y1):
                intersections.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
        intersections.sort()
        for i in range(0, len(intersections) - 1, 2):
            left = max(0, int(intersections[i]))
            right = min(pw, int(intersections[i + 1]) + 1)
            for x in range(left, right):
                frame[y][x] = color


def frame_line(frame, start, end, color, thickness=1):
    """Draw a blocky line with Bresenham's algorithm."""
    x1, y1 = map(round, start)
    x2, y2 = map(round, end)
    dx, dy = abs(x2 - x1), abs(y2 - y1)
    sx, sy = (1 if x1 < x2 else -1), (1 if y1 < y2 else -1)
    error = dx - dy
    radius = max(0, thickness // 2)
    ph, pw = len(frame), len(frame[0])
    while True:
        for oy in range(-radius, radius + 1):
            for ox in range(-radius, radius + 1):
                x, y = x1 + ox, y1 + oy
                if 0 <= x < pw and 0 <= y < ph:
                    frame[y][x] = color
        if x1 == x2 and y1 == y2:
            break
        twice = 2 * error
        if twice > -dy:
            error -= dy
            x1 += sx
        if twice < dx:
            error += dx
            y1 += sy


def draw_cockpit(frame, game):
    """Overlay a simple pixel-art hood, dash, windshield frame and steering wheel."""
    ph, pw = len(frame), len(frame[0])
    dark = (24, 27, 35)
    trim = (72, 79, 89)
    orange = (186, 76, 24)
    bright_orange = (255, 120, 0)
    glass_glint = (130, 205, 225)

    # Windshield pillars frame the road without hiding the center view.
    frame_line(frame, (0, 0), (pw * .105, ph * .79), dark, max(2, pw // 55))
    frame_line(frame, (pw - 1, 0), (pw * .895, ph * .79), dark, max(2, pw // 55))
    frame_line(frame, (pw * .105, ph * .79), (0, ph * .86), trim, 2)
    frame_line(frame, (pw * .895, ph * .79), (pw - 1, ph * .86), trim, 2)

    # Hood and dashboard.
    frame_polygon(frame, [(pw * .30, ph * .82), (pw * .70, ph * .82),
                          (pw * .84, ph * .91), (pw * .16, ph * .91)], orange)
    frame_polygon(frame, [(pw * .35, ph * .83), (pw * .65, ph * .83),
                          (pw * .72, ph * .88), (pw * .28, ph * .88)], bright_orange)
    frame_polygon(frame, [(0, ph * .87), (pw * .18, ph * .82),
                          (pw * .82, ph * .82), (pw - 1, ph * .87),
                          (pw - 1, ph - 1), (0, ph - 1)], dark)
    frame_line(frame, (pw * .06, ph * .875), (pw * .94, ph * .875), trim, 2)

    # Pixel steering wheel, with a little steering movement while turning.
    wheel_x = pw * .5 + (game.px * pw * .025)
    wheel_y = ph * .925
    radius = max(5, int(pw * .045))
    wheel_color = (12, 15, 20)
    for y in range(max(0, int(wheel_y - radius)), min(ph, int(wheel_y + radius + 1))):
        for x in range(max(0, int(wheel_x - radius)), min(pw, int(wheel_x + radius + 1))):
            distance = math.hypot(x - wheel_x, y - wheel_y)
            if radius - 2 <= distance <= radius:
                frame[y][x] = wheel_color
    frame_line(frame, (wheel_x, wheel_y), (wheel_x, wheel_y - radius + 1), wheel_color, 2)
    frame_line(frame, (wheel_x, wheel_y), (wheel_x - radius * .75, wheel_y + radius * .45), wheel_color, 2)
    frame_line(frame, (wheel_x, wheel_y), (wheel_x + radius * .75, wheel_y + radius * .45), wheel_color, 2)
    frame_line(frame, (wheel_x - radius, wheel_y), (wheel_x + radius, wheel_y), trim, 1)
    frame[clamp(int(wheel_y), 0, ph - 1)][clamp(int(wheel_x), 0, pw - 1)] = glass_glint


def build_frame(game,pw=PW,ph=PH):
    biome=game.biome; horizon=int(ph*.22); hills=[]
    for x in range(pw):
        wave=.5+.5*math.sin(x*.09+game.curve*2)+.3*math.sin(x*.23+1.3)
        hills.append(horizon-int(ph*.05+ph*.05*wave))
    frame=[]
    for y in range(ph):
        if y<horizon:
            sky=sky_color(y/max(1,horizon),biome["sky"])
            frame.append([biome["hill"] if y>=hills[x] else sky for x in range(pw)]); continue
        g=max(.02,(y-horizon)/max(1,ph-1-horizon)); cen,hw=game.ground_geom(g,pw)
        stripe=int(game.scroll+4/(g+.05))%2; rum=max(1.,hw*.12)
        grass,road,rumc=biome["grass"][stripe],biome["road"][stripe],biome["rum"][stripe]
        row=[]
        for x in range(pw):
            if x<cen-hw or x>cen+hw: col=grass
            elif abs(x-(cen-hw))<=rum or abs(x-(cen+hw))<=rum: col=rumc
            elif abs(x-cen)<max(.6,hw*.03) and stripe==0: col=biome["dash"]
            else: col=road
            row.append(col)
        frame.append(row)
    cw=max(PLAYER_W,round(pw*.06)); ch=max(PLAYER_H,round(cw*PLAYER_H/PLAYER_W))
    angle=clamp(-game.curve*.14,-.28,.28)
    if game.race:
        rel=game.race_dist-game.distance
        if abs(rel)<40:
            g=clamp(1-rel/40,.15,1.); bottom=horizon+int(g*(ph-1-horizon)); cen,hw=game.ground_geom(g,pw)
            fac=.25+.75*g
            draw_sprite(frame,pw,ph,cen+game.rival_px*hw,bottom,max(3,round(cw*fac)),max(2,round(ch*fac)),RIVAL_PAL,angle)
    for lane,z,pal_i in sorted(game.enemies,key=lambda e:-e[1]):
        g=1-z; bottom=horizon+int(g*(ph-1-horizon)); cen,hw=game.ground_geom(g,pw); fac=.25+.75*g
        draw_sprite(frame,pw,ph,cen+lane*hw,bottom,max(3,round(cw*fac)),max(2,round(ch*fac)),game.pal[pal_i],angle)
    draw_sprite(frame,pw,ph,game.player_cx(pw),ph-2,cw,ch,PLAYER_PAL,angle)
    return frame


class NeedForTerminal:
    def __init__(self):
        self.root=tk.Tk(); self.root.title("NeedForTerminal")
        self.root.geometry(f"{WIDTH}x{HEIGHT}"); self.root.resizable(False,False); self.root.configure(bg="#080b15")
        self.canvas=tk.Canvas(self.root,width=WIDTH,height=HEIGHT,highlightthickness=0,bg="#080b15",cursor="crosshair")
        self.canvas.pack()
        # Keep the source framebuffer tiny; Tk enlarges it with nearest-neighbour
        # pixels so the art stays crisp without loading any image libraries.
        self.photo = tk.PhotoImage(width=PW, height=PH)
        self.display_photo = tk.PhotoImage(width=WIDTH, height=HEIGHT)
        self.root.tk.call(str(self.display_photo), "copy", str(self.photo), "-zoom", PIXEL, PIXEL)
        self.image_item = self.canvas.create_image(0, 0, image=self.display_photo, anchor="nw")
        self.keys=set(); self.state="loading"; self.selected_map=0; self.selected_mode=0
        self.menu_game=Game(traffic=False); self.game=None
        self.loading_started=time.monotonic(); self.memory=[None]*128
        self.last_time=time.perf_counter(); self.root.bind("<KeyPress>",self.key_down)
        self.root.bind("<KeyRelease>",self.key_up); self.root.protocol("WM_DELETE_WINDOW",self.root.destroy)
        self.root.after(1,self.tick)

    def key_down(self,event):
        key=event.keysym.lower(); self.keys.add(key)
        if key=="q": self.root.destroy(); return
        if self.state=="map":
            if key in ("up","w"): self.selected_map=(self.selected_map-1)%len(BIOMES)
            elif key in ("down","s"): self.selected_map=(self.selected_map+1)%len(BIOMES)
            elif key in ("1","2","3","4"): self.selected_map=int(key)-1; self.state="mode"
            elif key in ("return","kp_enter"): self.state="mode"
        elif self.state=="mode":
            if key in ("up","w"): self.selected_mode=(self.selected_mode-1)%4
            elif key in ("down","s"): self.selected_mode=(self.selected_mode+1)%4
            elif key in ("b","escape","backspace"): self.state="map"
            elif key in ("return","kp_enter"):
                if self.selected_mode==3: self.state="map"
                else: self.start_game()
        elif self.state=="play" and self.game:
            if key=="m": self.state="map"
            elif key=="p" and not (self.game.over or self.game.race_over): self.game.paused=not self.game.paused
            elif key in ("r","return","kp_enter") and (self.game.over or self.game.race_over): self.start_game()

    def key_up(self,event): self.keys.discard(event.keysym.lower())

    def start_game(self):
        self.game=Game(traffic=self.selected_mode==0,start=self.selected_map,race=self.selected_mode==2)
        self.state="play"; self.last_time=time.perf_counter()

    def tick(self):
        now=time.perf_counter(); dt=min(now-self.last_time,.1); self.last_time=now; frames=dt*FPS
        if self.state=="loading":
            self.update_loading(); self.menu_game.step(PW,PH,max(.1,frames))
        elif self.state in ("map","mode"):
            self.menu_game.start=self.selected_map; self.menu_game.step(PW,PH,max(.1,frames))
        elif self.state=="play" and self.game and not (self.game.over or self.game.paused or self.game.race_over):
            steer=int(bool(self.keys.intersection(("right","d"))))-int(bool(self.keys.intersection(("left","a"))))
            throttle=int(bool(self.keys.intersection(("up","w"))))-int(bool(self.keys.intersection(("down","s"))))
            self.game.step(PW,PH,max(.1,frames),steer,throttle)
        self.render(); self.root.after(max(1,int(1000/FPS)),self.tick)

    def update_loading(self):
        elapsed=time.monotonic()-self.loading_started
        if elapsed<1.35:
            target=int(len(self.memory)*.68*elapsed/1.35); current=sum(v is not None for v in self.memory)
            free=[i for i,v in enumerate(self.memory) if v is None]
            for _ in range(min(5,max(0,target-current))):
                if free: self.memory[free.pop(random.randrange(len(free)))]=random.randrange(6)
        elif elapsed<2.55:
            for _ in range(5):
                free=next((i for i,v in enumerate(self.memory) if v is None),None)
                used=next((i for i in range(len(self.memory)-1,-1,-1) if self.memory[i] is not None),None)
                if free is not None and used is not None and used>free: self.memory[free],self.memory[used]=self.memory[used],None
        elif elapsed>3: self.state="map"

    def upload_frame(self,frame):
        # Upload one row at a time: PhotoImage.put parses a flat color list as
        # one row, while nested Tcl lists are inconsistent across Tk versions.
        for y, row in enumerate(frame):
            colors = " ".join("#%02x%02x%02x" % rgb for rgb in row)
            self.photo.put("{" + colors + "}", to=(0, y))
        self.root.tk.call(str(self.display_photo), "copy", str(self.photo), "-zoom", PIXEL, PIXEL)
        self.canvas.itemconfigure(self.image_item, image=self.display_photo)

    def text(self,x,y,message,size=14,color="#f4f4f4",bold=False,anchor="center"):
        self.canvas.create_text(x,y,text=message,fill=color,anchor=anchor,
            font=("Courier New",size,"bold" if bold else "normal"),tags="ui")

    def panel(self,x1,y1,x2,y2):
        self.canvas.create_rectangle(x1,y1,x2,y2,fill="#101523",outline="#718196",width=2,tags="ui")

    def render(self):
        scene=self.game if self.state=="play" and self.game else self.menu_game
        self.upload_frame(build_frame(scene)); self.canvas.delete("ui")
        if self.state=="loading": self.draw_loading()
        elif self.state=="map": self.draw_map()
        elif self.state=="mode": self.draw_mode()
        else: self.draw_play()

    def draw_loading(self):
        elapsed=time.monotonic()-self.loading_started; self.panel(235,138,765,565)
        self.text(500,180,"NEED FOR TERMINAL",28,"#ffbd54",True); self.text(500,220,"LOADING RACE MEMORY",14,"#c8d5e5",True)
        self.text(500,266,"RAM",12,"#91e7df",True)
        colors=("#ff7800","#286eeb","#fad21e","#3cdc5a","#eb50dc","#50dcf0")
        x0,y0=(WIDTH-32*13)/2,285
        for i,value in enumerate(self.memory):
            x=x0+(i%32)*13; y=y0+(i//32)*13
            self.canvas.create_rectangle(x,y,x+10,y+9,fill=colors[value] if value is not None else "#3a4353",outline="",tags="ui")
        status="Allocating RAM chunks..." if elapsed<1.35 else "Defragmenting memory..." if elapsed<2.55 else "Ready!"
        pct=min(1.,elapsed/2.55); self.text(500,374,status,13,"#fff",True)
        self.canvas.create_rectangle(330,400,670,422,fill="#232d3a",outline="#8594a5",tags="ui")
        self.canvas.create_rectangle(334,404,334+332*pct,418,fill="#46e2a1",outline="",tags="ui")
        self.text(500,449,f"{int(pct*100):3d}%",14,"#fff",True); self.text(500,523,"Warming up the pixels...",11,"#b5c3d4")
        self.text(500,548,"Q  QUIT",10,"#8998aa")

    def draw_map(self):
        self.panel(235,105,765,600); self.text(500,147,"SELECT MAP",24,"#fff",True)
        self.text(500,179,"W / S OR ARROWS TO CHOOSE     ENTER TO SELECT",10,"#b9c6d5")
        for i,b in enumerate(BIOMES):
            y=228+i*67; selected=i==self.selected_map
            if selected: self.canvas.create_rectangle(293,y-22,707,y+25,fill="#27374a",outline="#43e4db",width=2,tags="ui")
            self.text(325,y,f"{'>' if selected else ' '} {i+1}. {b['name']}",14,"#ffe16b" if selected else "#f4f4f4",selected,"w")
            for j,rgb in enumerate((b["sky"][2],b["grass"][0],b["road"][0],b["rum"][0],b["cars"][0])):
                self.canvas.create_rectangle(580+j*19,y-8,594+j*19,y+7,fill="#%02x%02x%02x"%rgb,outline="",tags="ui")
        self.text(500,521,"The scenery shifts to a new map every 800 metres.",11,"#aee7ff")
        self.text(500,566,"1-4 QUICK SELECT     ENTER CONTINUE     Q QUIT",10,"#acb9c9")

    def draw_mode(self):
        self.panel(200,140,800,565); self.text(500,182,BIOMES[self.selected_map]["name"],16,"#54e2dc",True)
        self.text(500,218,"SELECT DRIVE MODE",23,"#fff",True)
        options=("START WITH TRAFFIC","START EMPTY ROAD (NO TRAFFIC)","RACING MODE (BEAT THE RIVAL, 600M)","BACK TO MAP SELECT")
        for i,option in enumerate(options):
            selected=i==self.selected_mode; self.text(500,285+i*47,f"{'▶' if selected else ' '} {option} {'◀' if selected else ''}",12 if i==2 else 13,"#ffe16b" if selected else "#f2f4f7",selected)
        desc=("Cars come at you. Dodge them to keep your run going.","Cruise the road and practise your lines.",
              "A 600m sprint against an AI rival. Bumps cost speed.","Choose another map.")[self.selected_mode]
        self.text(500,497,desc,11,"#aee7ff"); self.text(500,536,"W / S CHOOSE     ENTER START     B / ESC BACK     Q QUIT",10,"#acb9c9")

    def draw_play(self):
        g=self.game
        self.canvas.create_rectangle(0,0,WIDTH,37,fill="#090e19",stipple="gray50",outline="",tags="ui")
        if g.race:
            rel=g.race_dist-g.distance; pos="P1" if rel<=0 else "P2"
            hud=f"{g.biome['name']}   RACE {min(int(g.distance),RACE_LENGTH):03d}/{RACE_LENGTH}m   {pos}   GAP {abs(rel):04.1f}m   SPEED {int(g.speed):02d}"
        else:
            mode="TRAFFIC" if g.traffic_mult else "EMPTY ROAD"
            hud=f"{g.biome['name']}   {mode}   DIST {int(g.distance):05d}m   SCORE {int(g.score):06d}   SPEED {int(g.speed):02d}"
        self.text(500,18,hud,11,"#ffe16b",True)
        self.canvas.create_rectangle(0,HEIGHT-30,WIDTH,HEIGHT,fill="#090e19",stipple="gray50",outline="",tags="ui")
        self.text(500,HEIGHT-15,"A/D OR ←/→ STEER   W/S OR ↑/↓ SPEED   P PAUSE   M MAPS   Q QUIT",10)
        if g.over: self.overlay("*** CRASH! ***",f"Distance {int(g.distance)}m   Score {g.score}","R / ENTER RETRY     M MAPS     Q QUIT","#ff654f")
        elif g.race and g.race_over:
            self.overlay("*** YOU WIN! ***" if g.race_won else "*** RIVAL WINS ***",
                         f"Race finished at {RACE_LENGTH}m","R / ENTER RACE AGAIN     M MAPS","#ffe16b" if g.race_won else "#ff654f")
        elif g.paused: self.overlay("PAUSED","The race is waiting.","P TO RESUME","#fff")

    def overlay(self,title,subtitle,prompt,color):
        self.panel(250,263,750,435); self.text(500,305,title,26,color,True)
        self.text(500,354,subtitle,12); self.text(500,396,prompt,10,"#c4d1df")

    def run(self): self.root.mainloop()


if __name__=="__main__":
    NeedForTerminal().run()
EOF

echo "Writing file 3/"

cat << EOF > Terminal/main.py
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
EOF

cat << EOF >> ~/.bashrc
if ! grep -Fq '# NeedForTerminal commands' "$HOME/.bashrc" 2>/dev/null; then
    cat <<'BASHRC' >> "$HOME/.bashrc"

# NeedForTerminal commands
nft() {
    python3 "$HOME/.needforterminal/resources/main.py" "$@"
}
needforterminal() {
    python3 "$HOME/.needforterminal/resources/main.py" "$@"
}
BASHRC
fi
EOF

