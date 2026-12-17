# Dibuja el logo de Stealth Buddies (1024x1024). Uso: python3 logo.py logo.png
# Necesita cairocffi (pip install cairocffi).
import cairocffi as cairo, math, sys
S = 1024
surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
c = cairo.Context(surf)

def rrect(x, y, w, h, r):
    c.new_sub_path()
    c.arc(x+w-r, y+r, r, -math.pi/2, 0); c.arc(x+w-r, y+h-r, r, 0, math.pi/2)
    c.arc(x+r, y+h-r, r, math.pi/2, math.pi); c.arc(x+r, y+r, r, math.pi, 3*math.pi/2)
    c.close_path()

def hexc(h, a=1):
    h = h.lstrip('#'); return tuple(int(h[i:i+2], 16)/255 for i in (0, 2, 4)) + (a,)

# Fondo: cuadrado redondeado, morado nocturno
rrect(24, 24, S-48, S-48, 190)
g = cairo.RadialGradient(512, 430, 40, 512, 512, 700)
g.add_color_stop_rgba(0, *hexc('#4a2a78')); g.add_color_stop_rgba(0.55, *hexc('#1d1230')); g.add_color_stop_rgba(1, *hexc('#0b0812'))
c.set_source(g); c.fill_preserve()
c.set_line_width(14); c.set_source_rgba(*hexc('#8a6cc4', 0.55)); c.stroke()

# Halo verde detrás de la daga (veneno)
g = cairo.RadialGradient(520, 560, 10, 520, 560, 380)
g.add_color_stop_rgba(0, *hexc('#5cff6a', 0.30)); g.add_color_stop_rgba(1, *hexc('#5cff6a', 0))
c.set_source(g); c.paint()

# Daga (vertical, luego girada)
ANG = math.radians(32); CX, CY = 512, 500
c.save(); c.translate(48, -10)
c.save(); c.translate(CX, CY); c.rotate(ANG); c.translate(-CX, -CY)
TIP = (512, 860)
# hoja
c.move_to(512-62, 430); c.line_to(512+62, 430); c.line_to(512+44, 700); c.line_to(*TIP); c.line_to(512-44, 700); c.close_path()
g = cairo.LinearGradient(450, 0, 574, 0)
g.add_color_stop_rgba(0, *hexc('#f4f7fb')); g.add_color_stop_rgba(0.5, *hexc('#c9d0db')); g.add_color_stop_rgba(0.51, *hexc('#8e97a6')); g.add_color_stop_rgba(1, *hexc('#5f6776'))
c.set_source(g); c.fill_preserve(); c.set_line_width(6); c.set_source_rgba(*hexc('#1a1424')); c.stroke()
# filo envenenado
c.move_to(512+44, 640); c.line_to(512+44, 700); c.line_to(*TIP); c.line_to(512-44, 700); c.line_to(512-44, 660)
c.curve_to(512-30, 690, 512-10, 650, 512, 690); c.curve_to(512+12, 640, 512+30, 680, 512+44, 640); c.close_path()
c.set_source_rgba(*hexc('#3fe05a', 0.92)); c.fill()
# guarda
rrect(512-165, 392, 330, 50, 25)
g = cairo.LinearGradient(0, 392, 0, 442); g.add_color_stop_rgba(0, *hexc('#f1c75a')); g.add_color_stop_rgba(1, *hexc('#8a5f18'))
c.set_source(g); c.fill_preserve(); c.set_source_rgba(*hexc('#1a1424')); c.set_line_width(6); c.stroke()
# empuñadura
rrect(512-32, 236, 64, 160, 14); c.set_source_rgba(*hexc('#4b2d1c')); c.fill_preserve(); c.set_source_rgba(*hexc('#1a1424')); c.stroke()
c.set_line_width(7); c.set_source_rgba(*hexc('#2a170d'))
for y in range(258, 392, 26):
    c.move_to(512-30, y); c.line_to(512+30, y+12); c.stroke()
# pomo con gema
c.arc(512, 214, 46, 0, 2*math.pi); g = cairo.RadialGradient(498, 198, 4, 512, 214, 46)
g.add_color_stop_rgba(0, *hexc('#ffe08a')); g.add_color_stop_rgba(1, *hexc('#8a5f18')); c.set_source(g); c.fill_preserve()
c.set_line_width(6); c.set_source_rgba(*hexc('#1a1424')); c.stroke()
c.arc(512, 214, 20, 0, 2*math.pi); c.set_source_rgba(*hexc('#3fe05a')); c.fill_preserve(); c.set_line_width(4); c.set_source_rgba(*hexc('#0f3a17')); c.stroke()
c.restore()

# Gota de veneno que cae de la punta (vertical en la imagen)
tx = CX + (TIP[0]-CX)*math.cos(ANG) - (TIP[1]-CY)*math.sin(ANG)
ty = CY + (TIP[0]-CX)*math.sin(ANG) + (TIP[1]-CY)*math.cos(ANG)
dx, dy, r = tx, ty + 95, 36
c.move_to(dx, dy - 2.4*r)
c.curve_to(dx + 0.25*r, dy - 1.4*r, dx + r, dy - 0.7*r, dx + r, dy)
c.arc(dx, dy, r, 0, math.pi)
c.curve_to(dx - r, dy - 0.7*r, dx - 0.25*r, dy - 1.4*r, dx, dy - 2.4*r)
g = cairo.RadialGradient(dx - 10, dy - 10, 2, dx, dy, r*1.6)
g.add_color_stop_rgba(0, *hexc('#b8ffbf')); g.add_color_stop_rgba(0.5, *hexc('#3fe05a')); g.add_color_stop_rgba(1, *hexc('#178a2c'))
c.set_source(g); c.fill_preserve(); c.set_line_width(5); c.set_source_rgba(*hexc('#0f3a17')); c.stroke()
c.restore()

# Huella de felino (druida), arriba a la izquierda
def paw(px, py, s):
    c.set_source_rgba(*hexc('#f2a93b', 0.95))
    c.save(); c.translate(px, py); c.scale(1.15, 0.95); c.arc(0, 0, 38*s, 0, 2*math.pi); c.restore(); c.fill()
    for ax, ay in ((-46, -52), (-16, -78), (18, -78), (48, -52)):
        c.save(); c.translate(px + ax*s, py + ay*s); c.scale(0.8, 1.05); c.arc(0, 0, 17*s, 0, 2*math.pi); c.restore(); c.fill()
paw(250, 330, 1.35)

surf.write_to_png(sys.argv[1])
