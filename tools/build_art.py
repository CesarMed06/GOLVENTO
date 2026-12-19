from pathlib import Path
import random
import tempfile
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SPRITES = ROOT / "assets" / "sprites"
UI = ROOT / "assets" / "ui"
CRESTS = SPRITES / "crests"

for folder in (SPRITES, UI, CRESTS):
    folder.mkdir(parents=True, exist_ok=True)

OUT = (20, 16, 27, 255)
SKIN = (232, 176, 136, 255)
SKIN_DARK = (198, 140, 104, 255)
HAIR = (54, 38, 30, 255)
BOOT = (58, 46, 58, 255)
BALL_WHITE = (244, 242, 232, 255)
GRASS_A = (47, 138, 67, 255)
GRASS_B = (42, 125, 59, 255)
GRASS_DARK = (36, 110, 51, 255)
LINE = (238, 243, 226, 255)
NET_BACK = (33, 96, 46, 255)
NET = (198, 214, 190, 255)

KITS = [
    {"shirt": "#d64545", "trim": "#f2ede2", "shorts": "#f2ede2", "socks": "#d64545"},
    {"shirt": "#2f5fd0", "trim": "#f2ede2", "shorts": "#f2ede2", "socks": "#2f5fd0"},
    {"shirt": "#e8c547", "trim": "#1f2a44", "shorts": "#1f2a44", "socks": "#e8c547"},
    {"shirt": "#2f9e5b", "trim": "#f2ede2", "shorts": "#f2ede2", "socks": "#2f9e5b"},
    {"shirt": "#6fb7e8", "trim": "#7a2f45", "shorts": "#7a2f45", "socks": "#6fb7e8"},
    {"shirt": "#2b2b33", "trim": "#f2ede2", "shorts": "#f2ede2", "socks": "#2b2b33"},
    {"shirt": "#e07a2f", "trim": "#23324a", "shorts": "#23324a", "socks": "#e07a2f"},
    {"shirt": "#7a2f45", "trim": "#8fc7e8", "shorts": "#8fc7e8", "socks": "#7a2f45"},
]

GOLD = "#e3c063"


def rgba(value):
    if isinstance(value, tuple):
        return value
    value = value.lstrip("#")
    return (int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), 255)


def kit_palette(index):
    kit = KITS[index % len(KITS)]
    return {name: rgba(color) for name, color in kit.items()}


def rect(draw, x0, y0, x1, y1, color):
    draw.rectangle([x0, y0, x1, y1], fill=color)


def draw_player(draw, ox, oy, frame, kit, back):
    bob = -1 if frame != 0 else 0
    lift_left = -1 if frame == 1 else 0
    lift_right = -1 if frame == 3 else 0

    def leg(x0, lift):
        top = 1 + 13 + lift
        rect(draw, ox + x0, oy + top, ox + x0 + 3, oy + top + 3, OUT)
        rect(draw, ox + x0 + 1, oy + top, ox + x0 + 2, oy + top + 1, kit["socks"])
        rect(draw, ox + x0 + 1, oy + top + 2, ox + x0 + 2, oy + top + 2, BOOT)

    leg(2, lift_left)
    leg(6, lift_right)

    def point(x, y, color):
        draw.point((ox + x, oy + y + 1 + bob), fill=color)

    def row(x0, y, x1, color):
        rect(draw, ox + x0, oy + y + 1 + bob, ox + x1, oy + y + 1 + bob, color)

    row(2, 11, 9, OUT)
    row(3, 11, 8, kit["shorts"])
    row(2, 12, 9, OUT)
    row(3, 12, 8, kit["shorts"])

    row(3, 6, 8, OUT)
    row(4, 6, 7, kit["trim"])
    row(2, 7, 2, OUT)
    row(3, 7, 8, kit["shirt"])
    row(9, 7, 9, OUT)
    for y in (8, 9):
        row(1, y, 1, OUT)
        row(2, y, 2, kit["shirt"] if y == 8 else kit["trim"])
        row(3, y, 8, kit["shirt"])
        row(9, y, 9, kit["shirt"] if y == 8 else kit["trim"])
        row(10, y, 10, OUT)
    row(1, 10, 1, OUT)
    row(2, 10, 2, SKIN)
    row(3, 10, 8, kit["shirt"])
    row(9, 10, 9, SKIN)
    row(10, 10, 10, OUT)

    row(4, 0, 7, OUT)
    row(3, 1, 3, OUT)
    row(4, 1, 7, HAIR)
    row(8, 1, 8, OUT)
    row(2, 2, 2, OUT)
    row(3, 2, 8, HAIR)
    row(9, 2, 9, OUT)
    row(2, 3, 2, OUT)
    if back:
        row(3, 3, 8, HAIR)
        row(2, 4, 2, OUT)
        row(3, 4, 8, HAIR)
    else:
        row(3, 3, 3, HAIR)
        row(4, 3, 7, SKIN)
        row(8, 3, 8, HAIR)
        row(2, 4, 2, OUT)
        row(3, 4, 8, SKIN)
        point(4, 4, OUT)
        point(7, 4, OUT)
    row(9, 3, 9, OUT)
    row(9, 4, 9, OUT)
    row(3, 5, 3, OUT)
    row(4, 5, 7, HAIR if back else SKIN)
    row(8, 5, 8, OUT)


def build_kits():
    for index in range(len(KITS)):
        kit = kit_palette(index)
        sheet = Image.new("RGBA", (48, 36), (0, 0, 0, 0))
        draw = ImageDraw.Draw(sheet)
        for frame in range(4):
            draw_player(draw, frame * 12, 0, frame, kit, False)
            draw_player(draw, frame * 12, 18, frame, kit, True)
        sheet.save(SPRITES / ("kit_%d.png" % index))


def shield_mask(x, y):
    if x < 2 or x > 21 or y < 1 or y > 26:
        return False
    if y == 1 and (x < 4 or x > 19):
        return False
    if y == 2 and (x < 3 or x > 20):
        return False
    if y >= 23:
        left = 2 + (y - 22) * 2
        right = 21 - (y - 22) * 2
        if x < left or x > right:
            return False
    return True


def inner_mask(x, y):
    if not shield_mask(x, y):
        return False
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        if not shield_mask(x + dx, y + dy):
            return False
    return True


def build_crests():
    for club in range(1, 25):
        kit = kit_palette((club - 1) % len(KITS))
        pattern = (club - 1) % 4
        image = Image.new("RGBA", (24, 28), (0, 0, 0, 0))
        pixels = image.load()
        for y in range(28):
            for x in range(24):
                if not shield_mask(x, y):
                    continue
                if not inner_mask(x, y):
                    pixels[x, y] = OUT
                    continue
                color = kit["shirt"]
                if pattern == 0 and x % 4 in (0, 1):
                    color = kit["trim"]
                elif pattern == 1 and 9 <= y <= 16:
                    color = kit["trim"]
                elif pattern == 2 and abs(x - 11.5) + 2 <= (y - 7) <= abs(x - 11.5) + 5:
                    color = kit["trim"]
                elif pattern == 3 and (x + y) % 9 in (0, 1) and 5 <= y <= 22:
                    color = kit["trim"]
                pixels[x, y] = color
        draw = ImageDraw.Draw(image)
        rect(draw, 11, 3, 12, 4, rgba(GOLD))
        rect(draw, 10, 4, 13, 5, rgba(GOLD))
        rect(draw, 11, 5, 12, 6, rgba(GOLD))
        rect(draw, 5, 3, 6, 4, rgba("#f6e2a4"))
        image.save(CRESTS / ("club_%02d.png" % club))


def build_ball():
    image = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    mask = [
        "..####..",
        ".######.",
        "########",
        "########",
        "########",
        "########",
        ".######.",
        "..####..",
    ]
    pixels = image.load()
    for y in range(8):
        for x in range(8):
            if mask[y][x] != "#":
                continue
            edge = x == 0 or y == 0 or x == 7 or y == 7 or mask[y - 1][x] == "." or mask[y + 1][x] == "." or mask[y][x - 1] == "." or mask[y][x + 1] == "."
            pixels[x, y] = OUT if edge else BALL_WHITE
    for x, y in ((3, 2), (4, 3), (2, 4), (5, 4), (3, 5), (4, 2)):
        pixels[x, y] = OUT
    image.save(SPRITES / "ball.png")


def build_emblem():
    size = 20
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pixels = image.load()
    gold = rgba(GOLD)
    gold_light = rgba("#f6e2a4")
    dark = rgba("#0d1c14")
    for y in range(size):
        for x in range(size):
            distance = ((x - 9.5) ** 2 + (y - 9.5) ** 2) ** 0.5
            if distance <= 9.6:
                pixels[x, y] = OUT
            if distance <= 8.8:
                pixels[x, y] = gold if (x + y) % 5 else gold_light
            if distance <= 6.9:
                pixels[x, y] = dark
            if distance <= 5.4:
                pixels[x, y] = BALL_WHITE
    for x, y in ((9, 6), (10, 6), (8, 9), (11, 9), (9, 10), (10, 10), (6, 8), (13, 8), (9, 13), (10, 13), (7, 12), (12, 12)):
        pixels[x, y] = dark
    for x, y in ((9, 8), (10, 8), (9, 9), (10, 9)):
        pixels[x, y] = dark
    image.save(SPRITES / "emblem.png")


def build_pitch():
    width = 240
    height = 300
    image = Image.new("RGBA", (width, height), GRASS_A)
    draw = ImageDraw.Draw(image)
    rng = random.Random(1977)
    for x in range(0, width, 20):
        if (x // 20) % 2 == 1:
            rect(draw, x, 0, min(x + 19, width - 1), height - 1, GRASS_B)
    for _ in range(900):
        x = rng.randrange(0, width)
        y = rng.randrange(0, height)
        color = GRASS_DARK if rng.random() < 0.5 else (52, 146, 73, 255)
        draw.point((x, y), fill=color)

    left, right, top, bottom = 14, 226, 20, 280
    mid_y = 150

    def box(x0, y0, x1, y1):
        draw.rectangle([x0, y0, x1, y1], outline=LINE, width=1)

    box(left, top, right, bottom)
    rect(draw, left, mid_y, right, mid_y, LINE)
    for x0, x1, y0, y1 in ((88, 152, 10, top), (88, 152, bottom, 291)):
        rect(draw, x0, min(y0, y1) + 1, x1, max(y0, y1) - 1, NET_BACK)
        for x in range(x0 + 2, x1, 4):
            rect(draw, x, min(y0, y1) + 1, x, max(y0, y1) - 1, NET)
        for y in range(min(y0, y1) + 2, max(y0, y1), 3):
            rect(draw, x0 + 1, y, x1 - 1, y, NET)
    draw.rectangle([86, 8, 89, top], outline=OUT, width=1)
    draw.rectangle([151, 8, 154, top], outline=OUT, width=1)
    rect(draw, 88, 10, 152, 10, LINE)
    rect(draw, 88, 11, 88, top, LINE)
    rect(draw, 152, 11, 152, top, LINE)
    rect(draw, 86, 8, 86, top, LINE)
    rect(draw, 154, 8, 154, top, LINE)
    draw.rectangle([86, bottom, 89, 292], outline=OUT, width=1)
    draw.rectangle([151, bottom, 154, 292], outline=OUT, width=1)
    rect(draw, 88, 290, 152, 290, LINE)
    rect(draw, 88, bottom, 88, 289, LINE)
    rect(draw, 152, bottom, 152, 289, LINE)
    rect(draw, 86, bottom, 86, 292, LINE)
    rect(draw, 154, bottom, 154, 292, LINE)

    box(62, top, 178, top + 44)
    box(62, bottom - 44, 178, bottom)
    box(92, top, 148, top + 18)
    box(92, bottom - 18, 148, bottom)
    rect(draw, 119, 49, 121, 51, LINE)
    rect(draw, 119, 249, 121, 251, LINE)

    for y in range(height):
        for x in range(width):
            distance = ((x - 120) ** 2 + (y - mid_y) ** 2) ** 0.5
            if 25.2 <= distance <= 26.8:
                draw.point((x, y), fill=LINE)
            top_distance = ((x - 120) ** 2 + (y - 50) ** 2) ** 0.5
            if 21.2 <= top_distance <= 22.8 and y > top + 44 and top < y < bottom:
                draw.point((x, y), fill=LINE)
            bottom_distance = ((x - 120) ** 2 + (y - 250) ** 2) ** 0.5
            if 21.2 <= bottom_distance <= 22.8 and y < bottom - 44 and y > top:
                draw.point((x, y), fill=LINE)
    for cx, cy in ((left, top), (right, top), (left, bottom), (right, bottom)):
        for y in range(cy - 7, cy + 8):
            for x in range(cx - 7, cx + 8):
                if x < left or x > right or y < top or y > bottom:
                    continue
                distance = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if 5.2 <= distance <= 6.8:
                    draw.point((x, y), fill=LINE)
    image.save(UI / "pitch.png")


def build_tile(name, outer, fill, border=None, highlight=None, shadow=None):
    image = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle([0, 0, 19, 19], radius=3, fill=rgba(outer))
    inset = 2
    if border is not None:
        draw.rounded_rectangle([1, 1, 18, 18], radius=2, fill=rgba(border))
        inset = 3
    draw.rounded_rectangle([inset, inset, 19 - inset, 19 - inset], radius=1, fill=rgba(fill))
    if highlight is not None:
        rect(draw, inset + 3, inset, 19 - inset - 3, inset, rgba(highlight))
    if shadow is not None:
        rect(draw, inset + 3, 19 - inset, 19 - inset - 3, 19 - inset, rgba(shadow))
    image.save(UI / (name + ".png"))


def build_skin():
    build_tile("panel", "#050d08", "#13251a", border="#3f6a4c", highlight="#4d7a5b", shadow="#0e1c13")
    build_tile("panel_dark", "#050d08", "#0d1c14", border="#263f30", highlight="#2f4d3a", shadow="#08130d")
    build_tile("btn_gold", "#201708", "#e3c063", highlight="#f7e2a3", shadow="#b08a35")
    build_tile("btn_gold_hover", "#201708", "#f2d27c", highlight="#fff0c4", shadow="#c29a45")
    build_tile("btn_gold_pressed", "#201708", "#c9a24a", highlight="#aa873a", shadow="#e3c063")
    build_tile("btn_gold_disabled", "#14110c", "#504b3b", highlight="#5c5644", shadow="#3e3a2f")
    build_tile("btn_green", "#06110b", "#1d3a29", border="#4a7a58", highlight="#2b543b", shadow="#0d1b14")
    build_tile("btn_green_hover", "#06110b", "#254936", border="#70a683", highlight="#356248", shadow="#12251b")
    build_tile("btn_green_pressed", "#06110b", "#152b1f", border="#3a6248", highlight="#1f3d2b", shadow="#0b1711")
    build_tile("btn_green_disabled", "#08120c", "#1a2a21", border="#2a3d31", highlight="#22362b", shadow="#101c15")


def build_preview():
    out = Path(tempfile.gettempdir()) / "golvento_preview"
    out.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (680, 420), (15, 27, 19, 255))
    for index in range(2):
        kit = Image.open(SPRITES / ("kit_%d.png" % index))
        big = kit.resize((kit.width * 3, kit.height * 3), Image.NEAREST)
        sheet.alpha_composite(big, (12 + index * 156, 10))
    crests = [Image.open(CRESTS / ("club_%02d.png" % club)) for club in range(1, 25)]
    for index, crest in enumerate(crests):
        big = crest.resize((crest.width * 2, crest.height * 2), Image.NEAREST)
        sheet.alpha_composite(big, (330 + (index % 7) * 50, 10 + (index // 7) * 62))
    ball = Image.open(SPRITES / "ball.png").resize((48, 48), Image.NEAREST)
    sheet.alpha_composite(ball, (12, 240))
    emblem = Image.open(SPRITES / "emblem.png").resize((60, 60), Image.NEAREST)
    sheet.alpha_composite(emblem, (72, 234))
    names = ("btn_gold", "btn_gold_hover", "btn_gold_pressed", "btn_green", "btn_green_hover", "btn_green_pressed", "panel", "panel_dark")
    for index, name in enumerate(names):
        tile = Image.open(UI / (name + ".png")).resize((44, 44), Image.NEAREST)
        sheet.alpha_composite(tile, (12 + index * 52, 320))
    sheet.save(out / "_preview_chars.png")
    pitch = Image.open(UI / "pitch.png")
    pitch.resize((pitch.width * 2, pitch.height * 2), Image.NEAREST).save(out / "_preview_pitch.png")


if __name__ == "__main__":
    build_kits()
    build_crests()
    build_ball()
    build_emblem()
    build_pitch()
    build_skin()
    build_preview()
    print("art built")
