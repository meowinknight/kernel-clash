#!/usr/bin/env python3
"""Convert SuperTuxKart .spm (v1) characters to .glb, as described by characters/characters.json.

usage: spm2glb.py KARTS_DIR [ID ...]      (KARTS_DIR is stk-assets/karts)

Per character: "source" kart folder, "keep" textures (other geometry, i.e. the kart, is left
out), "drop_bones" (geometry attached to these goes too), "parents" (links to add to flattened
rigs) and "tips" (bones that get an end point at the middle of their geometry, to aim them by).

Only the rest pose is exported; the game poses bones itself. Bones are rebuilt with unit scale.
STK is left-handed (Y up, +Z forward); X is mirrored to get glTF's right-handed space.
Textures not in the kart folder are looked up in STK's shared ../textures. Pure stdlib.
"""
import argparse, json, math, os, struct
import xml.etree.ElementTree as ET

FPS = 25.0


class Reader:
    def __init__(self, data):
        self.d, self.o = data, 0

    def get(self, fmt):
        v = struct.unpack_from('<' + fmt, self.d, self.o)
        self.o += struct.calcsize('<' + fmt)
        return v if len(v) > 1 else v[0]

    def string(self):
        n = self.get('B')
        s = self.d[self.o:self.o + n].decode('utf-8', 'replace')
        self.o += n
        return s


def unpack_normal(p):
    v = []
    for s in (0, 10, 20):
        x = (p >> s) & 1023
        v.append((x - 1024) / 512 if x & 512 else x / 511)
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return [-v[0] / n, v[1] / n, v[2] / n]


def read_lrs(r):
    t = r.get('10f')
    n = math.sqrt(sum(c * c for c in t[3:7])) or 1.0
    x, y, z, w = (c / n for c in t[3:7])
    return ([-t[0], t[1], t[2]], [x, -y, -z, w], list(t[7:10]))


def mat(lrs):  # row-major 4x4 for column vectors
    (tx, ty, tz), (x, y, z, w), (a, b, c) = lrs
    return [[(1 - 2 * (y * y + z * z)) * a, 2 * (x * y - z * w) * b, 2 * (x * z + y * w) * c, tx],
            [2 * (x * y + z * w) * a, (1 - 2 * (x * x + z * z)) * b, 2 * (y * z - x * w) * c, ty],
            [2 * (x * z - y * w) * a, 2 * (y * z + x * w) * b, (1 - 2 * (x * x + y * y)) * c, tz],
            [0, 0, 0, 1]]


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def inverse(m):
    a = [list(r) + [float(i == j) for j in range(4)] for i, r in enumerate(m)]
    for c in range(4):
        p = max(range(c, 4), key=lambda i: abs(a[i][c]))
        a[c], a[p] = a[p], a[c]
        d = a[c][c]
        a[c] = [v / d for v in a[c]]
        for i in range(4):
            if i != c:
                f = a[i][c]
                a[i] = [v - f * u for v, u in zip(a[i], a[c])]
    return [r[4:] for r in a]


def lerp_lrs(p, q, t):
    s = -1 if sum(a * b for a, b in zip(p[1], q[1])) < 0 else 1
    r = [a * (1 - t) + s * b * t for a, b in zip(p[1], q[1])]
    n = math.sqrt(sum(c * c for c in r)) or 1.0
    mix = lambda a, b: [u * (1 - t) + v * t for u, v in zip(a, b)]
    return (mix(p[0], q[0]), [c / n for c in r], mix(p[2], q[2]))


def sample(keys, frame, j):
    if frame <= keys[0][0]:
        return keys[0][1][j]
    for (f0, a), (f1, b) in zip(keys, keys[1:]):
        if frame < f1:
            return lerp_lrs(a[j], b[j], (frame - f0) / (f1 - f0))
    return keys[-1][1][j]


def parse(path):
    r = Reader(open(path, 'rb').read())
    assert r.d[:2] == b'SP', 'not an spm file'
    r.o = 2
    b = r.get('B')
    assert b >> 3 == 1, 'unsupported spm version'
    skinned = b & 7 == 1
    flags = r.get('B')
    has_n, has_c, has_t = flags & 1, flags & 2, flags & 4
    r.get('6f')
    mats = [(r.string(), r.string()) for _ in range(r.get('H'))]
    bufs = []
    for _ in range(r.get('H')):
        for _ in range(r.get('H')):
            nv, ni, mid = r.get('IIH')
            m = dict(mat=mid, pos=[], nor=[], col=[], uv=[], jnt=[], wgt=[])
            for _ in range(nv):
                x, y, z = r.get('3f')
                m['pos'].append((-x, y, z))
                m['nor'].append(unpack_normal(r.get('I')) if has_n else [0, 1, 0])
                col = (255, 255, 255)
                if has_c and r.get('B') != 128:
                    col = r.get('3B')
                m['col'].append(col)
                uv = (0.0, 0.0)
                if mats[mid][0]:
                    uv = r.get('2e')
                    if mats[mid][1]:
                        r.get('2e')
                    if has_t:
                        r.get('I')
                m['uv'].append(uv)
                if skinned:
                    m['jnt'].append(r.get('4h'))
                    m['wgt'].append(r.get('4e'))
            m['idx'] = list(r.get('%d%s' % (ni, 'H' if nv > 255 else 'B')))
            bufs.append(m)
    arms, bind = [], 0
    if skinned:
        na = r.get('B')
        bind = r.get('H')
        for _ in range(na):
            used, n = r.get('HH')
            names = [r.string() for _ in range(n)]
            for _ in range(n):
                read_lrs(r)  # rest matrices: folded into the bind-frame pose below
            parents = [r.get('h') for _ in range(n)]
            keys = []
            for _ in range(r.get('H')):
                f = r.get('H')
                keys.append((f, [read_lrs(r) for _ in range(n)]))
            arms.append(dict(used=used, names=names, parents=parents, keys=keys))
    assert r.o == len(r.d), 'trailing data: %d of %d' % (r.o, len(r.d))
    return mats, bufs, arms, bind


def to_quat(m):  # orthonormalised rotation of a matrix, as x, y, z, w
    x, y = [m[i][0] for i in range(3)], [m[i][1] for i in range(3)]
    unit = lambda v: [c / (math.sqrt(sum(e * e for e in v)) or 1.0) for c in v]
    cross = lambda a, b: [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
    x = unit(x)
    d = sum(p * q for p, q in zip(x, y))
    y = unit([q - d * p for p, q in zip(x, y)])
    z = cross(x, y)
    r = [[x[i], y[i], z[i]] for i in range(3)]
    q = [0.5 * math.copysign(math.sqrt(max(0.0, 1 + a * r[0][0] + b * r[1][1] + c * r[2][2])), sg)
         for a, b, c, sg in ((1, -1, -1, r[2][1] - r[1][2]), (-1, 1, -1, r[0][2] - r[2][0]), (-1, -1, 1, r[1][0] - r[0][1]), (1, 1, 1, 1))]
    n = math.sqrt(sum(c * c for c in q))
    if q[3] < 1e-3:  # near 180 degrees the signs above are ambiguous: use the largest axis
        i = max(range(3), key=lambda k: r[k][k])
        j, k = (i + 1) % 3, (i + 2) % 3
        t = math.sqrt(max(0.0, 1 + r[i][i] - r[j][j] - r[k][k]))
        q = [0, 0, 0, (r[k][j] - r[j][k]) / (2 * t)]
        q[i], q[j], q[k] = t / 2, (r[j][i] + r[i][j]) / (2 * t), (r[k][i] + r[i][k]) / (2 * t)
        n = math.sqrt(sum(c * c for c in q))
    return [c / n for c in q]


class Glb:
    def __init__(self):
        self.bin = bytearray()
        self.j = dict(asset=dict(version='2.0', generator='spm2glb'), scene=0, scenes=[dict(nodes=[])],
                      nodes=[], meshes=[], accessors=[], bufferViews=[], materials=[], textures=[],
                      images=[], samplers=[dict(wrapS=10497, wrapT=10497)], skins=[], animations=[])

    def view(self, data):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.j['bufferViews'].append(dict(buffer=0, byteOffset=len(self.bin), byteLength=len(data)))
        self.bin += data
        return len(self.j['bufferViews']) - 1

    def acc(self, rows, typ, comp, norm=False, bounds=False):
        flat = [c for r in rows for c in r] if typ != 'SCALAR' else list(rows)
        code = {5126: 'f', 5123: 'H', 5121: 'B'}[comp]
        a = dict(bufferView=self.view(struct.pack('<%d%s' % (len(flat), code), *flat)),
                 componentType=comp, count=len(rows), type=typ)
        if norm:
            a['normalized'] = True
        if bounds:
            cols = list(zip(*rows)) if typ != 'SCALAR' else [rows]
            # round-trip through float32 so bounds match the stored data exactly
            f32 = lambda v: struct.unpack('<f', struct.pack('<f', v))[0]
            a['min'], a['max'] = [f32(min(c)) for c in cols], [f32(max(c)) for c in cols]
        self.j['accessors'].append(a)
        return len(self.j['accessors']) - 1

    def save(self, path):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.j['buffers'] = [dict(byteLength=len(self.bin))]
        js = json.dumps({k: v for k, v in self.j.items() if v != []}, separators=(',', ':')).encode()
        js += b' ' * (-len(js) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(self.bin)))
            f.write(struct.pack('<I4s', len(js), b'JSON') + js)
            f.write(struct.pack('<I4s', len(self.bin), b'BIN\0') + self.bin)


def convert(kart_dir, out, keep=(), parents=None, tips=(), drop_bones=(), **_):
    new_parents = parents or {}
    kart = ET.parse(os.path.join(kart_dir, 'kart.xml')).getroot()
    mats, bufs, arms, bind = parse(os.path.join(kart_dir, kart.get('model-file')))
    normal_maps = {m.get('name'): m.get('normal-map')
                   for m in ET.parse(os.path.join(kart_dir, 'materials.xml')).getroot()}
    g = Glb()
    j = g.j

    def texture(name):
        path = os.path.join(kart_dir, name)
        if not os.path.exists(path):
            path = os.path.join(kart_dir, '..', '..', 'textures', name)
        mime = 'image/jpeg' if name.endswith('.jpg') else 'image/png'
        j['images'].append(dict(name=os.path.splitext(name)[0], mimeType=mime,
                                bufferView=g.view(open(path, 'rb').read())))
        j['textures'].append(dict(source=len(j['images']) - 1, sampler=0))
        return dict(index=len(j['textures']) - 1)

    # Joint nodes. used_map: spm skin joint index -> skin joint slot.
    joints, ibm, used_map, base_of, tip_nodes = [], [], [], [], []
    slot_names = [n for a in arms for n in a['names'][:a['used']]]
    for a in arms:
        base = len(j['nodes'])
        base_of.append(base)
        world = {}

        def w(i):
            if i not in world:
                m = mat(sample(a['keys'], bind, i))
                world[i] = mul(w(a['parents'][i]), m) if a['parents'][i] >= 0 else m
            return world[i]
        first_used = sum(b['used'] for b in arms[:arms.index(a)])
        tip_at = {}
        for tip in tips:
            if tip in a['names']:
                slot = first_used + a['names'].index(tip)
                pts = [p for m in bufs for p, ji, wi in zip(m['pos'], m['jnt'], m['wgt'])
                       if not keep or mats[m['mat']][0] in keep
                       if any(q == slot and v > 0.5 for q, v in zip(ji, wi))]
                tip_at[tip] = [sum(c) / len(pts) for c in zip(*pts)]
        W = [w(i) for i in range(len(a['names']))]
        for i, name in enumerate(a['names']):
            if name in new_parents:
                a['parents'][i] = a['names'].index(new_parents[name])
        clean = [mat(([m[0][3], m[1][3], m[2][3]], to_quat(m), [1, 1, 1])) for m in W]
        for i, name in enumerate(a['names']):
            p = a['parents'][i]
            local = mul(inverse(clean[p]), clean[i]) if p >= 0 else clean[i]
            j['nodes'].append(dict(name=name, translation=[local[r][3] for r in range(3)], rotation=to_quat(local)))
            if i < a['used']:
                used_map.append(len(joints))
            joints.append(base + i)
            inv = inverse(clean[i])
            ibm.append([inv[r][c] for c in range(4) for r in range(4)])
        for tip, at in tip_at.items():
            i = a['names'].index(tip)
            inv = inverse(clean[i])
            j['nodes'].append(dict(name=tip + '.tip', translation=[sum(inv[r][c] * (at + [1])[c] for c in range(4)) for r in range(3)]))
            n = len(j['nodes']) - 1
            j['nodes'][base + i].setdefault('children', []).append(n)
            tip_nodes.append((n, at))
        for i, p in enumerate(a['parents']):
            if p >= 0:
                j['nodes'][base + p].setdefault('children', []).append(base + i)
            else:
                j['scenes'][0]['nodes'].append(base + i)
    for n, at in tip_nodes:  # joints too, so importers treat them as bones
        joints.append(n)
        ibm.append([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -at[0], -at[1], -at[2], 1])
    static_slot = 0
    if arms:  # vertices with no weights hang off the first root bone
        static_slot = next(i for i, p in enumerate(arms[0]['parents']) if p < 0)

    prims, flips, tris = [], 0, 0
    mat_ids = {}
    for m in bufs:
        tex = mats[m['mat']][0]
        if keep and tex not in keep:
            continue
        idx = []
        for k in range(0, len(m['idx']), 3):
            a, b, c = m['idx'][k:k + 3]
            if drop_bones:
                ji, wi = m['jnt'][a], m['wgt'][a]
                top = max(range(4), key=lambda q: wi[q])
                if ji[top] < 0 or wi[top] <= 0 or slot_names[ji[top]] in drop_bones:
                    continue
            idx += [a, c, b]
            p, q, r_ = m['pos'][a], m['pos'][c], m['pos'][b]
            u, v = [q[i] - p[i] for i in range(3)], [r_[i] - p[i] for i in range(3)]
            fn = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
            tris += 1
            flips += sum(x * y for x, y in zip(fn, m['nor'][a])) < 0
        if m['mat'] not in mat_ids:
            pbr = dict(metallicFactor=0.0, roughnessFactor=0.75)
            md = dict(name=os.path.splitext(tex)[0] or 'vertex_color', pbrMetallicRoughness=pbr)
            if tex:
                pbr['baseColorTexture'] = texture(tex)
                if normal_maps.get(tex):
                    md['normalTexture'] = texture(normal_maps[tex])
            j['materials'].append(md)
            mat_ids[m['mat']] = len(j['materials']) - 1
        attr = dict(POSITION=g.acc(m['pos'], 'VEC3', 5126, bounds=True), NORMAL=g.acc(m['nor'], 'VEC3', 5126),
                    TEXCOORD_0=g.acc(m['uv'], 'VEC2', 5126))
        if any(c != (255, 255, 255) for c in m['col']):
            # glTF vertex colours are linear
            attr['COLOR_0'] = g.acc([[(c / 255) ** 2.2 for c in col] for col in m['col']], 'VEC3', 5126)
        if arms:
            J, W = [], []
            for ji, wi in zip(m['jnt'], m['wgt']):
                pairs = [(used_map[a], b) for a, b in zip(ji, wi) if a >= 0 and b > 0]
                total = sum(b for _, b in pairs)
                pairs = [(a, b / total) for a, b in pairs] if total else [(static_slot, 1.0)]
                pairs += [(0, 0.0)] * (4 - len(pairs))
                J.append([a for a, _ in pairs])
                W.append([b for _, b in pairs])
            attr['JOINTS_0'], attr['WEIGHTS_0'] = g.acc(J, 'VEC4', 5123), g.acc(W, 'VEC4', 5126)
        prims.append(dict(attributes=attr, indices=g.acc(idx, 'SCALAR', 5123), material=mat_ids[m['mat']]))
    j['meshes'].append(dict(primitives=prims))
    node = dict(name='Mesh', mesh=0)
    if arms:
        j['skins'].append(dict(joints=joints, inverseBindMatrices=g.acc(ibm, 'MAT4', 5126)))
        node['skin'] = 0
    j['nodes'].append(node)
    j['scenes'][0]['nodes'].append(len(j['nodes']) - 1)

    g.save(out)
    print('%s: %d tris (%d disagree with normals), %d joints' % (
        out, tris, flips, len(joints)))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('karts_dir')
    ap.add_argument('ids', nargs='*')
    x = ap.parse_args()
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'characters')
    cast = json.load(open(os.path.join(out, 'characters.json')))
    for cid in x.ids or cast:
        convert(os.path.join(x.karts_dir, cast[cid]['source']), os.path.join(out, cid + '.glb'), **cast[cid])


if __name__ == '__main__':
    main()
