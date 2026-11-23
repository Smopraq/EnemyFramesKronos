# White + alpha 32x32 TGAs for the settings panel (tinted in game with SetVertexColor).
# Same format as media\glow_*.tga: type 2, 32 bit, descriptor 40 (8 alpha bits, top-left origin).
import math, struct, sys

N, SS = 32, 4  # size, supersampling per axis

def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))

def stroke(points, half):
    def inside(x, y):
        return any(seg_dist(x, y, *points[i], *points[i + 1]) <= half for i in range(len(points) - 1))
    return inside

def disc(cx, cy, r):
    return lambda x, y: math.hypot(x - cx, y - cy) <= r

def render(inside):
    px = []
    for y in range(N):
        for x in range(N):
            hits = sum(inside(x + (i + 0.5) / SS, y + (j + 0.5) / SS) for i in range(SS) for j in range(SS))
            px.append(round(255 * hits / (SS * SS)))
    return px

def write(path, alpha):
    with open(path, "wb") as f:
        f.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, N, N, 32, 40))
        for a in alpha:
            f.write(bytes((255, 255, 255, a)))

out = sys.argv[1]
write(out + "/ui_check.tga", render(stroke([(7, 16.5), (13, 22.5), (25, 9.5)], 2.6)))
write(out + "/ui_arrow.tga", render(stroke([(8, 12), (16, 20), (24, 12)], 2.4)))
write(out + "/ui_knob.tga", render(disc(16, 16, 14.5)))
write(out + "/ui_close.tga", render(lambda x, y: stroke([(9, 9), (23, 23)], 1.9)(x, y) or stroke([(23, 9), (9, 23)], 1.9)(x, y)))
