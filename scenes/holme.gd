extends RefCounted
## The ground, waterline and distant sound all share one world horizon.
const SEA_LEVEL := -0.29
const SUN_BEARING := 1.16
const SKY_RADIUS := 105.0
const SIDES := 96
var _rng := RandomNumberGenerator.new()
var _land := SurfaceTool.new()

func build(parent: Node3D, radius: float) -> void:
	_rng.seed = 941
	_horizon(parent)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (SKY_RADIUS * 2.1)
	water.mesh = plane
	water.position.y = SEA_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sea := ShaderMaterial.new()
	sea.shader = preload("res://scenes/sound_water.gdshader")
	sea.set_shader_parameter("sunset", Vector2(-sin(SUN_BEARING), -cos(SUN_BEARING)))
	water.material_override = sea
	parent.add_child(water)
	_land.begin(Mesh.PRIMITIVE_TRIANGLES)
	_granite(parent, radius)
	_skerries()
	_longship()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	_finish(parent, _land, paint, "Shoreline")

func _finish(parent: Node3D, surface: SurfaceTool, material: StandardMaterial3D, label: String) -> void:
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = surface.commit()
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

func _horizon(parent: Node3D) -> void:
	# A full panorama on the far shore, not a camera child. The lower edge
	# disappears under the water, even looking back across the island.
	var sky := SurfaceTool.new()
	sky.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = preload("res://assets/archipelago.svg")
	paint.texture_repeat = false
	var height := TAU * SKY_RADIUS / paint.albedo_texture.get_size().aspect()
	for i in range(SIDES + 1):
		var u := float(i) / SIDES
		var radial := Vector3.FORWARD.rotated(Vector3.UP, SUN_BEARING + PI - u * TAU)
		for v: float in [0.0, 1.0]:
			sky.set_uv(Vector2(u, v))
			sky.add_vertex(radial * SKY_RADIUS + Vector3.UP * (SEA_LEVEL - 0.1 + (1.0 - v) * height))
	_finish(parent, sky, paint, "FarCoast")

func _triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_land.set_color(tint)
	_land.add_vertex(a)
	_land.add_vertex(b)
	_land.add_vertex(c)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_triangle(a,b,c,tint)
	_triangle(a,c,d,tint)

func _granite(parent: Node3D, radius: float) -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	var base := PackedVector3Array()
	for i in SIDES:
		var a := TAU * i / SIDES
		var shelf := 0.16 * sin(5*a) + 0.12 * cos(9*a) + 0.08 * sin(17*a)
		var radial := Vector3(cos(a),0,sin(a))
		var r := radius + 0.15 + shelf + _rng.randf_range(-0.04,0.12)
		rim.append(radial*r)
		base.append(radial*(radius+0.48+shelf) + Vector3.DOWN*0.49)
		if i % 4 == 0:
			_boulder(radial*(r+0.16)+Vector3.DOWN*0.22, _rng.randf_range(0.19,0.51), 0.33, Color("a76b68"))
		if sin(a*4.0 + 1.0) > -0.24:
			_grass(radial*(r-0.18))
	for i in SIDES:
		var j := (i+1) % SIDES
		for p: Vector3 in [Vector3.ZERO, rim[i], rim[j]]:
			top.set_normal(Vector3.UP)
			top.set_uv(Vector2(p.x,p.z)/12.8 + Vector2.ONE*0.5)
			top.add_vertex(p)
		_quad(rim[i], rim[j], base[j], base[i], Color("935765").lightened(_rng.randf()*0.13))
	var stone := MeshInstance3D.new()
	stone.name = "RoseGranite"
	stone.mesh = top.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/painted_ground.gdshader")
	mat.set_shader_parameter("illustration", preload("res://assets/granite.svg"))
	stone.material_override = mat
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(stone)
	for i in 55:
		var at := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf()*TAU) * _rng.randf_range(3.8,5.48)
		_boulder(at, _rng.randf_range(0.04,0.115),0.033,Color("bf7d69"))

func _grass(at: Vector3) -> void:
	for blade in 14:
		var foot := at + Vector3(_rng.randf_range(-0.15,0.15),0,_rng.randf_range(-0.15,0.15))
		var width := Vector3.RIGHT.rotated(Vector3.UP,_rng.randf()*TAU) * 0.028
		var tip := foot + Vector3(0.09,_rng.randf_range(0.055,0.225),0.025)
		_triangle(foot-width,foot+width,tip,Color("6e7739").lerp(Color("ffe677"),_rng.randf()))

func _boulder(at: Vector3, r: float, height: float, color: Color) -> void:
	var phase := _rng.randf()*TAU
	var peak := at + Vector3(0.11*r,height,0)
	for i in 7:
		var a := Vector3.RIGHT.rotated(Vector3.UP,phase+i*TAU/7)*r
		var b := Vector3.RIGHT.rotated(Vector3.UP,phase+(i+1)*TAU/7)*r
		var p := peak + a*0.56
		var q := peak + b*0.56
		_quad(at+a,p,q,at+b,color.darkened(0.07 if a.x < 0 else 0.32))
		_triangle(peak,p,q,color.lightened(0.20))

func _skerries() -> void:
	# All tall silhouettes are beyond the camera's orbit, never between it and a fighter.
	for i in 16:
		if i == 4:
			continue # Leave a channel for the ship.
		var angle := TAU * (i+0.39) / 16
		var center := Vector3.FORWARD.rotated(Vector3.UP,angle) * _rng.randf_range(18,38)
		center.y = SEA_LEVEL - 0.18
		var r := _rng.randf_range(1.0,3.8)
		var h := 0.29*r
		_boulder(center, r, h, Color("574972"))
		_boulder(center+Vector3.RIGHT*r, r*0.56, h*0.62, Color("796082"))
		if i%3 != 1 and r > 1.8:
			for tree in 5:
				var pos := center + Vector3(_rng.randf_range(-0.38,0.38)*r, h, _rng.randf_range(-0.24,0.24)*r)
				_pine(pos, _rng.randf_range(0.65,1.42)*r)
	for i in 21:
		var rock := Vector3.RIGHT.rotated(Vector3.UP,_rng.randf()*TAU)*_rng.randf_range(7.5,15)
		rock.y = SEA_LEVEL - 0.09
		var width := _rng.randf_range(0.32,1.24)
		var height := _rng.randf_range(0.16,0.52)
		_boulder(rock, width, height, Color("67516a"))
		var waterline := rock + Vector3.UP*0.095
		for j in 9:
			var a := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/9)
			var b := Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/9)
			_triangle(waterline,waterline+a*width,waterline+b*width,Color("9de0d7"))

func _pine(at: Vector3, h: float) -> void:
	for tier in 3:
		var root := at + Vector3.UP * h * (tier*0.245-0.035)
		var radius := h * (0.235-tier*0.035)
		for i in 7:
			var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7)
			var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/7)
			_triangle(root+a*radius,root+b*radius,root+Vector3.UP*h*0.49,Color("29415c") if a.x > 0 else Color("3c6068"))

func _longship() -> void:
	var bearing := SUN_BEARING + 0.54
	var center := Vector3.FORWARD.rotated(Vector3.UP,bearing)*23.0 + Vector3.UP*SEA_LEVEL
	var across := Vector3.RIGHT.rotated(Vector3.UP,bearing)
	var hull := Color("452c4d")
	for i in 16:
		var x := i / 8.0 - 1.0
		var y := x + 0.125
		var a := center + across * x * 3.2
		var b := center + across * y * 3.2
		_quad(a+Vector3.UP*(pow(x,8)-0.1),b+Vector3.UP*(pow(y,8)-0.1),
			b+Vector3.UP*(0.48+pow(y,8)),a+Vector3.UP*(0.48+pow(x,8)),hull)
	_quad(center-across*0.06,center+across*0.06,center+across*0.06+Vector3.UP*4.4,center-across*0.06+Vector3.UP*4.4,hull)
	var bow := Vector3.BACK.rotated(Vector3.UP,bearing)
	for stripe in 7:
		var left := center + across * (stripe-3.5)*0.46
		var tint := Color("a53e44") if stripe%2 == 0 else Color("ffd18c")
		var p := left + Vector3.UP
		for row in range(1,9):
			var t := row / 8.0
			var q := left + Vector3.UP * (1.0+3.0*t) - across*0.38*t + (bow-across*0.44)*sin(t*PI)*0.57
			_quad(p,p+across*0.46,q+across*0.46,q,tint.darkened(0.14 if row < 3 else 0.0))
			p = q
