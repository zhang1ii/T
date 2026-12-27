from pathlib import Path
import bpy,bmesh
from mathutils import Vector
here=Path(__file__).parent
root=here.parent
bpy.ops.wm.open_mainfile(filepath=str(here/'原版记录'/'WhiteSailBay.blend'),load_ui=False)
bpy.context.preferences.filepaths.save_version=0
# Keep the new wharf separate from the moving instruments and old beacons.
for name in ['Breakfast','Brunch','Canister']:
 ob=bpy.data.objects.get(name)
 if ob:bpy.data.objects.remove(ob,do_unlink=True)
helm=bpy.data.objects["Helm"]
data=helm.data
bm=bmesh.new();bm.from_mesh(data)
delta=Vector((.124,-.295,-.058))
group=[v for v in bm.verts if -.36<v.co.x<-.245 and -1.14<v.co.y<-.821 and v.co.z>1.029]
# Include the beveled underside of the lever housing, keeping the console top intact.
selected=set()
while group:
 v=group.pop()
 if v in selected:continue
 selected.add(v)
 for e in v.link_edges:group.append(e.other_vert(v))
assert 80<len(selected)<950,len(selected)
for v in selected:v.co+=delta
print("Throttle",len(selected),len(bm.verts))
def bracket(p,d,name,r=.007):
 temp=bmesh.new()
 bmesh.ops.create_cube(temp,size=1)
 for q in temp.verts:q.co=Vector(p)+Vector((q.co.x*d[0],q.co.y*d[1],q.co.z*d[2]))
 bmesh.ops.bevel(temp,geom=list(temp.edges),offset=min(r,min(d)*.39),segments=3,affect='EDGES')
 mat=data.materials.find(name)
 assert mat>=0,name
 mapping={q:bm.verts.new(q.co) for q in temp.verts}
 for face in temp.faces:
  f=bm.faces.new([mapping[q] for q in face.verts])
  f.material_index=mat
  for layer in bm.loops.layers.float_color.values():
   for l in f.loops:l[layer]=(1,1,1,1)
  for layer in bm.loops.layers.color.values():
   for l in f.loops:l[layer]=(1,1,1,1)
 temp.free()
bracket((-.21,-1.254,.946),(.204,.366,.066),'Gunmetal')
bracket((-.247,-1.135,.895),(.134,.146,.087),'Iron')
bracket((-.183,-1.276,.981),(.122,.321,.018),'Brass')
bm.to_mesh(data);bm.free();data.update()
bpy.data.objects['Throttle'].location=Vector((-.183,-1.274,1.068))
stored={ob.name:ob.location.copy() for ob in bpy.context.scene.objects}
for ob in bpy.context.scene.objects:ob.location=(0,0,0)
bpy.context.view_layer.update()
bpy.ops.export_scene.gltf(filepath=str(root/'assets'/'harbor.glb'),export_format='GLB',export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_yup=True,export_materials='EXPORT',export_tangents=True,export_cameras=False)
for ob in bpy.context.scene.objects:ob.location=stored[ob.name]
bpy.ops.wm.save_as_mainfile(filepath=str(root/'美术源文件'/'Piers.blend'),compress=True)

