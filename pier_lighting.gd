extends RefCounted
# Fixed lights can share a screen tile with distant trees and buildings.
# Reject impossible light/mesh pairs once, when the pier is assembled.
# Keep layer 1 for moving/unclassified objects, 2 for fixed geometry,
# 8 for the player's head and 9 for the water camera.
const RECEIVER=1<<1
const SLOTS=[3,4,5,6,7,10,11,12,13,14,15,16,17,18,19,20]

static func configure(site):
 var pier=site.piers[0]
 var lights=pier.find_children("*","OmniLight3D",true,false)
 if lights.is_empty():return
 var bits:=PackedInt32Array()
 var spheres:=PackedVector4Array()
 var unrestricted:int=1|(1<<(site.g.body.HEAD_LAYER-1))
 for i in lights.size():
  # Receivers take the union of all overlapping lights. Sharing a bit
  # can add a redundant light test but cannot drop a contribution.
  var bit:int=1<<(SLOTS[i%SLOTS.size()]-1)
  var light:OmniLight3D=lights[i]
  var p:=light.global_position
  spheres.append(Vector4(p.x,p.y,p.z,light.omni_range))
  bits.append(bit)
  light.light_cull_mask=unrestricted|bit
 for m:MeshInstance3D in pier.find_children("*","MeshInstance3D",true,false):
  if m==site.vent or m==site.bell or m.layers!=1 or not m.mesh:continue
  var base:=m.mesh.get_aabb()
  # Fabrics move by < .18 along any axis. Potted plants additionally
  # bend with the square of their local height (ornament.gdshader).
  var margin:=.24
  for j in m.mesh.get_surface_count():
   var mat=m.get_active_material(j)
   if mat is ShaderMaterial and mat.shader==preload("res://ornament.gdshader") and mat.get_shader_parameter("leaves"):
    margin=maxf(margin,.13*pow(maxf(0.,base.end.y-.331),2.)+.01)
  m.layers=mask_for(m.global_transform*base.grow(margin),spheres,bits)
 for m in site.island.get_children():
  if not m is MultiMeshInstance3D:continue
  if not site.island.sectors.has(String(m.name)) or m.layers!=1:continue
  # The renderer can defer a MultiMesh AABB. Use the original placement
  # transforms, expanding *before* nonuniform scale and wind rotation.
  var local:AABB=m.multimesh.mesh.get_aabb().grow(.36)
  var mask:=RECEIVER
  for row in site.island.sectors[String(m.name)]:
   mask|=mask_for((m.global_transform*row[0])*local,spheres,bits)
  m.layers=mask

static func mask_for(box:AABB,spheres:PackedVector4Array,bits:PackedInt32Array)->int:
 var mask:=RECEIVER
 for i in spheres.size():
  var lamp:=spheres[i]
  var p:=Vector3(lamp.x,lamp.y,lamp.z)
  if p.clamp(box.position,box.end).distance_squared_to(p)<=lamp.w*lamp.w:
   mask|=bits[i]
 return mask
