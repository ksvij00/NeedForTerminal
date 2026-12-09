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
