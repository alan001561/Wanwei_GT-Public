"""墨潮珊庭的参数化材质原件。直接计算周期表面、切线坡度及粗糙度，无照片采样。"""
import struct, zlib
import numpy as np


def png(a):
    h, w, n = a.shape
    def block(k, v):
        return struct.pack('>I', len(v)) + k + v + struct.pack('>I', zlib.crc32(k + v) & 0xffffffff)
    data = np.ascontiguousarray(np.clip(a, 0, 1) * 255 + .5, dtype=np.uint8)
    return (b'\x89PNG\r\n\x1a\n' + block(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2 if n == 3 else 6, 0, 0, 0))
            + block(b'IDAT', zlib.compress(b''.join(b'\0' + row.tobytes() for row in data), 6)) + block(b'IEND', b''))


def make_textures():
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    tau = np.pi * 2
    rng = np.random.default_rng(420611)

    def noise(i, j=None, xx=x, yy=y):
        j = j or i
        u, v = xx * i, yy * j
        p = np.floor(u).astype('i')
        q = np.floor(v).astype('i')
        u -= p
        v -= q
        u, v = u*u*(3-2*u), v*v*(3-2*v)
        f = rng.uniform(-1, 1, (j, i)).astype('f')
        r0 = (1-u)*f[q % j, p % i] + u*f[q % j, (p+1) % i]
        r1 = (1-u)*f[(q+1) % j, p % i] + u*f[(q+1) % j, (p+1) % i]
        return r0*(1-v) + r1*v
    def fractal(k):
        return sum(noise(k*2**i)/1.85**i for i in range(5))
    def rgb(code):
        return np.array(list(bytes.fromhex(code)), dtype='f') / 255
    def mix(a, b, t):
        return rgb(a) + (rgb(b)-rgb(a))*np.clip(t[..., None], 0, 1)
    def layer(base, code, factor):
        return base + (rgb(code)-base)*np.clip(factor[..., None], 0, 1)
    def ridge(u, width=.1):
        return np.maximum(0, 1.-np.abs(((u+.5) % 1)-.5)/width)**1.8
    def emit(name, color, height, rough, metal=0., depth=1.8):
        # RG 存切线坡度，B 为粗糙度。基色作 sRGB，数字图不作色彩转换。
        dx, dy = [(np.roll(height, 1, i) - np.roll(height, -1, i))*depth for i in (1, 0)]
        scale = .5 / np.sqrt(1+dx*dx+dy*dy)
        detail = np.stack([.5+dx*scale, .5+dy*scale, rough+np.zeros_like(x)], -1)
        tex[name] = (png(color), png(detail), float(metal), float(np.mean(detail[:, :, 2])))
    tex = {}
    tide, grain, haze = fractal(3), fractal(11), fractal(6)
    sand, speck = noise(170), noise(390)
    line = y*9-x*2+tide*.74+grain*.25+sand*.035
    salt = ridge(line*2, .058)*np.clip(.6+tide, 0, 1)
    veins = ridge(line*.0+(x*6+y*2+haze*.55+grain*.075), .075)
    chips = np.clip((noise(91) + sand*.4-.68)*6, 0, 1)
    s = .48+tide*.13+grain*.16+np.sin(line*tau)*.045+sand*.07+speck*.04
    c = layer(mix('263c46','91aaa5',s),'d4c581',salt*.62+chips*.36)
    c = layer(layer(c,'142434',veins*.8),'749177',np.maximum(haze-.58,0)*.65)
    emit('slate', c, grain*.19+haze*.23+salt*.1-veins*.27+sand*.052+chips*.092, .68-grain*.11+salt*.21)
    # 沉积岩条带比脚下磨平的板岩明显，孔蚀区更暗。
    strata = y*15+x*3+tide*.81+grain*.21
    pits = np.clip((noise(54)+sand*.24-.53)*5, 0, 1)
    fold = np.sin(strata*tau)*.084 + ridge(strata,.18)*.18
    c = mix('182b3d','708187', .41+fold+tide*.2+grain*.15+sand*.11)
    c = layer(layer(c,'c2b595',salt*.6),'192737',pits*.74+veins*.4)
    emit('rock',c,fold+haze*.36+grain*.25-pits*.21+sand*.064+salt*.08,.82-haze*.1)
    # 贝壳生长纹随开口方向排布，外唇细密色带。
    growth = y*26+.45*np.sin(x*tau*2)+tide*.17+grain*.04
    bands = np.sin((x*13+y*3+haze*.25)*tau)*.5+.5
    scallops = np.clip((np.sin((x*6+np.sin(y*tau*3)*.4)*tau)+grain*.2)*3,0,1)
    c = mix('c0896d','fff0cb',.71+haze*.25+grain*.09+speck*.04)
    c = layer(c,'994843',(.16*bands+.62*ridge(growth,.19))*scallops)
    c = layer(c,'96ced1',ridge(growth*1.5,.25)*.31)
    emit('nacre',c,ridge(growth,.27)*.12+bands*.05+grain*.056,.31+sand*.05+bands*.07,.06)
    nodes = np.clip((noise(72)+.35*speck-.57)*5, 0, 1)
    emit('reef',layer(mix('64a4bb','faeddc',.68+tide*.17+grain*.12),'fffbd4',nodes*.85),
         grain*.16+nodes*.17+sand*.041,.46+noise(8)*.1)
    # 铜绿沿铸纹聚集。浅处保留窄金镶边。
    patina = np.clip((tide*.8+grain*.25+sand*.1-.17)*4,0,1)
    rule = ridge(y*4+.12*np.sin(x*tau*4),.083)
    c = layer(mix('75422b','f7d488',.61+grain*.19+sand*.12),'297470',patina*.88)
    emit('brass',layer(c,'ffe3a0',rule*.7),grain*.061+sand*.018+patina*.08+rule*.12,.35+patina*.35,.52)
    crack = ridge(x*12+y*3+haze*.9+grain*.07,.04)
    brush = ridge(y*5+np.sin(tau*x*6)*.13,.086)
    c = layer(mix('24505c','8ab9ac',.56+tide*.2+grain*.116),'143848',crack*.35)
    emit('glaze',layer(c,'f6cf83',brush*.94),grain*.044+brush*.06-crack*.05,.24+grain*.038,.08)
    rays = x*33+noise(5,2)*1.3+noise(21,3)*.75+noise(61,7)*.4
    w = .53+noise(42,4)*.23+np.sin(rays*tau)*.081+grain*.076+sand*.035
    emit('wood',layer(mix('452931','c58b5e',w),'442333',ridge(rays,.1)*.47),
         w*.24+noise(64,7)*.17+sand*.031,.58+noise(50,5)*.089)
    fibres = noise(7,86)*.09 + noise(192,12)*.058
    emit('paper',mix('db8b4b','fff1b8',.81+grain*.09+fibres+speck*.046),fibres*.13,.72)
    spine = ridge(x+.5,.063)
    ribs = ridge(y*18+abs(x-.5)*5+tide*.08,.19)
    c = mix('225e5a','b6d773',.43+haze*.23+fibres+spine*.61+ribs*.22)
    emit('leaf',c,ribs*.049+spine*.093+fibres*.2,.44+grain*.061)
    rice = np.maximum(0,noise(38,67)*1.37+.13)
    emit('rice',layer(mix('dfa854','fff4cd',.72+rice*.21+grain*.071),'6c9a4e',chips*nodes),rice*.23,.33)
    thread = np.sin((x+y)*tau*11)*np.cos((x-y)*tau*8)
    emit('hemp',mix('836049','eed8a3',.59+thread*.23+grain*.083+sand*.043),thread*.27+fibres*.51,.79)
    return tex
