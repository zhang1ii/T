"""Blender source for the shoal. Metres, +X from snout to tail, +Z up.
Run blender -b -t 2 --factory-startup --python 开发工具/reef_fish.py -- <output_dir>
Pass --blend after the output directory to retain the editable rig.
"""
from bisect import bisect_right
from math import cos, sin, sqrt, pi, tau
from pathlib import Path
import sys
import bpy
import bmesh
from mathutils import Vector

args = sys.argv[sys.argv.index("--")+1:]
out = Path(args[0]).resolve()
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start = 1
scene.frame_end = 31

def clamp(t):
    return max(0., min(1., t))

def mix(a, b, t):
    return a*(1.-t)+b*t

def rgb(code):
    return Vector(tuple((c/255.)**2.2 for c in bytes.fromhex(code)))

materials = {}
for name, roughness in [('Scale', .25), ('Fin', .34), ('Cheek', .29), ('Lens', .11)]:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    mat.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = roughness
    materials[name] = mat

# The unit spine is shared. Phase lag travels along the articulated caudal chain.
arm = bpy.data.armatures.new('ReefSpine')
rig = bpy.data.objects.new('ReefRig', arm)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
chain = ['Head', 'Spine', 'Waist', 'Tail', 'Fan']
joints = [0., .29, .48, .64, .81, 1.]
for i, name in enumerate(chain):
    bone = arm.edit_bones.new(name)
    bone.head, bone.tail = (joints[i]-.5, 0., 0.), (joints[i+1]-.5, 0., 0.)
    if i:
        bone.parent = arm.edit_bones[chain[i-1]]
        bone.use_connect = True
for side, name in [(-1, 'Port'), (1, 'Starboard')]:
    bone = arm.edit_bones.new(name)
    bone.head, bone.tail = (-.22, .045*side, -.021), (-.067, .175*side, -.061)
    bone.parent = arm.edit_bones['Head']
bpy.ops.object.mode_set(mode='POSE')
rig.animation_data_create()
for name, frames, gain, fan in [('Glide', 30, .15, .17), ('Thrash', 16, .39, .28), ('Breath', 48, .046, .095)]:
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    rig.animation_data.action = action
    for frame in range(0, frames+1, 2):
        phi = tau*frame/frames
        for i, label in enumerate(chain):
            p = rig.pose.bones[label]
            p.rotation_mode = 'XYZ'
            p.rotation_euler = (gain*.08*sin(2.*phi-i), 0., gain*[.063, .28, .51, .83, 1.12][i]*sin(phi-.98*i))
            p.keyframe_insert('rotation_euler', frame=frame+1, group=label)
        for side, label in [(-1, 'Port'), (1, 'Starboard')]:
            p = rig.pose.bones[label]
            p.rotation_mode = 'XYZ'
            p.rotation_euler = (fan*.48*cos(phi), side*fan*sin(phi), side*fan*.54*cos(phi))
            p.keyframe_insert('rotation_euler', frame=frame+1, group=label)
rig.animation_data.action = None
for p in rig.pose.bones:
    p.rotation_euler = (0., 0., 0.)
bpy.ops.object.mode_set(mode='OBJECT')

def along(points, t):
    u = clamp(t)*(len(points)-1)
    i = min(int(u), len(points)-2)
    return mix(Vector(points[i]), Vector(points[i+1]), u-i)

class Fish:
    """Loft a dorsoventral profile. Each station specifies x, back, belly and half-width."""
    def __init__(self, name, stations, palette):
        self.name, self.stations = name, stations
        self.xs = [p[0] for p in stations]
        self.vertices, self.polys, self.parts = [], [], []
        self.colors, self.uvs, self.fins = [], [], []
        back, side, belly, stripe = map(rgb, palette.split())
        loops = []
        for j in range((len(stations)-1)*5+1):
            i = min(j//5, len(stations)-2)
            x = mix(self.xs[i], self.xs[i+1], j/5-i)
            top, bottom, w = self.station(x)
            ring = []
            for k in range(28):
                a = tau*k/28.
                h = sin(a)
                z = mix(bottom, top, .5+h*.5)
                tone = mix(side, back, clamp(.08+h*1.03)**1.32)
                tone = mix(tone, belly, clamp(-h*1.37)**.91)
                tone = mix(tone, stripe, .38*clamp(1.-abs(h-.27)*3.2))
                ring.append(self.vert((x, w*cos(a), z), tone, (x, .5+h*.5)))
            if loops:
                self.join(loops[-1], ring, 'Scale')
            loops.append(ring)
        self.face(loops[0], 'Scale')
        self.face(loops[-1][::-1], 'Scale')

    def station(self, x):
        idx = min(len(self.xs)-2, max(0, bisect_right(self.xs, x)-1))
        a, b = self.stations[idx:idx+2]
        t = clamp((x-a[0])/(b[0]-a[0]))
        left, right = self.stations[max(0, idx-1)], self.stations[min(len(self.xs)-1, idx+2)]
        def slope(u, v, w):
            if (w-v)*(v-u) <= 0.: return 0.
            return 2.*(v-u)*(w-v)/(w-u)
        result = []
        for k in [1, 2, 3]:
            m = slope(left[k], a[k], b[k])
            n = slope(a[k], b[k], right[k])
            result.append(mix(a[k], b[k], t*t*(3.-2.*t)) + t*(1.-t)*((1.-t)*m-t*n))
        return result

    def vert(self, pos, color, uv=None, wing=0):
        x, y, z = pos
        self.vertices.append((x-.5, y, z))
        self.uvs.append(uv if uv is not None else (x, .5+z))
        self.colors.append((*((rgb(color) if isinstance(color, str) else color)), 1.))
        self.fins.append(wing)
        return len(self.vertices)-1

    def face(self, indices, mat):
        self.polys.append(indices)
        self.parts.append(list(materials).index(mat))

    def join(self, a, b, mat, closed=True):
        for i in range(0 if closed else 1, len(a)):
            self.face((a[i-1], a[i], b[i], b[i-1]), mat)

    def flank(self, x, z, side, offset=.0):
        top, bottom, width = self.station(x)
        h = (2.*z-top-bottom)/(top-bottom)
        return Vector((x, side*(offset+width*sqrt(max(0., 1.-h*h))), z))

    def oval(self, center, radii, color, mat='Cheek', steps=14):
        p = Vector(center)
        rx, ry, rz = radii
        prev = None
        for i in range(1, steps//2):
            a = i*tau/steps
            loop = [self.vert(p+Vector((rx*cos(tau*j/steps)*sin(a), ry*cos(a), rz*sin(tau*j/steps)*sin(a))), color)
                    for j in range(steps)]
            if prev: self.join(prev, loop, mat)
            else:
                top = self.vert(p+Vector((0, ry, 0)), color)
                for j in range(steps): self.face((loop[j-1], loop[j], top), mat)
            prev = loop
        bottom = self.vert(p-Vector((0, ry, 0)), color)
        for j in range(steps): self.face((prev[j], prev[j-1], bottom), mat)

    def stroke(self, points, radius, color, mat='Cheek', wing=0):
        pts = [Vector(p) for p in points]
        prev = None
        for i, p in enumerate(pts):
            d = (pts[min(i+1, len(pts)-1)]-pts[max(0, i-1)]).normalized()
            side = d.cross(Vector((0, 1, 0)) if abs(d.y)<.95 else Vector((0, 0, 1))).normalized()
            normal = d.cross(side)
            r = radius*(1.-.68*i/(len(pts)-1))
            ring = [self.vert(p+r*(side*cos(j*tau/6)+normal*sin(j*tau/6)), color, wing=wing) for j in range(6)]
            if prev: self.join(prev, ring, mat)
            else: self.face(ring[::-1], mat)
            prev = ring
        self.face(prev, mat)

    def face_details(self, eye, gill, mouth, iris):
        x, z, r = eye
        for s in [-1, 1]:
            p = self.flank(x, z, s)
            self.oval(p, (r*1.21, r*.45, r*1.19), '17222d', steps=18)
            self.oval(p+Vector((0, s*r*.25, 0)), (r, r*.41, r), iris, steps=18)
            self.oval(p+Vector((-r*.09, s*r*.5, 0)), (r*.71, r*.37, r*.71), '09131f', 'Lens', 18)
            self.oval(p+Vector((-r*.29, s*r*.84, r*.27)), (r*.18, r*.08, r*.18), 'ffffff', 'Lens', 10)
            for curve, col, thick in [(mouth, '40232b', .0032), (gill, '354653', .0039)]:
                pts = [along(curve, j/18.) for j in range(19)]
                self.stroke([self.flank(u, v, s, .0008) for u, v in pts], thick, col)
                if curve is gill:
                    self.stroke([self.flank(u-.006, v, s, .001) for u, v in pts], thick*.6, 'e3e4ba')
            self.oval(self.flank(x*.48, z*.47, s), (r*.17, r*.13, r*.116), '243039', steps=8)

    def web(self, roots, rim, hue, rays, wing=0, stiff=True):
        # A cambered fan, with raised, tapering rays along the membrane.
        prev = None
        col = rgb(hue)
        for i in range(2*rays+1):
            u = i/(2*rays)
            a, b = along(roots, u), along(rim, u)
            row = []
            arc = []
            for k in range(5):
                v = k/4.
                p = mix(a, b, v)
                p.y += (.006 if not wing else wing*.012)*sin(pi*v)*sin(pi*u)
                tint = col*(.59+.39*v+.11*cos(i*pi))
                row.append(self.vert(p, tint, (u, v), wing*v))
                arc.append(p)
            if prev: self.join(prev, row, 'Fin', False)
            prev = row
            if i%2==0 and stiff:
                self.stroke(arc, .00175 if i==0 else .00102, mix(col, rgb('fff1cf'), .22), 'Fin', wing)

    def crest(self, begin, end, outline, color, rays=12, ventral=False):
        root = []
        for i in range(rays+1):
            x = mix(begin, end, i/rays)
            z = self.station(x)[int(ventral)]
            root.append((x, 0., z*.91))
        self.web(root, [(x, 0., z) for x, z in outline], color, rays)

    def pair(self, x, z, width, outline, color, rays=10, stiff=True):
        for s in [-1, 1]:
            root = [(x, width*s, z+.017), (x+.006, width*s, z-.018)]
            self.web(root, [(u, y*s, v) for u, y, v in outline], color, rays, s, stiff)

    def tail(self, outline, hue):
        x = self.xs[-1]-.013
        top, bottom, _ = self.station(x)
        self.web([(x, 0., top*.98), (x, 0., bottom*.98)], [(u, 0., z) for u, z in outline], hue, 18)

    def finish(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.vertices, [], self.polys)
        for m in materials.values(): mesh.materials.append(m)
        for poly, part in zip(mesh.polygons, self.parts):
            poly.material_index = part
            poly.use_smooth = True
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        uv = mesh.uv_layers.new(name='Flank')
        pigment = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
        mesh.color_attributes.active_color = pigment
        for i, val in enumerate(self.colors): pigment.data[i].color = val
        for loop in mesh.loops:
            u, v = self.uvs[loop.vertex_index]
            uv.data[loop.index].uv = (u, 1.-v)
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        scene.collection.objects.link(obj)
        obj.parent = rig
        obj.modifiers.new('Shoal skin', 'ARMATURE').object = rig
        groups = {b.name:obj.vertex_groups.new(name=b.name) for b in arm.bones}
        centers = [.205, .412, .568, .735, .929]
        for i, (x, _, _) in enumerate(self.vertices):
            x += .5
            left = max(0, min(3, bisect_right(centers, x)-1))
            ratio = clamp((x-centers[left])/(centers[left+1]-centers[left]))
            fin = self.fins[i]
            blend = .85*abs(fin)
            if fin: groups['Port' if fin<0 else 'Starboard'].add([i], blend, 'REPLACE')
            for j, w in [(left, 1.-ratio), (left+1, ratio)]:
                if w>0: groups[chain[j]].add([i], w*(1.-blend), 'REPLACE')
        print(self.name, len(mesh.vertices), 'verts', len(mesh.polygons), 'faces')

# Silver sardine. A narrow spindle and deeply forked tail.
f = Fish('fish_silver', [
    (0., .013, -.015, .008), (.055, .05, -.041, .031), (.147, .078, -.068, .051),
    (.296, .086, -.092, .064), (.454, .082, -.081, .062), (.615, .06, -.05, .05),
    (.786, .024, -.021, .018), (.837, .026, -.022, .014)], '215978 8abecd ecf9ed 88efdf')
f.face_details((.105, .018, .024), [(.171, .042), (.202, .014), (.191, -.031), (.153, -.053)],
               [(0., -.002), (.032, -.015), (.075, -.014)], 'f8d779')
f.crest(.417, .552, [(.453, .169), (.505, .12), (.564, .091)], '568790')
f.crest(.656, .776, [(.707, -.075), (.749, -.053), (.774, -.041)], 'b6d8d3', 9, True)
f.pair(.203, -.021, .051, [(.35, .091, -.038), (.315, .085, -.069), (.244, .067, -.062)], 'a1c2b3')
f.pair(.419, -.069, .025, [(.512, .055, -.107), (.46, .049, -.114)], 'd6e1bd', 5, False)
f.tail([(1., .128), (.974, .081), (.896, .001), (.978, -.083), (1., -.129)], '476f78')
f.finish()

# Blue parrotfish. High forehead, fused dental plates and continuous dorsal.
f = Fish('fish_parrot', [
    (0., .014, -.029, .017), (.044, .069, -.072, .046), (.116, .144, -.119, .083),
    (.25, .165, -.152, .114), (.42, .151, -.153, .116), (.594, .127, -.114, .091),
    (.76, .053, -.052, .042), (.814, .053, -.049, .033)], '155659 26b896 9ad4a8 4199a7')
f.face_details((.118, .053, .025), [(.211, .085), (.256, .006), (.236, -.058), (.196, -.091)],
               [(0., -.021), (.046, -.025), (.096, -.041)], 'ffab3c')
f.oval((.018, .0, .002), (.021, .037, .026), 'f1e3b5')
f.oval((.02, .0, -.031), (.018, .028, .014), 'e5c9a2')
f.crest(.185, .726, [(.215, .211), (.355, .217), (.5, .19), (.648, .181), (.77, .129)], '097878', 22)
f.crest(.475, .728, [(.538, -.181), (.664, -.153), (.746, -.115)], '198882', 13, True)
f.pair(.237, -.008, .115, [(.464, .182, -.009), (.415, .177, -.093), (.297, .137, -.104)], '2089b2', 14)
f.tail([(.997, .164), (.944, .085), (.926, 0.), (.951, -.103), (.997, -.157)], '29857e')
for s in [-1, 1]:
    f.stroke([f.flank(x, z, s, .002) for x, z in [(.039, .019), (.091, .024), (.121, .012), (.175, .037), (.218, .025)]], .009, 'ef887c')
f.finish()

# Flying fish. Broad wing-like pectorals and a longer lower caudal lobe.
f = Fish('fish_flying', [
    (0., .02, -.016, .017), (.055, .053, -.041, .041), (.142, .079, -.069, .069),
    (.299, .084, -.08, .086), (.421, .075, -.077, .082), (.657, .049, -.051, .046),
    (.801, .02, -.024, .022), (.836, .021, -.019, .017)], '162c6e 3b85b8 ebf0dc 98bed2')
f.face_details((.107, .023, .032), [(.193, .038), (.221, -.002), (.191, -.051)],
               [(0., .004), (.061, -.01), (.091, -.02)], 'daeacc')
f.crest(.597, .764, [(.664, .127), (.75, .077), (.788, .05)], '4473ad')
f.crest(.647, .751, [(.711, -.091), (.77, -.053)], 'acbada', 8, True)
f.pair(.211, -.003, .079, [(.395, .355, .084), (.665, .46, .103), (.795, .453, .082),
        (.646, .314, .019), (.516, .223, -.039), (.417, .115, -.059)], '3a6fbd', 24)
f.pair(.476, -.052, .045, [(.721, .235, -.063), (.688, .15, -.085), (.544, .083, -.079)], '618abd', 9)
f.tail([(.953, .121), (.936, .061), (.886, .0), (.967, -.108), (1., -.19)], '294676')
f.finish()

# Striped bonito. Stout shoulders, a stepped dorsal and paired rows of finlets.
f = Fish('fish_bonito', [
    (0., .013, -.011, .008), (.058, .068, -.049, .05), (.193, .121, -.108, .095),
    (.333, .141, -.124, .11), (.47, .116, -.113, .091), (.61, .077, -.073, .068),
    (.754, .029, -.023, .029), (.838, .015, -.012, .019)], '111d43 557794 dce0d7 7498af')
f.face_details((.106, .023, .022), [(.177, .064), (.232, .029), (.217, -.046), (.16, -.086)],
               [(0., .001), (.075, -.018), (.153, -.036)], 'ded096')
f.crest(.24, .475, [(.255, .229), (.281, .195), (.397, .157), (.473, .121)], '303d56')
f.crest(.52, .635, [(.606, .182), (.595, .126), (.655, .091)], '405472')
f.crest(.55, .649, [(.62, -.159), (.623, -.101), (.669, -.072)], '8799a8', 9, True)
f.pair(.23, -.003, .101, [(.432, .16, .026), (.39, .139, -.019), (.308, .134, -.053)], '405470', 12)
for i in range(7):
    x = .648+.024*i
    for lower in [False, True]:
        h = f.station(x)[int(lower)]
        f.crest(x, x+.02, [(x+.021, h+(-1 if lower else 1)*(.021-.001*i)), (x+.024, h)], 'cfb565', 3, lower)
f.tail([(.999, .192), (.955, .089), (.889, 0.), (.955, -.089), (.999, -.192)], '293d56')
f.finish()

# Amberjack. Thick trunk narrowing into a gold sickle tail.
f = Fish('fish_amber', [
    (0., .009, -.018, .014), (.065, .063, -.052, .042), (.157, .107, -.087, .072),
    (.291, .132, -.119, .097), (.482, .117, -.109, .089), (.634, .077, -.073, .053),
    (.77, .029, -.025, .023), (.81, .024, -.021, .019)], '626838 9caa94 f8ebbf e4c647')
f.face_details((.113, .024, .022), [(.189, .057), (.225, .002), (.209, -.052), (.161, -.074)],
               [(0., -.004), (.052, -.017), (.117, -.035)], 'ffcc59')
f.crest(.234, .361, [(.264, .177), (.31, .157), (.375, .141)], '857d46', 7)
f.crest(.368, .745, [(.424, .214), (.461, .164), (.62, .113), (.763, .056)], '939049', 19)
f.crest(.499, .751, [(.548, -.171), (.594, -.124), (.76, -.049)], 'd9ad3c', 15, True)
f.pair(.217, -.009, .089, [(.446, .148, .031), (.36, .139, -.046), (.286, .11, -.056)], 'd7a332')
f.tail([(1., .205), (.972, .113), (.894, 0.), (.963, -.102), (.991, -.189)], 'e3ad2c')
f.finish()

# Pennant butterflyfish. Compressed diamond body, projecting snout and trailing banner.
f = Fish('fish_pennant', [
    (0., -.024, -.065, .011), (.091, .032, -.085, .039), (.19, .144, -.177, .062),
    (.342, .254, -.217, .085), (.483, .279, -.223, .092), (.618, .214, -.174, .071),
    (.735, .089, -.071, .036), (.807, .055, -.042, .018)], 'dfcea0 f0ebce fff0c6 e5dbb2')
f.face_details((.171, .031, .035), [(.268, .108), (.306, .015), (.267, -.083), (.212, -.105)],
               [(0., -.047), (.045, -.049), (.086, -.061)], 'eead48')
f.crest(.291, .705, [(.421, .398), (.57, .509), (.798, .565), (.952, .54), (.782, .532),
        (.622, .476), (.511, .344), (.657, .303), (.813, .185)], 'ebe6ce', 27)
f.crest(.331, .743, [(.414, -.278), (.599, -.231), (.794, -.134)], 'e1ac3c', 14, True)
f.pair(.281, -.031, .077, [(.525, .142, .003), (.505, .137, -.081), (.368, .114, -.121)], 'd8b055')
f.tail([(.971, .109), (.998, .051), (1., -.018), (.974, -.112)], 'f1bb39')
f.finish()

# Goatfish. Crimson cheek, twin barbels and two separate dorsal fins.
f = Fish('fish_goat', [
    (0., -.012, -.049, .011), (.057, .032, -.068, .042), (.144, .094, -.089, .068),
    (.295, .114, -.101, .084), (.491, .082, -.097, .068), (.648, .052, -.061, .047),
    (.77, .024, -.029, .026), (.823, .028, -.026, .018)], '9f3741 e48a6e f4c992 b84d47')
f.face_details((.129, .032, .023), [(.201, .034), (.244, -.003), (.22, -.065), (.184, -.078)],
               [(0., -.032), (.058, -.045), (.097, -.052)], 'fbd573')
for s in [-1, 1]:
    f.stroke([(.037, .012*s, -.054), (.057, .018*s, -.118), (.133, .044*s, -.193),
              (.212, .065*s, -.227), (.255, .079*s, -.221)], .006, 'fbba80')
f.crest(.211, .362, [(.253, .214), (.318, .162), (.376, .14)], 'ca5f47')
f.crest(.52, .715, [(.556, .144), (.68, .108), (.744, .076)], 'df854a')
f.crest(.545, .7, [(.609, -.123), (.72, -.089)], 'e9a765', 10, True)
f.pair(.221, -.018, .081, [(.401, .12, -.081), (.33, .119, -.106), (.268, .094, -.082)], 'efa95b')
f.tail([(1., .134), (.976, .079), (.902, -.002), (.97, -.088), (.991, -.152)], 'cc5842')
f.finish()

# Star puffer. Bulging ventral arc, a little beak, tiny paddles and rear-set fins.
f = Fish('fish_puffer', [
    (0., .045, -.006, .019), (.055, .106, -.059, .084), (.168, .174, -.162, .148),
    (.332, .19, -.226, .18), (.487, .166, -.204, .157), (.652, .106, -.117, .103),
    (.762, .052, -.048, .055), (.823, .038, -.036, .034)], '57452c a88952 f7edcc 7e684d')
f.face_details((.152, .077, .045), [(.222, .029), (.243, -.021), (.234, -.045)],
               [(0., .014), (.035, .001), (.056, .008)], 'a7cebc')
f.oval((.012, .0, .026), (.014, .034, .017), 'f8e6b7')
f.crest(.566, .721, [(.674, .201), (.749, .141), (.757, .081)], 'c59f57')
f.crest(.611, .736, [(.71, -.156), (.761, -.1)], 'c29859', 9, True)
f.pair(.247, -.016, .169, [(.357, .247, .047), (.404, .253, -.019), (.336, .236, -.09)], 'e0b968', 12)
f.tail([(.976, .134), (1., .063), (1., -.061), (.977, -.134)], '80683e')
f.finish()

# Lionfish. Isolated leading spines, a scalloped dorsal and spreading striped fins.
f = Fish('fish_lion', [
    (0., .027, -.041, .019), (.059, .087, -.096, .065), (.17, .156, -.137, .115),
    (.312, .193, -.169, .134), (.454, .177, -.137, .109), (.637, .119, -.094, .072),
    (.741, .072, -.051, .044), (.815, .051, -.043, .031)], '64302b c36944 ebb888 9b4935')
f.face_details((.13, .059, .034), [(.196, .071), (.25, .012), (.244, -.056), (.181, -.092)],
               [(0., .006), (.065, -.033), (.16, -.056)], 'f6b273')
for s in [-1, 1]:
    f.stroke([f.flank(.144, .084, s), (.155, s*.107, .171), (.19, s*.128, .224)], .012, 'b46039')
    f.stroke([(.055, s*.04, -.083), (.066, s*.07, -.13), (.105, s*.084, -.164)], .009, 'd98e54')
for i in range(11):
    x = .188+i*.043
    h = f.station(x)[0]
    end = x+.025+i*.009
    tip = h+.164+.072*sin(.33*i+.09)-i*.008
    f.stroke([(x, 0., h*.89), (mix(x, end, .55), 0., mix(h, tip, .6)), (end, 0., tip)], .008, 'e4a16f', 'Fin')
    f.crest(x, x+.047, [(end, tip-.018), (end+.011, tip-.073), (end+.024, h+.067)], 'a04c37', 4)
f.crest(.642, .766, [(.729, .203), (.822, .161), (.818, .091)], 'bb653b', 9)
f.crest(.512, .749, [(.607, -.243), (.744, -.189), (.815, -.123)], 'b95737', 13, True)
f.pair(.218, -.016, .13, [(.475, .284, .118), (.724, .398, .087), (.753, .43, -.073),
        (.682, .419, -.218), (.568, .354, -.304), (.415, .238, -.317), (.291, .154, -.206)], 'd39765', 24)
f.tail([(.938, .132), (.996, .081), (1., -.064), (.938, -.14)], 'bf714f')
f.finish()

# Mahi-mahi. Blunt steep brow, electric blue dorsal ribbon and yellow sickle tail.
f = Fish('fish_mahi', [
    (0., .007, -.03, .012), (.026, .083, -.053, .044), (.078, .125, -.071, .066),
    (.184, .149, -.099, .093), (.339, .137, -.114, .098), (.531, .097, -.089, .072),
    (.692, .045, -.045, .039), (.795, .017, -.019, .018), (.828, .019, -.017, .015)], '087578 66b137 fcea70 93ce42')
f.face_details((.092, .017, .019), [(.172, .074), (.207, .023), (.19, -.06), (.144, -.076)],
               [(0., -.013), (.064, -.022), (.129, -.035)], 'ebc14c')
f.crest(.069, .804, [(.141, .219), (.292, .201), (.445, .172), (.606, .113), (.724, .077), (.826, .038)], '1c509f', 36)
f.crest(.422, .75, [(.483, -.147), (.628, -.109), (.803, -.047)], 'b8b438', 19, True)
f.pair(.193, .0, .093, [(.396, .157, .055), (.361, .159, -.007), (.282, .123, -.042)], '157e7b')
f.pair(.23, -.071, .023, [(.392, .092, -.138), (.354, .081, -.153), (.283, .06, -.111)], 'bed043', 8, False)
f.tail([(1., .172), (.977, .124), (.903, .041), (.876, .001), (.929, -.061), (.998, -.168)], 'efbc22')
f.finish()

# Cutlassfish. Tapering ribbon without a tail fan, needle jaw and many fin rays.
f = Fish('fish_ribbon', [
    (.0, .0, -.012, .004), (.042, .021, -.021, .013), (.092, .039, -.031, .022),
    (.16, .048, -.04, .023), (.291, .05, -.047, .021), (.449, .043, -.042, .0165),
    (.624, .034, -.029, .012), (.766, .018, -.019, .008), (.94, .007, -.005, .003),
    (1., .0014, -.001, .001)], '466d91 aaccdc f3f2ea 8ba3ad')
f.face_details((.071, .008, .0146), [(.092, .024), (.111, .009), (.108, -.017), (.094, -.024)],
               [(.0, -.003), (.033, -.011), (.064, -.013), (.082, -.019)], 'f5db8b')
f.crest(.09, .936, [(.118, .088), (.193, .079), (.31, .077), (.47, .062), (.62, .051),
                   (.788, .03), (.956, .012)], '8ab5c1', 62)
f.pair(.12, -.004, .019, [(.202, .046, -.016), (.179, .041, -.032), (.14, .03, -.026)], '93bfc8', 9)
for s in [-1, 1]:
    f.stroke([f.flank(x, z, s, .001) for x, z in [(.109, .002), (.146, -.004), (.204, -.021),
              (.33, -.029), (.52, -.019), (.72, -.016), (.861, -.009)]], .0016, '557486')
f.finish()

# Lanternfish. Oversized eye, adipose fin and a row of pearl photophores on each flank.
f = Fish('fish_lantern', [
    (.0, .029, -.034, .035), (.043, .085, -.074, .063), (.117, .127, -.119, .089),
    (.218, .141, -.147, .098), (.397, .119, -.138, .085), (.552, .076, -.084, .059),
    (.726, .038, -.038, .026), (.816, .037, -.038, .026)], '0f1832 283c64 687682 384477')
f.face_details((.134, .039, .062), [(.226, .092), (.269, .046), (.278, -.019), (.248, -.081), (.202, -.117)],
               [(0., -.012), (.038, -.041), (.11, -.059), (.191, -.071)], '6de5dc')
f.crest(.348, .53, [(.426, .236), (.497, .207), (.536, .143), (.58, .096)], '374b71')
f.crest(.682, .756, [(.727, .079), (.751, .083), (.766, .061)], '66a9ae', 5)
f.crest(.469, .707, [(.553, -.196), (.624, -.137), (.739, -.071)], '4b5d86', 14, True)
f.pair(.275, -.019, .05, [(.486, .156, -.002), (.481, .139, -.05), (.33, .118, -.081)], '514d89')
f.pair(.345, -.118, .036, [(.465, .112, -.205), (.421, .089, -.212), (.362, .059, -.172)], '537594', 8, False)
f.tail([(1., .144), (.988, .077), (.929, .0), (.987, -.081), (.998, -.152)], '566580')
for s in [-1, 1]:
    for j in range(13):
        x = .256+.042*j
        z = f.station(x)[1]*(.69+.096*sin(j*.91))
        r = .009 if j < 8 else .006
        f.oval(f.flank(x, z, s, .001), (r, .004, r*.82), '90ffdf', 'Lens', 8)
f.finish()

bpy.context.view_layer.update()
bpy.ops.export_scene.gltf(filepath=str(out/'reef_fish.glb'), export_format='GLB', export_yup=True,
    export_materials='EXPORT', export_vertex_color='ACTIVE', export_all_vertex_colors=True,
    export_skins=True, export_animations=True, export_animation_mode='ACTIONS', export_force_sampling=True,
    export_frame_range=False, export_anim_slide_to_zero=True, export_rest_position_armature=True)
if '--blend' in args:
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'ReefFish.blend'))
