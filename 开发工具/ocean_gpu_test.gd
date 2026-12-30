extends SceneTree
# godot --script 开发工具/ocean_gpu_test.gd -- sandbox
# Compare the Pacific and incoming sets at full detail. The folded surf
# ribbon has its own column interpolation test in surf_test.gd.
const Ocean=preload("res://ocean_swell.gd")
const Break=preload("res://surf_break.gd")
const Pilot=preload("res://pilot.gd")
const SurfSea=preload("res://surf_sea.gd")
const WIDTH=32
const TOLERANCE=.002 # metres
const PROBE="""
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform float clock;
#include "res://ocean_swell.gdshaderinc"
uniform vec2 probe_points[32];
uniform float batch_stamp;
void fragment(){
 int x=int(FRAGCOORD.x);
 vec2 p=probe_points[x];
 float h=sea_base_height(p);
 // Store signed 1/64 m bins and their fractions in separate half-floats.
 // The blue channel distinguishes a fresh readback from the last batch.
 float scaled=h*64.;
 COLOR=vec4(.5+floor(scaled)/1024.,fract(scaled),batch_stamp,1.);
 // The second row probes both sides of each distance cut. Force all
 // fifteen bands through the reference loop, including the zero terms.
 if(FRAGCOORD.y>1.){
  int first=6+3*(x%3);
  float r=(119.+(float(x/3)-5.)*.001)/waves[first].z;
  vec2 slope;
  float crest;
  vec3 zone;
  float y=sea_field(p,r,slope,crest,zone);
  vec3 z=sea_coast(p);
  float energy=z.x*(.078+.922*z.y)*(1.-.62*z.z);
  float chop=.68+.32*z.x;
  float wind=front_weight(p)*squall.w;
  energy*=1.+.52*wind;
  chop*=1.+.29*wind*(.36+.64*z.x);
  vec2 ref_slope=vec2(0.);
  float ref_crest=0.;
  float ref_y=0.;
  for(int i=0;i<15;i++){
   add_band(i,p,r,i<3?energy:chop,ref_y,ref_slope,ref_crest);
  }
  float visibility=1.-smoothstep(380.,520.,r);
  for(int i=0;i<set_count && visibility>0.;i++){
   float w;
   vec4 packet=incoming_set(p,i,w)*visibility;
   ref_y+=packet.x;
   ref_slope+=packet.yz;
   ref_crest+=packet.x*.13;
  }
  COLOR=vec4(abs(y-ref_y),max(length(slope-ref_slope),abs(crest-ref_crest)),batch_stamp,1.);
 }
}
"""
var ocean:=Ocean.new()
var binding:=SurfSea.new()
var material:=ShaderMaterial.new()
var view:=SubViewport.new()
var samples:=0
var max_error:=0.
var square_error:=0.
var max_cut_error:=0.
var worst:=""

func _initialize():
 call_deferred("run")

func run():
 var shader:=Shader.new()
 shader.code=PROBE
 var uniforms:=shader.get_shader_uniform_list()
 if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
  push_error("Ocean GPU comparison needs a Forward+ display. No samples taken.")
  finish(2)
  return
 if uniforms.is_empty():
  push_error("Ocean GPU probe did not compile")
  finish(1)
  return
 material.shader=shader
 view.size=Vector2i(WIDTH,2)
 view.use_hdr_2d=true
 view.disable_3d=true
 view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(view)
 var rect:=ColorRect.new()
 rect.size=Vector2(view.size)
 rect.material=material
 view.add_child(rect)

 # Reuse the game's selection and uniform packing without loading a player
 # save or rendering the ribbon and spray on top of the numerical probe.
 binding.game={"ocean":ocean,"nav":Pilot.new()}
 binding.materials=[material]
 for i in Break.NAMES.size():
  var sheet:=MeshInstance3D.new()
  binding.add_child(sheet)
  binding.sheets.append(sheet)
 var ok:bool=await compare()
 finish(0 if ok else 1)

func finish(code:int):
 if is_instance_valid(binding):binding.free()
 if is_instance_valid(view):view.free()
 quit(code)

func compare()->bool:
 # Each group starts at its longest wavelength. A future reordering
 # would make the first band an unsafe bound for the next two.
 if ocean.waves.size()!=15:return false
 for first in [6,9,12]:
  for k in [first+1,first+2]:
   if ocean.waves[k].z<ocean.waves[first].z:
    push_error("Unordered wave group at %d"%first)
    return false
 var south:Break=ocean.spots[0]
 var outer:Break=ocean.spots[1]
 var far:=Vector2(12288.,-4096.)
 var remote:=Break.new(1)
 remote.origin=Vector2(-16896.,-12032.)
 ocean.add_spot(remote)
 var neighbour:=Break.new(1)
 neighbour.origin=remote.at(0.,62.)
 neighbour.period+=.52
 ocean.add_spot(neighbour)
 var cases:=[
  ["spawn",Vector2.ZERO,3.7],["mana",Pilot.BERTH[0],6.7],["shallows",Pilot.BERTH[2],8.1],
  ["coral",Pilot.ROCK+Vector2.RIGHT*45.,9.3],["open",Vector2(944.,521.),13.2],
  ["south incoming",south.at(128.,66.),11.268],["south face",south.at(128.,0.),south.arrival(4,128.)+.7],
  ["outer tail",outer.at(482.,97.),53.81],["outer face",outer.at(128.,0.),outer.arrival(6,128.)+.8],
  ["outer wash",outer.at(128.,-38.),64.1],
  ["before rebase",far-Vector2.ONE*.01,127.999],["after rebase",far+Vector2.ONE*.01,128.001],
  ["far west",-far,23040.001],["translated reef",remote.at(128.,64.),3600.125],
  ["paired lines left",remote.at(120.,30.99),3600.125],
  ["paired lines right",remote.at(120.,31.01),3600.125],
  ["set before epoch",outer.at(128.,39.),23039.999],
  ["stationary after epoch",outer.at(128.,39.),23040.001],
  ["late incoming",south.at(85.,39.),604800.001],
  ["rewind",Vector2.ZERO,3.7],
  ["storm",Vector2(944.,521.),13.2,Vector4(0.,0.,0.,1.)],
  ["storm coast",Pilot.BERTH[0],6.7,Vector4(0.,0.,0.,.87)],
  ["storm edge",far,23040.001,Vector4(far.x-713.,far.y+155.,1./1450.,.94)],
  ["storm reef",outer.at(128.,39.),23040.001,Vector4(0.,0.,0.,1.)],
  ["cleared reef",outer.at(128.,39.),23040.001],
 ]
 print("OCEAN GPU ",RenderingServer.get_video_adapter_name()," / ",RenderingServer.get_current_rendering_driver_name())
 for i in cases.size():
  var data:Array=cases[i]
  ocean.squall=data[3] if data.size()>3 else Vector4.ZERO
  material.set_shader_parameter("squall",ocean.squall)
  if not await batch(data[0],data[1],data[2],float(i+1)/32.):return false
 if samples!=WIDTH*cases.size():return false
 print("OCEAN GPU %d samples, RMS %.6f m, max %.6f m %s, max band cutoff error %.8f"%[samples,sqrt(square_error/samples),max_error,worst,max_cut_error])
 if max_error>TOLERANCE:
  push_error("CPU and GPU base waterlines differ by more than %.3f m"%TOLERANCE)
  return false
 return true

func batch(label:String,center:Vector2,t:float,stamp:float)->bool:
 var points:=PackedVector2Array()
 for j in WIDTH:
  points.append(center+Vector2(j%8-3.5,floori(j/8.)-1.5)*4.)
 points[0]=center
 ocean.bind_spectrum(binding.materials,center,t)
 binding.bind_neighbourhood(center)
 binding.previous_center=center
 material.set_shader_parameter("wave_time",t-ocean.spectrum_epoch)
 material.set_shader_parameter("clock",t)
 material.set_shader_parameter("probe_points",points)
 material.set_shader_parameter("batch_stamp",stamp)
 for j in 3:await RenderingServer.frame_post_draw
 var image:=view.get_texture().get_image()
 if not image or image.get_size()!=view.size or image.get_format() not in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH,Image.FORMAT_RGBF,Image.FORMAT_RGBAF]:
  push_error("Expected a linear HDR readback for "+label)
  return false
 for j in WIDTH:
  var pixel:=image.get_pixel(j,0)
  var cut:=image.get_pixel(j,1)
  if cut.b!=stamp or not is_finite(cut.r+cut.g) or maxf(cut.r,cut.g)>.0001:
   push_error("Invalid band cutoff at %s sample %d %s"%[label,j,cut])
   return false
  max_cut_error=maxf(max_cut_error,maxf(cut.r,cut.g))
  if pixel.b!=stamp:
   push_error("Stale or invalid ocean GPU sample for "+label)
   return false
  var gpu:float=(pixel.r-.5)*16.+pixel.g/64.
  var p:=points[j]
  var cpu:=ocean.height(p,t)
  for reef:Break in ocean.spots:cpu-=reef.swell(p,t)
  var error:=absf(cpu-gpu)
  if not is_finite(error):return false
  if error>max_error:
   max_error=error
   worst="at %s %s t=%.4f CPU=%.6f GPU=%.6f"%[label,p,t,cpu,gpu]
  samples+=1
  square_error+=error*error
 return true
