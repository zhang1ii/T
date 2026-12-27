"""Outfit the two residents for the island workshop. Originals remain under 原版记录."""
from pathlib import Path
import bpy,bmesh,math
from mathutils import Vector
here=Path(__file__).parent
root=here.parent
bpy.ops.wm.open_mainfile(filepath=str(here/'原版记录'/'Residents.blend'),load_ui=False)
bpy.context.preferences.filepaths.save_version=0
colors={'Washcloth':'97b1a7','Bandana':'994327','Flannel':'d5b875','Denim':'243841','Jeans':'283b46','Ivy':'344950','Chestnut':'3b2724','ChefSkin':'aa633e','MarinerSkin':'995638','Grizzle':'625851','Ash':'a99e8d','Salt':'cbbda7','Sweater':'173639','Oilskin':'cc8933','Lip':'944f46','Badge':'d8bd82','Ribbing':'99492e','Leather':'644234','WhiteEye':'efe3cc','Suntrim':'e9b86a','Lid':'6a3728'}
for m in bpy.data.materials:
 if m.name not in colors:continue
 c=tuple((a/255.)**2.2 for a in bytes.fromhex(colors[m.name]))+(1.,)
 m.diffuse_color=c
 if m.node_tree:
  sh=m.node_tree.nodes.get('Principled BSDF')
  if sh:sh.inputs['Base Color'].default_value=c
chest=bpy.data.objects['XiaTorso']
bm=bmesh.new()
bm.from_mesh(chest.data)
letters=[]
for f in bm.faces:
 p=f.calc_center_median()
 if .002<p.x<.097 and p.y<-.183 and .251<p.z<.311 and chest.data.materials[f.material_index].name=='Ink':letters.append(f)
print('Glyphs',len(letters),0)
bmesh.ops.delete(bm,geom=letters,context='FACES')
bm.to_mesh(chest.data)
bm.free()
font=bpy.data.curves.new('badge','FONT')
font.body='SINA'
font.align_x='CENTER';font.align_y='CENTER'
font.extrude=.00046
font.size=.025
ob=bpy.data.objects.new('badge',font)
bpy.context.collection.objects.link(ob)
ob.rotation_euler.x=math.pi/2
ob.location=(.048,-.187,1.155)
font.materials.append(bpy.data.materials['Ink'])
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active=ob
ob.select_set(True)
bpy.ops.object.convert(target='MESH')
chest.select_set(True)
bpy.context.view_layer.objects.active=chest
bpy.ops.object.join()
for ob in bpy.context.scene.objects:
 ob.name=ob.name.replace('Xia','Sina').replace('Lao','Manu')
 ob.data.name=ob.name
bpy.data.objects['ManuRoot'].location.x=0.
bpy.ops.export_scene.gltf(filepath=str(root/'assets'/'residents.glb'),export_format='GLB',export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_yup=True,export_materials='EXPORT',export_cameras=False)
bpy.data.objects['ManuRoot'].location.x=1.15
bpy.ops.wm.save_as_mainfile(filepath=str(root/'美术源文件'/'Residents.blend'),compress=True)

