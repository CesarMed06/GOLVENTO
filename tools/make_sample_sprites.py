from pathlib import Path
from PIL import Image, ImageDraw

OUTLINE = (20, 20, 20, 255)
SKIN = (232, 176, 136, 255)
SKIN_DARK = (198, 140, 104, 255)
HAIR = (46, 36, 24, 255)
KIT = (214, 69, 69, 255)
KIT_DARK = (158, 47, 47, 255)
SHORTS = (240, 240, 240, 255)
SOCK = (214, 69, 69, 255)
BOOT = (18, 18, 18, 255)
BALL = (245, 245, 235, 255)

FRAME_SIZE = 24
FRAMES = 4

OUTPUT = Path("assets/sprites")
OUTPUT.mkdir(parents=True, exist_ok=True)


def draw_frame(draw, ox, oy, frame):
    draw.ellipse([ox + 7, oy + 1, ox + 16, oy + 9], fill=OUTLINE)
    draw.ellipse([ox + 8, oy + 2, ox + 15, oy + 8], fill=SKIN)
    draw.rectangle([ox + 8, oy + 2, ox + 15, oy + 4], fill=HAIR)
    draw.point((ox + 10, oy + 6), fill=OUTLINE)
    draw.point((ox + 13, oy + 6), fill=OUTLINE)

    draw.rounded_rectangle([ox + 6, oy + 9, ox + 17, oy + 16], radius=2, fill=OUTLINE)
    draw.rounded_rectangle([ox + 7, oy + 10, ox + 16, oy + 15], radius=1, fill=KIT)
    draw.rectangle([ox + 10, oy + 9, ox + 13, oy + 10], fill=SKIN_DARK)
    draw.point((ox + 9, oy + 12), fill=KIT_DARK)
    draw.point((ox + 14, oy + 12), fill=KIT_DARK)

    if frame == 1:
        draw.rectangle([ox + 3, oy + 10, ox + 5, oy + 14], fill=OUTLINE)
        draw.rectangle([ox + 4, oy + 10, ox + 5, oy + 13], fill=KIT)
        draw.point((ox + 4, oy + 14), fill=SKIN)
        draw.rectangle([ox + 18, oy + 11, ox + 20, oy + 15], fill=OUTLINE)
        draw.rectangle([ox + 18, oy + 11, ox + 19, oy + 14], fill=KIT)
        draw.point((ox + 19, oy + 15), fill=SKIN)
    elif frame == 3:
        draw.rectangle([ox + 3, oy + 11, ox + 5, oy + 15], fill=OUTLINE)
        draw.rectangle([ox + 4, oy + 11, ox + 5, oy + 14], fill=KIT)
        draw.point((ox + 4, oy + 15), fill=SKIN)
        draw.rectangle([ox + 18, oy + 10, ox + 20, oy + 14], fill=OUTLINE)
        draw.rectangle([ox + 18, oy + 10, ox + 19, oy + 13], fill=KIT)
        draw.point((ox + 19, oy + 14), fill=SKIN)
    else:
        draw.rectangle([ox + 4, oy + 10, ox + 6, oy + 14], fill=OUTLINE)
        draw.rectangle([ox + 5, oy + 10, ox + 6, oy + 13], fill=KIT)
        draw.point((ox + 5, oy + 14), fill=SKIN)
        draw.rectangle([ox + 17, oy + 10, ox + 19, oy + 14], fill=OUTLINE)
        draw.rectangle([ox + 17, oy + 10, ox + 18, oy + 13], fill=KIT)
        draw.point((ox + 18, oy + 14), fill=SKIN)

    draw.rounded_rectangle([ox + 7, oy + 15, ox + 16, oy + 19], radius=1, fill=OUTLINE)
    draw.rectangle([ox + 8, oy + 16, ox + 15, oy + 18], fill=SHORTS)

    if frame == 1:
        draw.rectangle([ox + 7, oy + 19, ox + 9, oy + 21], fill=OUTLINE)
        draw.rectangle([ox + 8, oy + 19, ox + 9, oy + 20], fill=SOCK)
        draw.rectangle([ox + 7, oy + 22, ox + 10, oy + 23], fill=BOOT)
        draw.rectangle([ox + 13, oy + 19, ox + 15, oy + 22], fill=OUTLINE)
        draw.rectangle([ox + 13, oy + 19, ox + 14, oy + 21], fill=SOCK)
        draw.rectangle([ox + 13, oy + 22, ox + 16, oy + 23], fill=BOOT)
    elif frame == 3:
        draw.rectangle([ox + 8, oy + 19, ox + 10, oy + 22], fill=OUTLINE)
        draw.rectangle([ox + 8, oy + 19, ox + 9, oy + 21], fill=SOCK)
        draw.rectangle([ox + 8, oy + 22, ox + 11, oy + 23], fill=BOOT)
        draw.rectangle([ox + 14, oy + 19, ox + 16, oy + 21], fill=OUTLINE)
        draw.rectangle([ox + 14, oy + 19, ox + 15, oy + 20], fill=SOCK)
        draw.rectangle([ox + 14, oy + 22, ox + 17, oy + 23], fill=BOOT)
    else:
        draw.rectangle([ox + 8, oy + 19, ox + 10, oy + 22], fill=OUTLINE)
        draw.rectangle([ox + 8, oy + 19, ox + 9, oy + 21], fill=SOCK)
        draw.rectangle([ox + 8, oy + 22, ox + 11, oy + 23], fill=BOOT)
        draw.rectangle([ox + 13, oy + 19, ox + 15, oy + 22], fill=OUTLINE)
        draw.rectangle([ox + 13, oy + 19, ox + 14, oy + 21], fill=SOCK)
        draw.rectangle([ox + 13, oy + 22, ox + 16, oy + 23], fill=BOOT)


sheet = Image.new("RGBA", (FRAME_SIZE * FRAMES, FRAME_SIZE), (0, 0, 0, 0))
for index in range(FRAMES):
    frame_image = Image.new("RGBA", (FRAME_SIZE, FRAME_SIZE), (0, 0, 0, 0))
    frame_draw = ImageDraw.Draw(frame_image)
    draw_frame(frame_draw, 0, 0, index)
    sheet.paste(frame_image, (index * FRAME_SIZE, 0))
sheet.save(OUTPUT / "player_sheet.png")

ball = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
ball_draw = ImageDraw.Draw(ball)
ball_draw.ellipse([0, 0, 7, 7], fill=OUTLINE)
ball_draw.ellipse([1, 1, 6, 6], fill=BALL)
ball_draw.point((3, 2), fill=OUTLINE)
ball_draw.point((4, 2), fill=OUTLINE)
ball_draw.point((2, 4), fill=OUTLINE)
ball_draw.point((5, 4), fill=OUTLINE)
ball_draw.point((4, 5), fill=OUTLINE)
ball.save(OUTPUT / "ball.png")

preview = Image.new("RGBA", (sheet.width * 8, sheet.height * 8), (15, 27, 19, 255))
preview.paste(sheet.resize((sheet.width * 8, sheet.height * 8), Image.NEAREST), (0, 0))
preview.save(OUTPUT / "player_sheet_preview.png")

print("wrote", OUTPUT / "player_sheet.png")
print("wrote", OUTPUT / "ball.png")
print("wrote", OUTPUT / "player_sheet_preview.png")
