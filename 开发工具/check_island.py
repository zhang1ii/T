"""Quick Blender source and link check. Run with the desktop folder as the working directory."""
from pathlib import Path
import bpy,math,sys
root=Path(__file__).resolve().parents[1]
src=root/'美术源文件'
bpy.ops.wm.open_mainfile(filepath=str(src/'Mana.blend'),load_ui=False)
bad=[]
missing=[]
for link in bpy.data.libraries:
 p=Path(bpy.path.abspath(link.filepath))
 if link.is_missing or not p.is_file():missing.append(str(p))
for img in bpy.data.images:
 if img.source!='FILE' or not img.filepath or img.packed_file:continue
 p=Path(bpy.path.abspath(img.filepath,library=img.library))
 if not p.is_file():missing.append(str(p))
for ob in bpy.context.scene.objects:
 if ob.type!='MESH':continue
 if ob.data.is_missing or not ob.data.vertices or not ob.data.polygons:bad.append(ob.name)
 if not all(math.isfinite(x) for a in ob.bound_box for x in a):bad.append(ob.name+' bounds')
print('BLENDER_MANA',len(bpy.context.scene.objects),'objects',len(bpy.data.meshes),'unique meshes',len(bpy.data.images),'images')
print('BROKEN',len(bad),bad[:6],'MISSING_PATHS',len(missing),missing[:5])
assert not bad and not missing

