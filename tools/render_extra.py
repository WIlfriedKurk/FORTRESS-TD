"""Extra 3D pieces built on the helpers of render3d.py:
 - the themed rooms shown behind the building menus (mine, sawmill, forge, town hall),
 - the tower floor (same footprint as the gate battlefield, so the battle code is shared),
 - the tower creatures (slimes, lizardmen, golems, the dragon): models + icon sprites.

Run (headless):
  blender --background --factory-startup --python tools/render_extra.py -- <project_dir> <what>
  what = rooms | tower | creatures | all
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render3d as R  # noqa: E402
import bpy  # noqa: E402
import json  # noqa: E402

box, cyl, cone, ball, rock, pivot, mat = R.box, R.cyl, R.cone, R.ball, R.rock, R.pivot, R.mat
noise_mat, brick_mat = R.noise_mat, R.brick_mat
MODELS = os.path.join(R.ROOT, "assets", "models")


def start():
    R.reset_scene()
    R.EXPORT["on"] = True


def save(name):
    R.export_glb(os.path.join(MODELS, "rooms", name + ".glb"))
    print("exported", name)


def lantern(x, y, z, col="#ffb040"):
    box("lantern_frame", (0.22, 0.22, 0.3), (x, y, z), mat("#2a2228"))
    box("lantern_fire", (0.14, 0.14, 0.2), (x, y, z), mat(col, 4.0))


# ---------------------------------------------------------------------------------------------
# Rooms (Blender: x right, y away from the camera, z up). The camera in Godot sits near y=-6.
# ---------------------------------------------------------------------------------------------
def room_mine():
    start()
    floor = noise_mat("minefloor", "#4a3e36", "#3a302a", 3.0)
    box("floor", (16, 36, 0.2), (0, 12, -0.1), floor)
    rockm = noise_mat("minerock", "#5a4e46", "#463a34", 2.0)
    rnd = random.Random(3)
    # Tunnel walls and ceiling of jagged rocks.
    for i in range(60):
        y = rnd.uniform(-4, 30)
        for side in (-1, 1):
            rock("wall", rnd.uniform(0.9, 1.6), (side * rnd.uniform(4.6, 6.2), y, rnd.uniform(0.3, 3.6)), rockm,
                 scale=(1.0, 1.3, 1.1), seed=i * 2 + (side > 0))
    for i in range(30):
        rock("ceil", rnd.uniform(1.2, 2.0), (rnd.uniform(-4.5, 4.5), rnd.uniform(-4, 30), rnd.uniform(4.6, 5.4)), rockm,
             scale=(1.3, 1.3, 0.6), seed=200 + i)
    box("end", (14, 0.5, 8), (0, 31, 3), mat("#0a0808"))
    # Timber frames every 4 m with lanterns.
    wood = mat("#6a4424")
    for k in range(8):
        y = -2 + k * 4
        for x in (-3.7, 3.7):
            box("post", (0.32, 0.32, 3.6), (x, y, 1.8), wood)
        box("lintel", (8.0, 0.36, 0.38), (0, y, 3.7), wood)
        box("brace", (1.2, 0.2, 0.2), (-3.2, y, 3.3), wood, rot=(0, math.radians(40), 0))
        box("brace", (1.2, 0.2, 0.2), (3.2, y, 3.3), wood, rot=(0, math.radians(-40), 0))
        lantern(-3.35, y - 0.25, 2.6)
        lantern(3.35, y - 0.25, 2.6)
    # Rails, sleepers, a loaded cart.
    steel = mat("#8a8e96", rough=0.4)
    for x in (-0.62, 0.62):
        box("rail", (0.08, 36, 0.1), (x, 12, 0.08), steel)
    for k in range(44):
        box("sleeper", (1.7, 0.22, 0.08), (0, -4 + k * 0.8, 0.02), mat("#4a3020"))
    box("cart", (1.5, 2.0, 0.9), (0, 7.5, 0.75), mat("#5a4a42"))
    box("cart_rim", (1.6, 2.1, 0.12), (0, 7.5, 1.22), steel)
    for i in range(9):
        ball("ore", 0.22, (rnd.uniform(-0.5, 0.5), 7.5 + rnd.uniform(-0.7, 0.7), 1.3), mat(rnd.choice(["#f0c040", "#9a9690", "#7fe0f0"]), 0.6),
             seg=6, rings=4)
    for x in (-0.55, 0.55):
        for y in (6.8, 8.2):
            cyl("wheel", 0.28, 0.1, (x * 1.25, y, 0.3), mat("#2a2228"), rot=(0, math.radians(90), 0), verts=10)
    # Glowing crystals and gold veins in the walls.
    for i in range(26):
        side = rnd.choice((-1, 1))
        x = side * rnd.uniform(3.9, 4.6)
        y = rnd.uniform(0, 28)
        z = rnd.uniform(0.2, 3.0)
        col = rnd.choice(["#5fe0ff", "#b07aff", "#5fe0ff"])
        for j in range(3):
            cone("crystal", 0.12, rnd.uniform(0.4, 0.8), (x - side * 0.1, y + j * 0.15, z), mat(col, 2.5),
                 rot=(rnd.uniform(-0.5, 0.5), side * rnd.uniform(0.6, 1.2), 0), verts=5)
    for i in range(30):
        side = rnd.choice((-1, 1))
        ball("gold", 0.09, (side * rnd.uniform(4.0, 4.5), rnd.uniform(0, 28), rnd.uniform(0.3, 3.2)), mat("#f0c040", 1.2), seg=5, rings=3)
    # Props: barrels, ore heaps, a pickaxe.
    for (x, y) in [(-2.6, 1.0), (2.8, 3.5), (-2.8, 10.5)]:
        cyl("barrel", 0.35, 0.8, (x, y, 0.4), mat("#7a4e26"), verts=10)
    for (x, y) in [(2.4, 0.5), (-2.2, 5.5)]:
        rock("heap", 0.7, (x, y, 0.1), noise_mat("heap", "#6e625a", "#5a4e46", 3.0), scale=(1.4, 1.2, 0.6), seed=int(x * 10))
    box("pick_handle", (0.06, 0.06, 1.1), (2.0, 0.2, 0.55), wood, rot=(0, math.radians(25), 0))
    box("pick_head", (0.7, 0.08, 0.1), (2.22, 0.2, 1.05), steel, rot=(0, math.radians(25), 0))
    save("mine")


def room_sawmill():
    start()
    R.ground(60, 60, "#3e6a34", "#4a7a3e")
    dirt = noise_mat("yard", "#8a6a48", "#7a5a3a", 3.0)
    box("yard", (14, 12, 0.02), (0, 6, 0.01), dirt)
    wood = mat("#7a4e26")
    dark = mat("#4a2e18")
    # Open shed with the big saw.
    for x in (-3.5, 3.5):
        for y in (6.5, 11.5):
            box("post", (0.3, 0.3, 3.2), (x, y, 1.6), dark)
    R.prism_roof("roof", 8.2, 6.0, 1.6, (0, 9, 3.2), mat("#6a3a2a"))
    box("saw_table", (4.2, 1.4, 0.9), (0, 9, 0.45), wood)
    cyl("saw_blade", 0.9, 0.06, (0, 9, 1.1), mat("#c8ccd4", rough=0.3), rot=(math.radians(90), 0, 0), verts=24)
    for i in range(12):
        a = i / 12 * math.tau
        box("tooth", (0.12, 0.08, 0.12), (math.cos(a) * 0.95, 9, 1.1 + math.sin(a) * 0.95), mat("#9a9ea6"), rot=(0, -a, 0))
    cyl("trunk_on_table", 0.38, 3.6, (0, 9, 1.25), mat("#8a5a32"), rot=(0, math.radians(90), 0), verts=10)
    # Log piles.
    rnd = random.Random(7)
    for row in range(3):
        for i in range(5 - row):
            cyl("log", 0.36, 3.0, (-5.6 + 0.72 * i + 0.36 * row, 4.0, 0.36 + row * 0.62), mat("#8a5a32"), rot=(math.radians(90), 0, 0), verts=10)
            cyl("logend", 0.3, 3.04, (-5.6 + 0.72 * i + 0.36 * row, 4.0, 0.36 + row * 0.62), mat("#e0c08a"), rot=(math.radians(90), 0, 0), verts=10)
    for row in range(2):
        for i in range(4 - row):
            cyl("log", 0.32, 2.6, (4.2 + 0.64 * i + 0.32 * row, 3.0, 0.32 + row * 0.55), mat("#d8c8a0"), rot=(math.radians(90), 0, 0), verts=10)
    # Stumps with axes, planks, sawdust.
    for (x, y) in [(-2.0, 1.5), (2.6, 0.5), (-4.0, 8.5)]:
        cyl("stump", 0.45, 0.6, (x, y, 0.3), mat("#6a4424"), verts=10)
        cyl("rings", 0.4, 0.02, (x, y, 0.61), mat("#c8a070"), verts=10)
    box("axe_h", (0.06, 0.06, 0.9), (-2.0, 1.5, 0.95), dark, rot=(math.radians(-15), 0, 0))
    box("axe_b", (0.32, 0.06, 0.22), (-2.0, 1.4, 1.35), mat("#c8ccd4"), rot=(math.radians(-15), 0, 0))
    for i in range(6):
        box("plank", (2.4, 0.3, 0.06), (3.4, 6.0, 0.05 + i * 0.07), mat("#c8a070"))
    ball("sawdust", 0.6, (1.6, 9.0, 0.0), mat("#e8d4a8"), scale=(1.6, 1.2, 0.4), seg=8, rings=5)
    # Forest all around, lanterns.
    for i in range(90):
        a = rnd.uniform(0, math.tau)
        d = rnd.uniform(9, 26)
        x, y = math.cos(a) * d, 6 + math.sin(a) * d
        if y < -3:
            continue
        R.tree(x, y, rnd.uniform(1.6, 2.8), "pine")
    for (x, y) in [(-3.5, 6.2), (3.5, 6.2)]:
        lantern(x, y - 0.2, 2.4)
    save("sawmill")


def room_forge():
    start()
    slab = noise_mat("forgefloor", "#4a4440", "#3a3430", 3.0)
    box("floor", (18, 16, 0.2), (0, 5, -0.1), slab)
    brick = brick_mat("forgebrick", "#5a3a30", "#4a2e26", "#2a1a16", 2.0)
    box("backwall", (18, 0.6, 7), (0, 12, 3.5), brick)
    for x in (-9, 9):
        box("sidewall", (0.6, 16, 7), (x, 5, 3.5), brick)
    # Furnace with glowing mouth and hood.
    box("furnace", (4.4, 2.6, 3.2), (0, 10.4, 1.6), brick_mat("furnace", "#6a3a2a", "#5a2e22", "#2a1410", 1.6))
    box("mouth", (2.0, 0.1, 1.2), (0, 9.08, 1.3), mat("#ff6a1a", 5.0))
    box("mouth_glow", (2.4, 0.05, 1.5), (0, 9.05, 1.3), mat("#ff9a3a", 1.5))
    cone("hood", 2.8, 2.4, (0, 10.4, 4.4), mat("#3a3436"), verts=4, rot=(0, 0, math.radians(45)))
    box("chimney", (1.2, 1.2, 3), (0, 10.4, 6.5), mat("#3a3436"))
    # Anvil, quench tub, table of glowing ingots, coal.
    steel = mat("#3e4048", rough=0.35)
    box("anvil_base", (0.8, 0.6, 0.7), (0, 4.5, 0.35), mat("#2a2a30"))
    box("anvil_top", (1.6, 0.7, 0.35), (0, 4.5, 0.88), steel)
    cone("anvil_horn", 0.3, 0.8, (-1.15, 4.5, 0.88), steel, rot=(0, math.radians(-90), 0), verts=8)
    box("hammer_h", (0.07, 0.07, 0.7), (0.4, 4.4, 1.25), mat("#6a4424"), rot=(0, math.radians(70), 0))
    box("hammer_b", (0.22, 0.2, 0.28), (0.72, 4.4, 1.38), steel)
    box("glowbar", (0.9, 0.12, 0.08), (-0.2, 4.55, 1.1), mat("#ff8a2a", 4.0))
    cyl("tub", 0.7, 0.8, (3.0, 5.5, 0.4), mat("#5a3a22"), verts=14)
    cyl("water", 0.62, 0.02, (3.0, 5.5, 0.78), mat("#2a4a6a", 0.2), verts=14)
    box("table", (2.6, 1.0, 0.9), (-4.4, 7.5, 0.45), mat("#5a3a22"))
    for i in range(4):
        box("ingot", (0.4, 0.2, 0.12), (-5.2 + i * 0.5, 7.5, 0.96), mat("#ff9a3a" if i % 2 == 0 else "#c8ccd4", 3.0 if i % 2 == 0 else 0.0))
    rnd = random.Random(5)
    for i in range(18):
        ball("coal", 0.18, (2.6 + rnd.uniform(-0.8, 0.8), 9.6 + rnd.uniform(-0.5, 0.5), 0.1), mat("#1a1414"), seg=5, rings=3)
    for i in range(5):
        ball("ember", 0.06, (2.6 + rnd.uniform(-0.6, 0.6), 9.5 + rnd.uniform(-0.4, 0.4), 0.22), mat("#ff7020", 4.0), seg=4, rings=3)
    # Weapons on the walls, bellows, barrels.
    for i in range(5):
        box("sword", (0.08, 0.04, 1.1), (-8.6, 2.0 + i * 1.1, 2.6), mat("#c8ccd4", rough=0.3))
        box("guard", (0.3, 0.06, 0.06), (-8.6, 2.0 + i * 1.1, 2.1), mat("#f0c040"))
    for i in range(3):
        box("shield", (0.06, 0.9, 1.1), (8.6, 2.5 + i * 2.0, 2.6), mat(["#3f5a9a", "#9a3a3a", "#3a7a4a"][i]))
        box("boss", (0.05, 0.25, 0.25), (8.55, 2.5 + i * 2.0, 2.6), mat("#f0c040"))
    box("bellows", (1.2, 1.4, 0.4), (-2.8, 9.8, 0.5), mat("#6a4424"), rot=(math.radians(-10), 0, 0))
    for (x, y) in [(6.5, 9.5), (7.2, 8.6), (-7.0, 10.0)]:
        cyl("barrel", 0.4, 0.9, (x, y, 0.45), mat("#7a4e26"), verts=10)
    for x in (-6.0, 6.0):
        lantern(x, 11.6, 3.2)
    save("forge")


def room_hall():
    start()
    tiles = noise_mat("hallfloor", "#8a8478", "#7a7468", 2.0)
    box("floor", (18, 30, 0.2), (0, 10, -0.1), tiles)
    for i in range(10):
        for j in range(15):
            if (i + j) % 2 == 0:
                box("tile", (1.8, 2.0, 0.01), (-8.1 + i * 1.8, -4 + j * 2.0, 0.005), mat("#6e685c"))
    box("carpet", (3.0, 28, 0.03), (0, 10, 0.02), mat("#8a1e26"))
    for x in (-1.45, 1.45):
        box("carpet_trim", (0.12, 28, 0.035), (x, 10, 0.025), mat("#f0c040"))
    stone = brick_mat("hallwall", "#8e8678", "#7e766a", "#4e4a44", 2.0)
    for x in (-9, 9):
        box("wall", (0.6, 30, 9), (x, 10, 4.5), stone)
    box("backwall", (18, 0.6, 9), (0, 24, 4.5), stone)
    # Pillars, banners and tall moonlit windows.
    for k in range(5):
        y = -1 + k * 4.5
        for x in (-5.5, 5.5):
            cyl("pillar", 0.55, 7.0, (x, y, 3.5), stone, verts=14)
            box("cap", (1.4, 1.4, 0.4), (x, y, 7.1), stone)
        for x in (-8.6, 8.6):
            box("banner", (0.06, 1.3, 3.0), (x, y + 2.2, 4.8), mat("#8a1e26" if k % 2 == 0 else "#1e3a7a"))
            box("emblem", (0.05, 0.5, 0.5), (x * 0.995, y + 2.2, 5.2), mat("#f0c040", 0.4))
            box("window", (0.05, 1.0, 2.6), (x * 0.99, y, 5.0), mat("#8ab8ff", 1.6))
    # Dais and throne.
    box("dais", (7, 4, 0.6), (0, 20.5, 0.3), stone)
    box("dais2", (5, 3, 0.4), (0, 21.0, 0.8), stone)
    box("throne_seat", (1.6, 1.4, 0.5), (0, 21.3, 1.25), mat("#8a1e26"))
    box("throne_back", (1.8, 0.4, 2.8), (0, 22.0, 2.4), mat("#c89a30", 0.2))
    for x in (-0.9, 0.9):
        box("arm", (0.25, 1.2, 0.5), (x, 21.3, 1.6), mat("#c89a30", 0.2))
    cone("throne_tip", 0.3, 0.6, (0, 22.0, 4.1), mat("#f0c040", 0.3), verts=4)
    # The summoning altar (gacha): pedestal with a glowing chest.
    cyl("altar", 1.2, 0.8, (0, 11, 0.4), stone, verts=16)
    cyl("altar_ring", 1.3, 0.08, (0, 11, 0.82), mat("#b07aff", 2.5), verts=24)
    box("chest", (1.0, 0.7, 0.6), (0, 11, 1.1), mat("#7a4e26"))
    box("chest_lid", (1.05, 0.75, 0.2), (0, 11, 1.5), mat("#f0c040", 0.4))
    ball("altar_orb", 0.25, (0, 11, 2.2), mat("#c8a0ff", 3.0), seg=10, rings=6)
    # Chandeliers.
    for y in (3, 12):
        cyl("chandelier", 1.4, 0.12, (0, y, 6.4), mat("#3a3032"), verts=16)
        for i in range(8):
            a = i / 8 * math.tau
            box("candle", (0.08, 0.08, 0.25), (math.cos(a) * 1.3, y + math.sin(a) * 1.3, 6.6), mat("#ffd070", 4.0))
    save("hall")


# ---------------------------------------------------------------------------------------------
# Tower floor: same footprint as the gate battlefield (dais = rampart top at z=1.63, y 2.61..9.4).
# ---------------------------------------------------------------------------------------------
def tower_floor():
    start()
    H = 1.63
    floor = noise_mat("towerfloor", "#6e6a74", "#5e5a64", 2.4)
    cyl("floor", 15.5, 0.2, (0, -1.5, -0.1), floor, verts=40)
    rnd = random.Random(11)
    for i in range(60):
        a = rnd.uniform(0, math.tau)
        d = rnd.uniform(0, 14)
        box("slab", (rnd.uniform(0.8, 1.6), rnd.uniform(0.8, 1.6), 0.01), (math.cos(a) * d, -1.5 + math.sin(a) * d, 0.005),
            mat(rnd.choice(["#5a5660", "#7a7680", "#66626c"])), rot=(0, 0, rnd.uniform(0, 1.5)))
    # Raised dais where the ranged defenders stand, with steps on both sides.
    stone = brick_mat("towerdais", "#5e5a6a", "#524e5e", "#2e2a36", 2.2)
    box("dais", (17.6, 6.9, H), (0, 6.05, H / 2), stone)
    box("dais_top", (17.4, 6.7, 0.04), (0, 6.05, H + 0.02), noise_mat("daistop", "#8a8494", "#7a7484", 3.0))
    for i in range(4):
        box("step", (1.4, 0.6, H * (i + 1) / 4), (-9.6, 2.9 + i * 0.6, H * (i + 1) / 8), stone)
        box("step", (1.4, 0.6, H * (i + 1) / 4), (9.6, 2.9 + i * 0.6, H * (i + 1) / 8), stone)
    for i in range(12):
        x = -8.4 + i * 1.5
        if abs(x) > 1.4:
            box("rail_post", (0.18, 0.18, 0.5), (x, 2.75, H + 0.25), mat("#3a3644"))
    box("rail", (17.6, 0.1, 0.08), (0, 2.75, H + 0.5), mat("#c8a040"))
    # Round outer wall with torches, windows and pillars.
    wall = brick_mat("towerwall", "#4a4656", "#403c4c", "#24202c", 2.0)
    n = 36
    for i in range(n):
        a = i / n * math.tau
        if math.sin(a) < -0.55:
            continue  # open toward the camera so the floor stays visible
        x, y = math.cos(a) * 15.0, -1.5 + math.sin(a) * 15.0
        box("wall", (2.7, 0.9, 7.5), (x, y, 3.75), wall, rot=(0, 0, a + math.pi / 2))
        if i % 3 == 0:
            box("torch", (0.12, 0.12, 0.4), (x * 0.94, -1.5 + (y + 1.5) * 0.94, 2.6), mat("#3a2414"))
            ball("flame", 0.16, (x * 0.94, -1.5 + (y + 1.5) * 0.94, 2.9), mat("#ff8a30", 4.0), seg=6, rings=4)
        elif i % 3 == 1:
            box("window", (1.0, 0.95, 1.8), (x, y, 4.6), mat("#7a9aff", 1.4), rot=(0, 0, a + math.pi / 2))
    for i in range(8):
        a = i / 8 * math.tau + 0.2
        if math.sin(a) < -0.4:
            continue
        cyl("pillar", 0.7, 7.5, (math.cos(a) * 13.0, -1.5 + math.sin(a) * 13.0, 3.75), wall, verts=12)
    # Stairs coming up from the floor below: where the enemies arrive.
    for i in range(6):
        box("stair", (5.0, 0.8, 0.15), (0, -11.0 - i * 0.8, -0.1 - i * 0.25), stone)
    box("stairwell_l", (0.6, 5.0, 1.2), (-2.8, -13.0, 0.3), stone)
    box("stairwell_r", (0.6, 5.0, 1.2), (2.8, -13.0, 0.3), stone)
    box("abyss", (6, 6, 0.1), (0, -14.5, -1.6), mat("#05040a"))
    # Rubble, braziers, chains.
    for i in range(14):
        a = rnd.uniform(0, math.tau)
        d = rnd.uniform(9, 13)
        rock("rubble", rnd.uniform(0.2, 0.5), (math.cos(a) * d, -1.5 + math.sin(a) * d, 0.05), noise_mat("rubble", "#5a5660", "#4a4650", 3.0),
             scale=(1.3, 1.0, 0.7), seed=i)
    for x in (-6.0, 6.0):
        cyl("brazier", 0.45, 0.9, (x, -2.0, 0.45), mat("#2a2630"), verts=10)
        ball("brazier_fire", 0.35, (x, -2.0, 1.0), mat("#ff7a2a", 4.0), seg=8, rings=5)
    box("banner_floor", (0.06, 2.0, 3.0), (0, 9.7, 4.0), mat("#4a1c26"))
    save("tower_floor")


# ---------------------------------------------------------------------------------------------
# Tower creatures
# ---------------------------------------------------------------------------------------------
def slime(spec):
    r = R.Rig()
    s = spec.get("scale", 1.0)
    acc_m = bpy.data.materials.new("accent")
    glow_m = bpy.data.materials.new("glow")
    for m in (acc_m, glow_m):
        try:
            m.use_nodes = True
        except Exception:
            pass
    r.accent, r.glow = acc_m, glow_m
    root = pivot("root", (0, 0, 0))
    root.scale = (s, s, s)
    r.root = root
    hips = pivot("hips", (0, 0, 0.0), root)
    r.p["hips"] = hips
    body = pivot("torso", (0, 0, 0), hips)
    r.p["torso"] = body
    ball("body", 0.48, (0, 0, 0.36), acc_m, body, scale=(1.1, 1.0, 0.85), seg=14, rings=10)
    ball("core", 0.16, (0, 0.05, 0.36), glow_m, body, seg=8, rings=6)
    ball("shine", 0.08, (-0.2, -0.32, 0.6), mat("#ffffff", 0.6), body, seg=6, rings=4)
    head = pivot("head", (0, 0, 0.3), body)
    r.p["head"] = head
    for x in (-0.15, 0.15):
        ball("eye", 0.08, (x, -0.42, 0.18), mat("#1a1020"), head, seg=6, rings=4)
        ball("eyeshine", 0.025, (x + 0.02, -0.49, 0.21), mat("#ffffff"), head, seg=4, rings=3)
    if spec.get("crown"):
        cyl("crown", 0.22, 0.14, (0, 0, 0.62), mat("#f0c040", 0.2), head, verts=10)
        for i in range(5):
            a = i / 5 * math.tau
            cone("spike", 0.05, 0.14, (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.76), mat("#f0c040", 0.2), head, verts=4)
    return r


def dragon(spec):
    r = R.Rig()
    s = spec.get("scale", 1.0)
    scale_m = mat("#6a1e1e")
    belly = mat("#d8a060")
    horn = mat("#e8dcc0")
    acc_m = bpy.data.materials.new("accent")
    glow_m = bpy.data.materials.new("glow")
    for m in (acc_m, glow_m):
        try:
            m.use_nodes = True
        except Exception:
            pass
    r.accent, r.glow = acc_m, glow_m
    root = pivot("root", (0, 0, 0))
    root.scale = (s, s, s)
    r.root = root
    hips = pivot("hips", (0, 0, 0.6), root)
    r.p["hips"] = hips
    torso = pivot("torso", (0, 0, 0), hips)
    r.p["torso"] = torso
    ball("body", 0.55, (0, 0.1, 0.15), scale_m, torso, scale=(1.0, 1.5, 0.85), seg=12, rings=8)
    ball("belly", 0.4, (0, -0.15, 0.05), belly, torso, scale=(0.9, 1.3, 0.7), seg=10, rings=6)
    for i in range(5):
        cone("spine", 0.09, 0.25, (0, -0.4 + i * 0.25, 0.62 - abs(i - 2) * 0.05), horn, torso, verts=4)
    neck = pivot("head", (0, -0.65, 0.45), torso)
    r.p["head"] = neck
    cyl("neck", 0.2, 0.7, (0, -0.15, 0.25), scale_m, neck, rot=(math.radians(-40), 0, 0), verts=8)
    box("skull", (0.42, 0.55, 0.34), (0, -0.5, 0.55), scale_m, neck)
    box("snout", (0.3, 0.4, 0.22), (0, -0.88, 0.48), scale_m, neck)
    box("jaw", (0.28, 0.4, 0.08), (0, -0.85, 0.34), belly, neck)
    for x in (-0.13, 0.13):
        box("eye", (0.08, 0.04, 0.06), (x, -0.78, 0.66), glow_m, neck)
        cone("horn", 0.06, 0.4, (x * 1.4, -0.35, 0.82), horn, neck, rot=(math.radians(-50), 0, 0), verts=5)
        box("nostril", (0.04, 0.02, 0.03), (x * 0.6, -1.08, 0.53), mat("#1a1020"), neck)
    for side, x in (("l", -1), ("r", 1)):
        wing = pivot("arm_" + side, (x * 0.45, 0.0, 0.55), torso)
        r.p["arm_" + side] = wing
        box("wingbone", (1.6, 0.08, 0.08), (x * 0.8, 0, 0.3), scale_m, wing, rot=(0, math.radians(-25 * x), 0))
        for k in range(3):
            box("wingskin", (0.5, 0.04, 0.9), (x * (0.4 + k * 0.5), 0.05 + k * 0.05, 0.0), acc_m, wing,
                rot=(0, math.radians(-20 * x), 0))
    for side, x in (("l", -1), ("r", 1)):
        leg = pivot("leg_" + side, (x * 0.35, 0.2, -0.1), hips)
        r.p["leg_" + side] = leg
        box("thigh", (0.25, 0.35, 0.5), (0, 0, -0.2), scale_m, leg)
        box("foot", (0.3, 0.4, 0.12), (0, -0.1, -0.48), scale_m, leg)
        for k in range(3):
            cone("claw", 0.03, 0.12, ((k - 1) * 0.09, -0.3, -0.5), horn, leg, rot=(math.radians(-90), 0, 0), verts=4)
    tail = pivot("tail", (0, 0.75, 0.1), torso)
    r.p["tail"] = tail
    for k in range(4):
        cyl("tailseg", 0.16 - k * 0.03, 0.4, (0, 0.2 + k * 0.35, -0.08 * k), scale_m, tail, rot=(math.radians(80), 0, 0), verts=8)
    cone("tailtip", 0.14, 0.3, (0, 1.65, -0.35), horn, tail, rot=(math.radians(-90), 0, 0), verts=4)
    return r


def bat(spec):
    r = R.Rig()
    s = spec.get("scale", 1.0)
    fur = mat(spec.get("fur", "#3a2a3e"))
    wingm = mat(spec.get("wing", "#5a3a5a"))
    acc_m = bpy.data.materials.new("accent")
    glow_m = bpy.data.materials.new("glow")
    for m in (acc_m, glow_m):
        try:
            m.use_nodes = True
        except Exception:
            pass
    r.accent, r.glow = acc_m, glow_m
    root = pivot("root", (0, 0, 0))
    root.scale = (s, s, s)
    r.root = root
    hips = pivot("hips", (0, 0, 0.5), root)
    r.p["hips"] = hips
    torso = pivot("torso", (0, 0, 0), hips)
    r.p["torso"] = torso
    ball("body", 0.22, (0, 0, 0.1), fur, torso, scale=(1.0, 0.9, 1.2), seg=10, rings=6)
    ball("belly", 0.14, (0, -0.12, 0.05), acc_m, torso, seg=8, rings=5)
    head = pivot("head", (0, -0.05, 0.32), torso)
    r.p["head"] = head
    ball("head", 0.16, (0, 0, 0.05), fur, head, seg=10, rings=6)
    for x in (-1, 1):
        cone("ear", 0.07, 0.2, (x * 0.1, 0.02, 0.24), fur, head, rot=(0, math.radians(15 * x), 0), verts=4)
        box("eye", (0.05, 0.02, 0.04), (x * 0.06, -0.15, 0.08), glow_m, head)
        cone("fang", 0.015, 0.05, (x * 0.03, -0.15, -0.02), mat("#f4f0e6"), head, rot=(math.radians(180), 0, 0), verts=4)
    for side, x in (("l", -1), ("r", 1)):
        wing = pivot("arm_" + side, (x * 0.15, 0, 0.18), torso)
        r.p["arm_" + side] = wing
        box("bone", (0.6, 0.05, 0.05), (x * 0.3, 0, 0.05), fur, wing)
        for k in range(3):
            box("membrane", (0.22, 0.02, 0.36 - k * 0.06), (x * (0.12 + k * 0.2), 0.01, -0.12), wingm, wing,
                rot=(0, math.radians(-10 * x), 0))
    return r


def pose_extra(r, anim, f, kind):
    P = r.p
    for k, o in P.items():
        o.rotation_euler = (0, 0, 0)
    if kind == "bat":
        a = math.sin(f / 4.0 * math.tau)
        if "arm_l" in P:
            P["arm_l"].rotation_euler.y = 0.8 * a
            P["arm_r"].rotation_euler.y = -0.8 * a
        P["hips"].location.z = 0.5 + 0.06 * a
        return
    if kind == "slime":
        t = f / 4.0 * math.tau
        k = math.sin(t) if anim == "walk" else ([0.6, -0.5, 0.0][f] if anim == "atk" else 0.0)
        P["torso"].scale = (1.0 + 0.12 * k, 1.0 + 0.12 * k, 1.0 - 0.16 * k)
        P["hips"].location.z = max(0.0, -k) * 0.18
        return
    if kind == "dragon":
        P["hips"].location.z = 0.6
        if anim == "walk":
            a = math.sin(f / 4.0 * math.tau)
            P["arm_l"].rotation_euler.y = 0.5 * a
            P["arm_r"].rotation_euler.y = -0.5 * a
            P["leg_l"].rotation_euler.x = 0.4 * a
            P["leg_r"].rotation_euler.x = -0.4 * a
            P["tail"].rotation_euler.z = 0.3 * a
            P["hips"].location.z = 0.6 + 0.08 * abs(a)
        else:
            P["head"].rotation_euler.x = [-0.4, 0.4, 0.2][f]
            P["arm_l"].rotation_euler.y = [0.6, -0.4, 0.0][f]
            P["arm_r"].rotation_euler.y = [-0.6, 0.4, 0.0][f]
        return
    return ORIG_POSE(r, anim, f, kind)


ORIG_POSE = R.pose
R.pose = pose_extra

CREATURES = {
    "slime": (slime, dict(scale=1.5), "slime", 54, 0.45),
    "petit_slime": (slime, dict(scale=0.95), "slime", 54, 0.35),
    "roi_slime": (slime, dict(scale=2.8, crown=True), "slime", 88, 0.9),
    "homme_lezard": (R.humanoid, dict(skin="#4a9a6a", shirt="#5a3a2a", pants="#3a2a1e", weapon="fork", glow_eyes=True, angry=True,
                                      tail=True, snout=True, scale=1.0, attack="atk", nose="#3a8a5a", belt_col="#2a1a10"), "humanoid", 54, 0.62),
    "chef_lezard": (R.humanoid, dict(skin="#3a7a5a", shirt="#2a3a5a", pants="#1e2a3a", weapon="sword", offhand="shield", hat="horns",
                                     glow_eyes=True, angry=True, tail=True, snout=True, cape=True, scale=1.5, attack="atk", nose="#2a6a4a"),
                    "humanoid", 88, 1.0),
    "golem": (R.humanoid, dict(skin="#8a8478", shirt="#7a7468", pants="#6a645a", boots="#5a544c", width=1.35, belly=True, glow_eyes=True,
                               weapon=None, gloves="#6a645a", scale=1.25, attack="atk", nose="#7a7468", belt=False, moss=True), "humanoid", 68, 0.85),
    "golem_ancien": (R.humanoid, dict(skin="#6a7488", shirt="#5a6478", pants="#4a5468", boots="#3a4458", width=1.4, belly=True,
                                      glow_eyes=True, weapon=None, gloves="#4a5468", scale=1.9, attack="atk", nose="#5a6478", belt=False,
                                      moss=True, crystals=True), "humanoid", 104, 1.25),
    "dragon": (dragon, dict(scale=1.7), "dragon", 120, 1.2),
}
FLYERS = {
    "chauve_souris": (bat, dict(scale=1.6, fur="#3a2a3e", wing="#5a3a5a"), "bat", 54, 0.6),
    "harpie": (R.humanoid, dict(skin="#d8b090", shirt="#6a4a8a", pants="#4a3a5a", hair="#3a2a1a", weapon=None, glow_eyes=True,
                                angry=True, wings=True, scale=0.95, attack="atk", belt=False), "bat", 54, 0.62),
}


def patch_humanoid():
    """Adds the lizard tail/snout and golem moss/crystals to the humanoid builder."""
    orig = R.humanoid

    def h(spec):
        r = orig(spec)
        torso = r.p["torso"]
        head = r.p["head"]
        if spec.get("tail"):
            for k in range(4):
                cone("tail", 0.12 - k * 0.025, 0.35, (0, 0.2 + k * 0.28, -0.05 - k * 0.07), mat(spec["skin"]), torso,
                     rot=(math.radians(-70), 0, 0), verts=6)
        if spec.get("snout"):
            box("snout", (0.26, 0.26, 0.18), (0, -0.33, 0.14), mat(spec["skin"]), head)
            box("crest", (0.06, 0.4, 0.14), (0, 0.0, 0.48), mat("#c8a040"), head)
        if spec.get("moss"):
            for (x, y, z) in [(-0.15, -0.15, 0.45), (0.12, -0.15, 0.2), (0.2, 0.1, 0.5)]:
                ball("moss", 0.09, (x, y, z), mat("#4a8a3a"), torso, scale=(1.4, 0.6, 0.8), seg=6, rings=4)
            box("cracks", (0.3, 0.02, 0.03), (0, -0.155, 0.3), r.glow, torso)
        if spec.get("wings"):
            for side, x in (("l", -1), ("r", 1)):
                arm = r.p["arm_" + side]
                for k in range(4):
                    box("feather", (0.16, 0.03, 0.7 - k * 0.1), (x * (0.12 + k * 0.14), 0.05, -0.32), mat(["#6a4a8a", "#8a6aa8"][k % 2]),
                        arm, rot=(0, math.radians(18 * x), 0))
        if spec.get("crystals"):
            for x in (-0.25, 0.0, 0.25):
                cone("crystal", 0.07, 0.35, (x, 0.05, 0.62), r.glow, torso, verts=5)
        return r
    R.humanoid = h
    return h


def flyers():
    humanoid = patch_humanoid()
    sc = R.reset_scene()
    R.freestyle(sc, 1.0)
    for name, (fn, spec, kind, size, tz) in FLYERS.items():
        fn2 = humanoid if fn.__name__ in ("humanoid", "h") else fn
        R.render_character(name, fn2, spec, kind, size, size / 28.0, tz, [("walk", 4), ("atk", 3)], -20, "enemies")
    R.EXPORT["on"] = True
    R.BEVEL["on"] = True
    for name, (fn, spec, kind, size, tz) in FLYERS.items():
        fn2 = humanoid if fn.__name__ in ("humanoid", "h") else fn
        R.clear_all()
        r = fn2(spec)
        R.set_color(r.accent, "#c8c8c8")
        R.set_color(r.glow, "#ffffff", 3.0)
        pose_extra(r, "walk", 0, kind if kind != "bat" or fn is bat else "humanoid")
        R.export_glb(os.path.join(MODELS, "chars", name + ".glb"))
        R.META.setdefault("models", {})[name] = {"kind": kind, "scale": spec.get("scale", 1.0)}
    R.BEVEL["on"] = False
    json.dump(R.META, open(R.META_PATH, "w"), indent=1)


def creatures():
    humanoid = patch_humanoid()
    sc = R.reset_scene()
    R.freestyle(sc, 1.0)
    for name, (fn, spec, kind, size, tz) in CREATURES.items():
        fn2 = humanoid if fn is R.humanoid or fn.__name__ == "humanoid" else fn
        anims = [("walk", 4), ("atk", 3)]
        R.render_character(name, fn2, spec, kind, size, size / 28.0, tz, anims, -20, "enemies")
    R.EXPORT["on"] = True
    R.BEVEL["on"] = True
    for name, (fn, spec, kind, size, tz) in CREATURES.items():
        fn2 = humanoid if fn is R.humanoid or fn.__name__ == "humanoid" else fn
        R.clear_all()
        r = fn2(spec)
        R.set_color(r.accent, "#c8c8c8")
        R.set_color(r.glow, "#ffffff", 3.0)
        pose_extra(r, "walk", 0, kind)
        R.export_glb(os.path.join(MODELS, "chars", name + ".glb"))
        R.META.setdefault("models", {})[name] = {"kind": kind, "scale": spec.get("scale", 1.0)}
    R.BEVEL["on"] = False
    json.dump(R.META, open(R.META_PATH, "w"), indent=1)


VILLAGERS = [
    dict(skin=R.SKIN, shirt="#c8402e", hat="straw", weapon=None, scale=0.9, shirt_accent=True, hair="#6b3e1f"),
    dict(skin="#d8a47a", shirt="#3f6ac8", weapon=None, scale=0.88, shirt_accent=True, hair="#2a1a10", robe=True),
    dict(skin=R.SKIN, shirt="#4f9a3a", hat="bandana", weapon=None, scale=0.9, shirt_accent=True, beard=True, beard_col="#8a5a2a"),
    dict(skin="#a8724a", shirt="#8a5a32", hat="hood", weapon=None, scale=0.92, shirt_accent=True, hair="#1a1010"),
    dict(skin=R.SKIN, shirt="#8a3a8a", weapon=None, scale=0.95, shirt_accent=True, hair="#d8c8a0", belly=True, beard=True,
         beard_col="#e8e0d0"),
    dict(skin="#e8c0a0", shirt="#c89a30", weapon=None, scale=0.82, shirt_accent=True, hair="#c8501e"),
]


def villagers():
    """Six different townsfolk (hats, hair, beards, dresses, skin tones); the shirt colour is the accent."""
    R.EXPORT["on"] = True
    R.BEVEL["on"] = True
    for i, spec in enumerate(VILLAGERS):
        R.clear_all()
        r = R.humanoid(spec)
        R.set_color(r.accent, spec["shirt"])
        R.set_color(r.glow, "#1a1020")
        R.pose(r, "idle", 0, "humanoid")
        R.export_glb(os.path.join(MODELS, "chars", "villager_%d.glb" % i))
        R.META.setdefault("models", {})["villager_%d" % i] = {"kind": "humanoid", "scale": spec["scale"]}
    R.BEVEL["on"] = False
    json.dump(R.META, open(R.META_PATH, "w"), indent=1)


if __name__ == "__main__":
    what = R.WHAT
    os.makedirs(os.path.join(MODELS, "rooms"), exist_ok=True)
    if what in ("rooms", "all"):
        room_mine()
        room_sawmill()
        room_forge()
        room_hall()
    if what in ("tower", "all"):
        tower_floor()
    if what in ("creatures", "all"):
        creatures()
    if what in ("flyers", "all"):
        flyers()
    if what in ("villagers", "all"):
        villagers()
    print("RENDER_EXTRA DONE", what)
