extends "res://开发工具/surf_tricks_views.gd"
# godot --headless --fixed-fps 60 --script 开发工具/water_pair_test.gd -- sandbox logic
# Same replay as the board tests, with an extra storm and lightning strike.
var paired_checks:=0

func check_pair(id:String) -> void:
 var sea=g.surf.sea
 var grid:ShaderMaterial=g.ocean_mesh.material_override
 var reef:ShaderMaterial=sea.sheets[0].material_override
 if grid==reef or grid.shader==reef.shader:errors.append("Expected distinct water paths")
 if grid!=g.sea_mat.pacific or reef!=g.sea_mat.reef:errors.append("Unexpected material pair")
 for part in g.ocean_mesh.get_children():
  if part.material_override!=grid:errors.append("Missed a grid patch")
 for sheet in sea.sheets:
  if sheet.material_override!=reef:errors.append("Missed a breaking sheet")
 var fields=grid.shader.get_shader_uniform_list()
 if fields.is_empty() or fields!=reef.shader.get_shader_uniform_list():errors.append("Shader interfaces differ")
 for field in fields:
  paired_checks+=1
  if grid.get_shader_parameter(field.name)!=reef.get_shader_parameter(field.name):
   errors.append("%s differs at %s"%[field.name,id])
 if grid.get_shader_parameter("wave_profile")!=sea.profile:errors.append("Stale breaker profile")
 if grid.get_shader_parameter("waves")!=g.ocean.waves:errors.append("Stale wave spectrum")

func capture(id:String,valid:bool,side:=Vector2.ZERO,focus_height:=.54) -> void:
 await super.capture(id,valid,side,focus_height)
 check_pair(id)

func shots() -> void:
 await super.shots()
 g.weather.select(g.weather.Mode.STORM,true)
 g.weather.strike()
 g.set_sun(true)
 check_pair("dusk lightning")
 if g.sea_mat.get_shader_parameter("climate")!=Vector4.ONE:errors.append("Missing lightning")
 if g.sea_mat.get_shader_parameter("bolt_point")!=g.weather.bolt_position:errors.append("Stale strike location")
 print("WATER PAIR ",paired_checks," uniform comparisons")
