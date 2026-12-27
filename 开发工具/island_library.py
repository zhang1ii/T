"""Blender pipeline for the CC0 object library. Axes in metres, origin at stem or base.
Textures reference Poly Haven originals. Runtime mesh slots are rebound by island.gd.
"""
import bpy,bmesh,math,sys,shutil,json
from mathutils import Vector as V,Matrix
from pathlib import Path
root=Path(__file__).resolve().parents[1]
src=root/'美术源文件'/'素材库'
dst=root/'assets'/'island'
dst.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.filepaths.use_auto_save_temporary_files=False
namemap={'anthurium_botany_01':'Arum','calathea_orbifolia_01':'Calathea','fern_02':'Fern','pachira_aquatica_01':'Tree','shrub_02':'Shrub','periwinkle_plant':'Bloom','rock_moss_set_01':'Stone','rock_07':'Crag','rock_face_01':'Scarp','wooden_crate_01':'Lockbox','plastic_crate_02':'Tray','metal_toolbox':'Tools','Barrel_02':'Cask','lambis_shell':'Conch','painted_wooden_chair_01':'Chair','tool_cart':'Trolley','bananas':'Bunch'}
layout={}
report={}
for idx,(source,kind) in enumerate(namemap.items()):
 path=src/source
 data=json.loads((path/(source+'.gltf')).read_bytes())
 mats={}
 for m in data['materials']:
  tag=kind
  if kind=='Tree':tag='TreeBark' if 'bark' in m['name'] else 'TreeLeaf'
  mats[m['name']]=tag
 for f in (path/'textures').glob('*.jpg'):
  tag=kind
  if kind=='Tree':tag='TreeBark' if 'bark' in f.stem else 'TreeLeaf'
  slot=next((v for a,v in [('alpha','cut'),('opacity','cut'),('_diff_','color'),('_nor_gl_','normal'),('_arm_','arm'),('_rough_','arm')] if a in f.stem),None)
  if not slot:continue
  # The crate publishes both an Alpha and an opacity file. Use the same mask on every rebuild.
  if f.stem=='opacity' and (f.parent/'alpha.jpg').is_file():continue
  t=dst/(tag+'_'+slot+'.jpg')
  if not t.exists() or t.stat().st_size!=f.stat().st_size:shutil.copyfile(f,t)
 before=set(bpy.data.objects)
 bpy.ops.import_scene.gltf(filepath=str(path/(source+'.gltf')),import_pack_images=False)
 new=[o for o in bpy.data.objects if o not in before]
 groups={}
 for o in new:
  if o.type!='MESH':continue
  if kind=='Bunch' and 'bunch' not in o.name:
   bpy.data.objects.remove(o,do_unlink=True);continue
  key=kind
  if kind in ['Arum','Calathea','Fern','Tree','Shrub']:key+=o.name[-1].upper()
  if kind=='Stone':key+=o.name[-1]
  if kind=='Bloom':key+=o.name.split('_')[-2][-1]
  groups.setdefault(key,[]).append(o)
 for old,tag in mats.items():
  ma=bpy.data.materials.get(old)
  if ma is None:raise KeyError((source,old))
  ma.name=tag
  cut=dst/(tag+'_cut.jpg')
  if cut.exists():
   sh=ma.node_tree.nodes.get('Principled BSDF')
   img=ma.node_tree.nodes.new('ShaderNodeTexImage');img.location=(-300,-730)
   img.image=bpy.data.images.load(str(cut));img.image.colorspace_settings.name='Non-Color'
   ma.node_tree.links.new(img.outputs['Color'],sh.inputs['Alpha'])
   ma.surface_render_method='DITHERED'
 for j,(key,nodes) in enumerate(sorted(groups.items())):
  bpy.ops.object.select_all(action='DESELECT')
  for o in nodes:
   glob=o.matrix_world.copy()
   o.parent=None;o.matrix_world=glob
   o.select_set(True)
  bpy.context.view_layer.objects.active=nodes[0]
  if len(nodes)>1:bpy.ops.object.join()
  o=bpy.context.view_layer.objects.active
  o.name=key
  o.data.name=key
  bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
  # Plant pivots come from root positions. Solid objects sit flush on a flat surface.
  lo=V(tuple(min(p[i] for p in o.bound_box) for i in range(3)))
  hi=V(tuple(max(p[i] for p in o.bound_box) for i in range(3)))
  c=(lo+hi)*.5
  c.z=lo.z
  if kind in ['Arum','Calathea','Fern','Tree','Shrub','Bloom']:
   if abs(c.x)<o.dimensions.x*.45:c.x=0.
   if abs(c.y)<o.dimensions.y*.45:c.y=0.
   if -.27*o.dimensions.z<c.z<.05:c.z=0.
  o.data.transform(Matrix.Translation(-c))
  o.location=(0,0,0)
  layout[key]=V((idx%4*10.+(j%3)*2.9,(idx//4)*8.+j//3*3.4,0))
  report[key]={'size':[round(x,3) for x in hi-lo],'tri':len(o.data.loop_triangles),'pivot':[round(x,3) for x in c]}
  print('ASSET',key,report[key]['size'],report[key]['pivot'])
 for o in list(bpy.data.objects):
  if o.type=='EMPTY':bpy.data.objects.remove(o,do_unlink=True)
bpy.context.view_layer.update()
(root/'.godot'/'qa'/'library.json').write_text(json.dumps(report,indent=1))
for key,co in layout.items():bpy.data.objects[key].location=co
bpy.ops.wm.save_as_mainfile(filepath=str(root/'美术源文件'/'IslandLibrary.blend'),compress=True,relative_remap=True)
for key in layout:bpy.data.objects[key].location=(0,0,0)
for m in bpy.data.materials:
 m.use_nodes=False
 m.diffuse_color=(.5,.5,.5,1.)
bpy.context.view_layer.update()
bpy.ops.export_scene.gltf(filepath=str(dst/'library.glb'),export_yup=True,export_format='GLB',export_image_format='NONE',export_materials='EXPORT',export_tangents=True,export_cameras=False)

