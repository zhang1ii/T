extends SceneTree
# godot --headless --path . --script 开发工具/wood_map_test.gd -- sandbox
func _initialize():
 if not OS.get_cmdline_user_args().has("sandbox") or DisplayServer.get_name()!="headless":
  quit(2)
  return
 call_deferred("run")

var errors=0
func check(ok:bool,note:String):
 if not ok:
  errors+=1
  if errors<8:print("ERROR ",note)

func pair(a:Image,b:Image,c:Image,tag:String):
 check(c!=null,tag+" pair missing")
 if not c:return
 check(c.get_format()==Image.FORMAT_RGBA8,tag+" format")
 check(c.get_size()==a.get_size(),tag+" size")
 check(c.get_mipmap_count()==a.get_mipmap_count(),tag+" levels")
 var stride={Image.FORMAT_RG8:2,Image.FORMAT_RGB8:3,Image.FORMAT_RGBA8:4}
 var sa:int=stride[a.get_format()]
 var sb:int=stride[b.get_format()]
 for level in c.get_mipmap_count()+1:
  check(a.get_mipmap_offset(level)*4==c.get_mipmap_offset(level)*sa and b.get_mipmap_offset(level)*4==c.get_mipmap_offset(level)*sb,tag+" mipmap offset "+str(level))
 var x:=a.get_data()
 var y:=b.get_data()
 var z:=c.get_data()
 check(x.size()*4==z.size()*sa and y.size()*4==z.size()*sb,tag+" data size")
 for i in z.size()/4:
  if x[sa*i]!=z[i*4] or x[sa*i+1]!=z[i*4+1] or y[sb*i]!=z[i*4+2] or y[sb*i+1]!=z[i*4+3]:
   check(false,tag+" changed channels "+str(i))
   return
 print(tag," ",c.get_mipmap_count()+1," levels ",z.size()," channels checked")

func run():
 var g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 var keys=["timber","oak"]
 for k in keys:
  var texture=g.wood_map(k)
  if not texture:check(false,"missing map "+k);continue
  check(g.wood_map(k)==texture,k+" resource not cached by scene")
  var a=load("res://assets/"+k+"_normal.jpg").get_image()
  var b=load("res://assets/"+k+"_arm.jpg").get_image()
  pair(a,b,texture.get_image(),k)
 var usage={}
 for m in g.find_children("*","MeshInstance3D",true,false):
  if not m.mesh:continue
  for j in m.mesh.get_surface_count():
   var mat=m.get_active_material(j)
   if not mat is ShaderMaterial or not mat.shader:continue
   var name=mat.shader.resource_path.get_file()
   if name in ["salt_timber_pair.gdshader","tern_timber_pair.gdshader","shore.gdshader"]:
    var key="arm" if name.begins_with("salt") else ("detail" if name.begins_with("shore") else "wood_arm")
    var t=mat.get_shader_parameter(key)
    if not g.wood_maps.values().has(t):check(false,"not sharing "+name);continue
    var what=name+" "+g.wood_maps.find_key(t)
    usage[what]=usage.get(what,0)+1
 check(usage.size()==4,"material paths incomplete")
 print("LINKS ",usage)
 var x=Image.create_empty(4,4,true,Image.FORMAT_RG8)
 var y=Image.create_empty(4,4,true,Image.FORMAT_RGBA8)
 x.fill(Color(.03,.9,.4,1.))
 y.fill(Color(.92,.10,.8,.5))
 pair(x,y,g.join_wood(x,y),"mixed types")
 pair(y,x,g.join_wood(y,x),"mixed types reversed")
 check(not g.join_wood(x,Image.create_empty(4,4,true,Image.FORMAT_RF)),"float converted")
 check(not g.join_wood(x,Image.create_empty(4,4,false,Image.FORMAT_RGBA8)),"mismatched mips")
 check(not g.join_wood(x,Image.create_empty(8,8,true,Image.FORMAT_RGBA8)),"mismatched extent")
 check(not g.join_wood(null,x),"absent asset")
 print("WOOD MAP ",errors," failures")
 await g.leave_scene(1 if errors else 0)
