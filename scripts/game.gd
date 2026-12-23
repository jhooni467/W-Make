extends Node3D

const LANE_WIDTH: float = 1.82
const TRACK_WIDTH: float = 6.4
const SEGMENT_LENGTH: float = 22.0
const START_SPEED: float = 13.5
const MAX_SPEED: float = 23.0

var _player: Node3D
var _runner_visual: Node3D
var _camera: Camera3D
var _arm_pivots: Array[Node3D] = []
var _leg_pivots: Array[Node3D] = []
var _segments: Array[Dictionary] = []
var _obstacles: Array[Dictionary] = []
var _coins: Array[Dictionary] = []
var _ground_material: StandardMaterial3D
var _tree_texture: Texture2D
var _lane: int = 0
var _jump_height: float = 0.0
var _jump_velocity: float = 0.0
var _slide_time: float = 0.0
var _elapsed: float = 0.0
var _distance: float = 0.0
var _speed: float = START_SPEED
var _coin_count: int = 0
var _next_segment_z: float = -10.0
var _segment_index: int = 0
var _time: float = 0.0
var _running: bool = false
var _paused: bool = false
var _touch_origin: Vector2 = Vector2.ZERO

var _score_label: Label
var _coin_label: Label
var _hint_label: Label
var _pause_button: Button
var _game_over_layer: Control
var _game_over_score: Label
var _start_layer: Control
var _start_button: Button


func _ready() -> void:
    randomize()
    _build_world()
    _build_player()
    _fill_track()
    _build_ui()
    _update_camera(1.0)


func _process(delta: float) -> void:
    _time += delta
    if not _running or _paused:
        return

    _elapsed += delta
    _speed = minf(MAX_SPEED, START_SPEED + _elapsed * 0.19)
    _distance += _speed * delta

    _player.position.z -= _speed * delta
    _player.position.x = move_toward(
        _player.position.x,
        float(_lane) * LANE_WIDTH,
        delta * 13.0
    )

    if _jump_height > 0.0 or _jump_velocity > 0.0:
        _jump_velocity -= 22.0 * delta
        _jump_height += _jump_velocity * delta
        if _jump_height <= 0.0:
            _jump_height = 0.0
            _jump_velocity = 0.0

    _slide_time = maxf(0.0, _slide_time - delta)
    _player.position.y = _jump_height
    _animate_runner()
    _update_camera(delta)
    _update_track()
    _update_coins(delta)
    _check_collisions()
    _update_hud()


func _build_world() -> void:
    var world_environment := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.11, 0.08, 0.20)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.77, 0.68, 0.91)
    environment.ambient_light_energy = 0.72
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.43, 0.31, 0.57)
    environment.fog_density = 0.008
    world_environment.environment = environment
    add_child(world_environment)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
    sun.light_color = Color(1.0, 0.68, 0.60)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

    var fill_light := OmniLight3D.new()
    fill_light.position = Vector3(0.0, 7.0, 1.0)
    fill_light.light_color = Color(0.40, 0.72, 1.0)
    fill_light.light_energy = 0.45
    fill_light.omni_range = 22.0
    add_child(fill_light)

    _ground_material = StandardMaterial3D.new()
    _ground_material.albedo_texture = _make_ground_texture()
    _ground_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    _ground_material.roughness = 1.0
    _ground_material.uv1_scale = Vector3(1.0, 4.0, 1.0)

    _tree_texture = _make_tree_texture()
    _build_distant_backdrop()

    _camera = Camera3D.new()
    _camera.current = true
    _camera.fov = 74.0
    _camera.near = 0.1
    _camera.far = 220.0
    add_child(_camera)


func _build_distant_backdrop() -> void:
    var backdrop := MeshInstance3D.new()
    var quad := QuadMesh.new()
    quad.size = Vector2(74.0, 25.0)
    backdrop.mesh = quad
    backdrop.position = Vector3(0.0, 14.0, -105.0)

    var material := StandardMaterial3D.new()
    material.albedo_texture = _make_backdrop_texture()
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    backdrop.material_override = material
    backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(backdrop)


func _make_ground_texture() -> Texture2D:
    var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
    var base := Color(0.22, 0.17, 0.34)
    var dark := Color(0.14, 0.12, 0.25)
    var light := Color(0.34, 0.25, 0.47)
    for y in range(32):
        for x in range(32):
            var color := base
            if ((x * 7 + y * 11) % 17) < 4:
                color = dark
            elif ((x * 3 + y * 5) % 23) < 3:
                color = light
            image.set_pixel(x, y, color)
    return ImageTexture.create_from_image(image)


func _make_backdrop_texture() -> Texture2D:
    var image := Image.create(128, 64, false, Image.FORMAT_RGBA8)
    var top := Color(0.13, 0.12, 0.31)
    var horizon := Color(0.94, 0.49, 0.54)

    for y in range(64):
        var blend := float(y) / 63.0
        var sky := top.lerp(horizon, blend * 0.9)
        for x in range(128):
            image.set_pixel(x, y, sky)

    # Pixel-art sun and small block clouds.
    for y in range(8, 17):
        for x in range(91, 100):
            image.set_pixel(x, y, Color(1.0, 0.78, 0.48))
    for x in range(15, 28):
        image.set_pixel(x, 13, Color(0.94, 0.82, 0.88))
        image.set_pixel(x, 14, Color(0.78, 0.79, 0.72))
    for x in range(20, 25):
        image.set_pixel(x, 11, Color(0.78, 0.79, 0.72))
    for x in range(48, 61):
        image.set_pixel(x, 20, Color(0.75, 0.75, 0.69))
        image.set_pixel(x, 21, Color(0.75, 0.75, 0.69))

    # Two layered mountain silhouettes.
    for x in range(128):
        var ridge_far := 35 + int(5.0 * sin(float(x) * 0.105)) + int(2.0 * sin(float(x) * 0.29))
        var ridge_near := 43 + int(4.0 * sin(float(x) * 0.075 + 1.4))
        for y in range(ridge_far, 64):
            image.set_pixel(x, y, Color(0.34, 0.27, 0.55))
        for y in range(ridge_near, 64):
            image.set_pixel(x, y, Color(0.20, 0.34, 0.49))
        if x % 13 < 2:
            for y in range(51, 64):
                image.set_pixel(x, y, Color(0.14, 0.26, 0.37))
    return ImageTexture.create_from_image(image)


func _make_tree_texture() -> Texture2D:
    var image := Image.create(20, 30, false, Image.FORMAT_RGBA8)
    image.fill(Color(0.0, 0.0, 0.0, 0.0))
    var leaves_a := Color(0.12, 0.42, 0.43)
    var leaves_b := Color(0.24, 0.76, 0.68)
    var shade := Color(0.25, 0.23, 0.49)
    var trunk := Color(0.36, 0.20, 0.30)

    for row in range(15):
        var half_width := 3 + int(float(row) * 0.55)
        for x in range(10 - half_width, 10 + half_width):
            if x >= 1 and x < 19:
                var color := leaves_a
                if (x + row * 3) % 7 < 2:
                    color = leaves_b
                elif (x * 2 + row) % 9 < 2:
                    color = shade
                image.set_pixel(x, row + 2, color)

    for y in range(16, 29):
        for x in range(8, 13):
            image.set_pixel(x, y, trunk)
    for x in range(7, 14):
        image.set_pixel(x, 17, Color(0.55, 0.29, 0.38))
    return ImageTexture.create_from_image(image)


func _build_player() -> void:
    _player = Node3D.new()
    _player.position = Vector3(0.0, 0.0, 0.0)
    add_child(_player)

    _runner_visual = Node3D.new()
    _player.add_child(_runner_visual)

    var fur := _material(Color(0.90, 0.72, 0.58))
    var fur_light := _material(Color(1.0, 0.86, 0.73))
    var dark := _material(Color(0.12, 0.11, 0.25))
    var jacket := _pixel_material(Color(0.36, 0.25, 0.69), Color(0.20, 0.16, 0.45), Color(0.55, 0.43, 0.88), Color(0.22, 0.84, 0.79))
    var jacket_light := _pixel_material(Color(0.28, 0.78, 0.73), Color(0.14, 0.46, 0.53), Color(0.55, 0.91, 0.82), Color(1.0, 0.71, 0.57))
    var scarf := _pixel_material(Color(0.96, 0.34, 0.49), Color(0.69, 0.20, 0.42), Color(1.0, 0.60, 0.59), Color(1.0, 0.82, 0.59))
    var pack := _pixel_material(Color(0.17, 0.25, 0.42), Color(0.10, 0.14, 0.29), Color(0.30, 0.44, 0.65), Color(0.95, 0.62, 0.55))
    var shoe := _material(Color(0.15, 0.15, 0.32))
    var gold := _material(Color(1.0, 0.76, 0.43))

    # Backpack sits on the visible back of the runner.
    _add_box(_runner_visual, Vector3(0.58, 0.66, 0.32), pack, Vector3(0.0, 1.18, 0.36))
    _add_box(_runner_visual, Vector3(0.33, 0.17, 0.04), gold, Vector3(0.0, 1.20, 0.54))
    _add_box(_runner_visual, Vector3(0.92, 0.94, 0.53), jacket, Vector3(0.0, 1.18, 0.0))
    _add_box(_runner_visual, Vector3(0.96, 0.15, 0.57), scarf, Vector3(0.0, 1.72, -0.01))
    _add_box(_runner_visual, Vector3(0.20, 0.49, 0.10), scarf, Vector3(0.28, 1.42, 0.31), Vector3(0.0, 0.0, -0.13))

    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.49
    head_mesh.height = 0.93
    head_mesh.radial_segments = 10
    head_mesh.rings = 6
    _make_mesh(_runner_visual, head_mesh, fur, Vector3(0.0, 2.05, 0.0))

    # Short, faceted ears give the character a memorable silhouette.
    for side in [-1.0, 1.0]:
        var ear := CylinderMesh.new()
        ear.top_radius = 0.015
        ear.bottom_radius = 0.17
        ear.height = 0.55
        ear.radial_segments = 5
        _make_mesh(_runner_visual, ear, fur, Vector3(side * 0.29, 2.63, -0.015), Vector3(0.0, 0.0, side * -0.16))
        _add_box(_runner_visual, Vector3(0.10, 0.12, 0.04), fur_light, Vector3(side * 0.29, 2.57, -0.17))

    # Face details point toward the running direction (-Z).
    _add_box(_runner_visual, Vector3(0.095, 0.13, 0.035), dark, Vector3(-0.17, 2.08, -0.435))
    _add_box(_runner_visual, Vector3(0.095, 0.13, 0.035), dark, Vector3(0.17, 2.08, -0.435))
    var eye_glint := _material(Color(1.0, 0.91, 0.83), 0.35)
    var cheek := _material(Color(0.98, 0.48, 0.60), 0.95)
    _add_box(_runner_visual, Vector3(0.035, 0.04, 0.018), eye_glint, Vector3(-0.19, 2.11, -0.462))
    _add_box(_runner_visual, Vector3(0.035, 0.04, 0.018), eye_glint, Vector3(0.15, 2.11, -0.462))
    _add_box(_runner_visual, Vector3(0.11, 0.055, 0.025), cheek, Vector3(-0.30, 1.94, -0.405))
    _add_box(_runner_visual, Vector3(0.11, 0.055, 0.025), cheek, Vector3(0.30, 1.94, -0.405))
    _add_box(_runner_visual, Vector3(0.105, 0.075, 0.05), scarf, Vector3(0.0, 1.91, -0.47))
    _add_box(_runner_visual, Vector3(0.44, 0.12, 0.04), jacket_light, Vector3(0.0, 1.46, -0.29))

    # Articulated low-poly arms and legs; these pivots drive the running cycle.
    _create_limb(-1.0, false, jacket_light, shoe)
    _create_limb(1.0, false, jacket_light, shoe)
    _create_limb(-1.0, true, fur_light, shoe)
    _create_limb(1.0, true, fur_light, shoe)

    # Small shoulder and wrist accents add readable detail at gameplay scale.
    _add_box(_runner_visual, Vector3(0.25, 0.14, 0.18), gold, Vector3(-0.49, 1.47, 0.0))
    _add_box(_runner_visual, Vector3(0.25, 0.14, 0.18), gold, Vector3(0.49, 1.47, 0.0))


func _create_limb(side: float, is_leg: bool, limb_material: Material, shoe_material: Material) -> void:
    var pivot := Node3D.new()
    if is_leg:
        pivot.position = Vector3(side * 0.25, 0.76, 0.0)
        _leg_pivots.append(pivot)
    else:
        pivot.position = Vector3(side * 0.54, 1.48, 0.0)
        _arm_pivots.append(pivot)
    _runner_visual.add_child(pivot)

    var capsule := CapsuleMesh.new()
    capsule.radius = 0.16 if is_leg else 0.14
    capsule.height = 0.82 if is_leg else 0.72
    capsule.radial_segments = 6
    capsule.rings = 3
    _make_mesh(pivot, capsule, limb_material, Vector3(0.0, -0.34, 0.0))

    if is_leg:
        _add_box(pivot, Vector3(0.34, 0.17, 0.52), shoe_material, Vector3(0.0, -0.70, -0.10))
    else:
        var glove := SphereMesh.new()
        glove.radius = 0.17
        glove.height = 0.31
        glove.radial_segments = 6
        glove.rings = 3
        _make_mesh(pivot, glove, shoe_material, Vector3(0.0, -0.66, -0.01))


func _animate_runner() -> void:
    var stride := _time * (5.8 + _speed * 0.22)
    var amount := 0.0 if _jump_height > 0.0 or _slide_time > 0.0 else 1.0
    for index in range(_leg_pivots.size()):
        var phase := 0.0 if index == 0 else PI
        _leg_pivots[index].rotation.x = sin(stride + phase) * 0.78 * amount
    for index in range(_arm_pivots.size()):
        var phase := PI if index == 0 else 0.0
        _arm_pivots[index].rotation.x = sin(stride + phase) * 0.58 * amount

    _runner_visual.position.y = 0.045 * absf(sin(stride * 2.0)) * amount
    _runner_visual.rotation.z = sin(_time * 2.1) * 0.025
    _runner_visual.scale.y = move_toward(
        _runner_visual.scale.y,
        0.62 if _slide_time > 0.0 else 1.0,
        get_process_delta_time() * 9.0
    )


func _build_ui() -> void:
    var canvas := CanvasLayer.new()
    canvas.layer = 10
    add_child(canvas)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    canvas.add_child(root)

    var retro := ColorRect.new()
    retro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    retro.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var retro_shader := load("res://shaders/retro_screen.gdshader") as Shader
    if retro_shader != null:
        var retro_material := ShaderMaterial.new()
        retro_material.shader = retro_shader
        retro.material = retro_material
    root.add_child(retro)

    _score_label = _make_label(root, "DISTANCIA 00000 m", Vector2(24.0, 22.0), Vector2(360.0, 42.0), 23, Color(1.0, 0.91, 0.83))
    _coin_label = _make_label(root, "◆  000", Vector2(24.0, 64.0), Vector2(180.0, 34.0), 19, Color(1.0, 0.73, 0.48))
    _hint_label = _make_label(root, "DESLIZA ← → CAMBIAR CARRIL   ·   ↑ SALTAR   ·   ↓ DESLIZAR", Vector2.ZERO, Vector2(610.0, 46.0), 13, Color(0.93, 0.87, 0.95))
    _hint_label.anchor_left = 0.5
    _hint_label.anchor_right = 0.5
    _hint_label.anchor_top = 0.79
    _hint_label.anchor_bottom = 0.79
    _hint_label.offset_left = -305.0
    _hint_label.offset_right = 305.0
    _hint_label.offset_top = -23.0
    _hint_label.offset_bottom = 23.0
    _hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    _pause_button = _make_button(root, "Ⅱ", Vector2(72.0, 54.0), 22)
    _pause_button.anchor_left = 1.0
    _pause_button.anchor_right = 1.0
    _pause_button.anchor_top = 0.0
    _pause_button.anchor_bottom = 0.0
    _pause_button.offset_left = -94.0
    _pause_button.offset_right = -22.0
    _pause_button.offset_top = 20.0
    _pause_button.offset_bottom = 74.0
    _pause_button.pressed.connect(_toggle_pause)

    _score_label.visible = false
    _coin_label.visible = false
    _hint_label.visible = false
    _pause_button.visible = false

    _game_over_layer = Control.new()
    _game_over_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _game_over_layer.visible = false
    root.add_child(_game_over_layer)

    var game_over_shade := ColorRect.new()
    game_over_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    game_over_shade.color = Color(0.035, 0.025, 0.09, 0.78)
    _game_over_layer.add_child(game_over_shade)

    var game_over_panel := PanelContainer.new()
    game_over_panel.anchor_left = 0.5
    game_over_panel.anchor_right = 0.5
    game_over_panel.anchor_top = 0.5
    game_over_panel.anchor_bottom = 0.5
    game_over_panel.offset_left = -235.0
    game_over_panel.offset_right = 235.0
    game_over_panel.offset_top = -180.0
    game_over_panel.offset_bottom = 180.0
    game_over_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.08, 0.24, 0.98), Color(0.55, 0.42, 0.84)))
    _game_over_layer.add_child(game_over_panel)

    var game_over_content := VBoxContainer.new()
    game_over_content.alignment = BoxContainer.ALIGNMENT_CENTER
    game_over_content.add_theme_constant_override("separation", 18)
    game_over_panel.add_child(game_over_content)

    var game_over_title := Label.new()
    game_over_title.text = "FIN DE LA CARRERA"
    game_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    game_over_title.add_theme_font_size_override("font_size", 26)
    game_over_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.68))
    game_over_content.add_child(game_over_title)

    _game_over_score = Label.new()
    _game_over_score.text = "Distancia: 0 m"
    _game_over_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _game_over_score.add_theme_font_size_override("font_size", 19)
    _game_over_score.add_theme_color_override("font_color", Color(0.91, 0.88, 1.0))
    game_over_content.add_child(_game_over_score)

    var restart := Button.new()
    restart.text = "VOLVER A CORRER"
    restart.custom_minimum_size = Vector2(270.0, 58.0)
    restart.add_theme_font_size_override("font_size", 18)
    _style_button(restart)
    restart.pressed.connect(_restart)
    game_over_content.add_child(restart)

    _start_layer = Control.new()
    _start_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _start_layer.visible = true
    root.add_child(_start_layer)

    var menu_shade := ColorRect.new()
    menu_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_shade.color = Color(0.045, 0.025, 0.12, 0.58)
    menu_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _start_layer.add_child(menu_shade)

    var menu_panel := PanelContainer.new()
    menu_panel.anchor_left = 0.5
    menu_panel.anchor_right = 0.5
    menu_panel.anchor_top = 0.5
    menu_panel.anchor_bottom = 0.5
    menu_panel.offset_left = -245.0
    menu_panel.offset_right = 245.0
    menu_panel.offset_top = -265.0
    menu_panel.offset_bottom = 265.0
    menu_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.13, 0.08, 0.27, 0.96), Color(0.55, 0.40, 0.82)))
    _start_layer.add_child(menu_panel)

    var menu_content := VBoxContainer.new()
    menu_content.alignment = BoxContainer.ALIGNMENT_CENTER
    menu_content.add_theme_constant_override("separation", 19)
    menu_panel.add_child(menu_content)

    var eyebrow := Label.new()
    eyebrow.text = "UNA AVENTURA EN MOVIMIENTO"
    eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    eyebrow.add_theme_font_size_override("font_size", 13)
    eyebrow.add_theme_color_override("font_color", Color(0.48, 0.91, 0.83))
    menu_content.add_child(eyebrow)

    var menu_title := Label.new()
    menu_title.text = "RUNNER"
    menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_title.add_theme_font_size_override("font_size", 58)
    menu_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.68))
    menu_title.add_theme_color_override("font_shadow_color", Color(0.42, 0.19, 0.53))
    menu_title.add_theme_constant_override("shadow_offset_x", 3)
    menu_title.add_theme_constant_override("shadow_offset_y", 4)
    menu_content.add_child(menu_title)

    var subtitle := Label.new()
    subtitle.text = "Corre, esquiva y recoge monedas.\n¡Cada carrera es diferente!"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 17)
    subtitle.add_theme_color_override("font_color", Color(0.92, 0.86, 0.98))
    menu_content.add_child(subtitle)

    var accent := ColorRect.new()
    accent.custom_minimum_size = Vector2(150.0, 3.0)
    accent.color = Color(0.34, 0.83, 0.77)
    accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    menu_content.add_child(accent)

    var controls_title := Label.new()
    controls_title.text = "CONTROLES POR DESLIZAMIENTO"
    controls_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    controls_title.add_theme_font_size_override("font_size", 14)
    controls_title.add_theme_color_override("font_color", Color(1.0, 0.77, 0.62))
    menu_content.add_child(controls_title)

    var controls := Label.new()
    controls.text = "←  →   Cambiar de carril\n↑       Saltar\n↓       Deslizarse"
    controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    controls.add_theme_font_size_override("font_size", 18)
    controls.add_theme_color_override("font_color", Color(0.93, 0.91, 1.0))
    controls.add_theme_constant_override("line_spacing", 7)
    menu_content.add_child(controls)

    _start_button = Button.new()
    _start_button.text = "JUGAR"
    _start_button.custom_minimum_size = Vector2(290.0, 68.0)
    _start_button.add_theme_font_size_override("font_size", 23)
    _style_button(_start_button)
    _start_button.pressed.connect(_start_game)
    menu_content.add_child(_start_button)

    var footer := Label.new()
    footer.text = "NOMBRE PROVISIONAL  ·  BETA 0.2"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_font_size_override("font_size", 11)
    footer.add_theme_color_override("font_color", Color(0.68, 0.62, 0.79))
    menu_content.add_child(footer)


func _make_panel_style(background: Color, border_color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border_color
    style.set_border_width_all(2)
    style.set_corner_radius_all(22)
    style.set_content_margin_all(24)
    return style


func _start_game() -> void:
    if _running:
        return
    _running = true
    _paused = false
    _start_layer.visible = false
    _score_label.visible = true
    _coin_label.visible = true
    _hint_label.visible = true
    _hint_label.text = "DESLIZA ← → CAMBIAR CARRIL   ·   ↑ SALTAR   ·   ↓ DESLIZAR"
    _pause_button.visible = true


func _make_label(parent: Control, text: String, position: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text
    label.position = position
    label.size = size
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.8))
    label.add_theme_constant_override("shadow_offset_x", 2)
    label.add_theme_constant_override("shadow_offset_y", 2)
    parent.add_child(label)
    return label


func _make_button(parent: Control, text: String, size: Vector2, font_size: int) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size = size
    button.add_theme_font_size_override("font_size", font_size)
    _style_button(button)
    button.focus_mode = Control.FOCUS_NONE
    parent.add_child(button)
    return button


func _style_button(button: Button) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.28, 0.16, 0.51, 0.96)
    normal.border_color = Color(0.38, 0.85, 0.78, 1.0)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(12)
    normal.set_content_margin_all(10)

    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.41, 0.24, 0.67, 1.0)
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.57, 0.29, 0.57, 1.0)

    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_color_override("font_color", Color(0.94, 0.96, 0.89))
    button.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.67))
    button.add_theme_color_override("font_pressed_color", Color.WHITE)


func _fill_track() -> void:
    while _next_segment_z > _player.position.z - 180.0:
        _spawn_segment(_next_segment_z)
        _next_segment_z -= SEGMENT_LENGTH


func _spawn_segment(center_z: float) -> void:
    var segment := Node3D.new()
    segment.position.z = center_z
    add_child(segment)

    var floor := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(TRACK_WIDTH, SEGMENT_LENGTH)
    floor.mesh = plane
    floor.material_override = _ground_material
    floor.position.y = -0.28
    floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    segment.add_child(floor)

    var edge_material := _material(Color(0.15, 0.12, 0.28))
    var stripe_material := _material(Color(0.58, 0.84, 0.89))
    for side in [-1.0, 1.0]:
        _add_box(segment, Vector3(0.32, 0.30, SEGMENT_LENGTH), edge_material, Vector3(side * 3.28, -0.12, 0.0))
        for marker_z in [-7.0, 0.0, 7.0]:
            _add_box(segment, Vector3(0.055, 0.018, 3.0), stripe_material, Vector3(side * 1.17, -0.008, marker_z))

        for tree_index in range(2):
            var tree := Sprite3D.new()
            tree.texture = _tree_texture
            tree.pixel_size = 0.22 + randf_range(-0.025, 0.025)
            tree.billboard = BaseMaterial3D.BILLBOARD_ENABLED
            tree.shaded = false
            tree.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
            tree.position = Vector3(side * randf_range(4.8, 6.8), 2.6, randf_range(-8.0, 8.0))
            tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            segment.add_child(tree)

    var obstacle_z := center_z - 6.0
    if _segment_index == 0:
        _spawn_obstacle(-1, obstacle_z, "crate")
        _spawn_coin(1, obstacle_z - 2.0)
        _spawn_coin(1, obstacle_z - 4.0)
        _spawn_coin(1, obstacle_z - 6.0)
    elif _segment_index == 1:
        _spawn_obstacle(1, obstacle_z, "overhead")
        _spawn_coin(-1, obstacle_z - 2.0)
        _spawn_coin(-1, obstacle_z - 4.0)
    else:
        if randf() > 0.12:
            var obstacle_lane := randi_range(-1, 1)
            var obstacle_kind := "crate" if randf() > 0.42 else "overhead"
            _spawn_obstacle(obstacle_lane, obstacle_z, obstacle_kind)
            if randf() > 0.72:
                var second_lane := obstacle_lane
                while second_lane == obstacle_lane:
                    second_lane = randi_range(-1, 1)
                _spawn_obstacle(second_lane, obstacle_z - 1.0, "crate")

        var coin_lane := randi_range(-1, 1)
        for coin_index in range(3):
            _spawn_coin(coin_lane, obstacle_z - 2.0 - float(coin_index) * 2.0)

    _segments.append({"node": segment, "z": center_z})
    _segment_index += 1


func _spawn_obstacle(lane: int, z: float, kind: String) -> void:
    var root := Node3D.new()
    root.position = Vector3(float(lane) * LANE_WIDTH, 0.0, z)
    add_child(root)

    var wood := _pixel_material(Color(0.67, 0.31, 0.40), Color(0.40, 0.18, 0.34), Color(0.88, 0.49, 0.47), Color(1.0, 0.78, 0.56))
    var wood_light := _material(Color(0.96, 0.57, 0.47))
    var warning := _material(Color(1.0, 0.77, 0.46))
    var dark := _material(Color(0.15, 0.15, 0.32))

    if kind == "overhead":
        _add_box(root, Vector3(0.16, 1.75, 0.22), dark, Vector3(-0.70, 0.87, 0.0))
        _add_box(root, Vector3(0.16, 1.75, 0.22), dark, Vector3(0.70, 0.87, 0.0))
        _add_box(root, Vector3(1.65, 0.34, 0.40), warning, Vector3(0.0, 1.82, 0.0))
        _add_box(root, Vector3(0.92, 0.10, 0.42), wood, Vector3(0.0, 1.82, -0.02))
    else:
        _add_box(root, Vector3(1.34, 0.98, 0.96), wood, Vector3(0.0, 0.49, 0.0))
        _add_box(root, Vector3(1.36, 0.15, 0.98), wood_light, Vector3(0.0, 0.91, -0.01))
        _add_box(root, Vector3(0.19, 0.80, 0.04), warning, Vector3(-0.35, 0.50, -0.50))
        _add_box(root, Vector3(0.19, 0.80, 0.04), warning, Vector3(0.35, 0.50, -0.50))

    _obstacles.append({"node": root, "lane": lane, "z": z, "kind": kind})


func _spawn_coin(lane: int, z: float) -> void:
    var coin := Node3D.new()
    coin.position = Vector3(float(lane) * LANE_WIDTH, 1.35, z)
    add_child(coin)

    var disc := CylinderMesh.new()
    disc.top_radius = 0.34
    disc.bottom_radius = 0.34
    disc.height = 0.12
    disc.radial_segments = 10
    var coin_material := _material(Color(1.0, 0.63, 0.40), 0.35)
    _make_mesh(coin, disc, coin_material, Vector3.ZERO, Vector3(PI / 2.0, 0.0, 0.0))

    var center := SphereMesh.new()
    center.radius = 0.12
    center.height = 0.18
    center.radial_segments = 6
    center.rings = 3
    _make_mesh(coin, center, _material(Color(1.0, 0.88, 0.52)), Vector3(0.0, 0.0, -0.08))

    _coins.append({"node": coin, "lane": lane, "z": z})


func _update_track() -> void:
    while _next_segment_z > _player.position.z - 180.0:
        _spawn_segment(_next_segment_z)
        _next_segment_z -= SEGMENT_LENGTH

    for segment in _segments.duplicate():
        if float(segment["z"]) > _player.position.z + 30.0:
            if is_instance_valid(segment["node"]):
                segment["node"].queue_free()
            _segments.erase(segment)

    for obstacle in _obstacles.duplicate():
        if float(obstacle["z"]) > _player.position.z + 8.0:
            if is_instance_valid(obstacle["node"]):
                obstacle["node"].queue_free()
            _obstacles.erase(obstacle)


func _update_coins(delta: float) -> void:
    for item in _coins.duplicate():
        var coin: Node3D = item["node"]
        if not is_instance_valid(coin):
            _coins.erase(item)
            continue
        coin.rotate_y(delta * 2.4)
        coin.position.y = 1.35 + sin(_time * 3.2 + float(item["z"])) * 0.12
        if float(item["z"]) > _player.position.z + 8.0:
            coin.queue_free()
            _coins.erase(item)


func _check_collisions() -> void:
    for obstacle in _obstacles:
        if int(obstacle["lane"]) != _lane:
            continue
        if absf(float(obstacle["z"]) - _player.position.z) > 0.85:
            continue

        var kind: String = obstacle["kind"]
        var avoided := false
        if kind == "overhead":
            avoided = _slide_time > 0.0
        else:
            avoided = _jump_height > 1.12
        if not avoided:
            _end_run()
            return

    for item in _coins.duplicate():
        if int(item["lane"]) != _lane:
            continue
        if absf(float(item["z"]) - _player.position.z) < 1.0:
            var coin: Node3D = item["node"]
            if is_instance_valid(coin):
                coin.queue_free()
            _coins.erase(item)
            _coin_count += 1


func _update_camera(delta: float) -> void:
    if not is_instance_valid(_camera) or not is_instance_valid(_player):
        return
    var target_position := _player.position + Vector3(0.0, 5.1, 10.0)
    _camera.position = _camera.position.lerp(target_position, minf(1.0, delta * 4.8))
    _camera.look_at(_player.position + Vector3(0.0, 1.1, -7.5), Vector3.UP)


func _update_hud() -> void:
    if is_instance_valid(_score_label):
        _score_label.text = "DISTANCIA  %05d m" % int(_distance)
    if is_instance_valid(_coin_label):
        _coin_label.text = "◆  %03d" % _coin_count
    if is_instance_valid(_hint_label):
        _hint_label.visible = _elapsed < 8.0


func _handle_button(action: String) -> void:
    if not _running or _paused:
        return
    match action:
        "left":
            _lane = maxi(-1, _lane - 1)
        "right":
            _lane = mini(1, _lane + 1)
        "jump":
            _jump()
        "slide":
            _slide()


func _jump() -> void:
    if _jump_height <= 0.02 and _slide_time <= 0.0:
        _jump_velocity = 8.6


func _slide() -> void:
    if _jump_height <= 0.12:
        _slide_time = 0.78


func _toggle_pause() -> void:
    if not _running:
        return
    _paused = not _paused
    _pause_button.text = "▶" if _paused else "Ⅱ"
    if is_instance_valid(_hint_label):
        _hint_label.text = "PAUSA · TOCA ▶ PARA CONTINUAR" if _paused else "DESLIZA ← → CAMBIAR CARRIL   ·   ↑ SALTAR   ·   ↓ DESLIZAR"
        _hint_label.visible = _paused or _elapsed < 8.0


func _end_run() -> void:
    if not _running:
        return
    _running = false
    _paused = false
    _game_over_score.text = "Distancia: %d m     Monedas: %d" % [int(_distance), _coin_count]
    _game_over_layer.visible = true


func _restart() -> void:
    get_tree().reload_current_scene()


func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_LEFT, KEY_A:
                _handle_button("left")
            KEY_RIGHT, KEY_D:
                _handle_button("right")
            KEY_SPACE, KEY_UP, KEY_W:
                _handle_button("jump")
            KEY_DOWN, KEY_S, KEY_SHIFT:
                _handle_button("slide")
            KEY_ESCAPE:
                _toggle_pause()

    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_origin = event.position
        elif _running and not _paused:
            var swipe: Vector2 = event.position - _touch_origin
            if swipe.length() > 48.0:
                if absf(swipe.x) > absf(swipe.y):
                    _handle_button("right" if swipe.x > 0.0 else "left")
                elif swipe.y < 0.0:
                    _handle_button("jump")
                else:
                    _handle_button("slide")


func _pixel_material(base: Color, shadow: Color, highlight: Color, accent: Color) -> StandardMaterial3D:
    var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
    image.fill(base)
    for y in range(16):
        for x in range(16):
            if ((x * 5 + y * 3) % 19) == 0:
                image.set_pixel(x, y, shadow)
            elif ((x * 7 + y * 11) % 29) == 0:
                image.set_pixel(x, y, highlight)
            elif (x % 8 == 2 and y % 8 == 3) or (x % 8 == 3 and y % 8 == 3):
                image.set_pixel(x, y, accent)
    var material := StandardMaterial3D.new()
    material.albedo_texture = ImageTexture.create_from_image(image)
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    material.roughness = 0.92
    return material


func _material(color: Color, roughness: float = 0.88) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    return material


func _add_box(parent: Node3D, size: Vector3, material: Material, position: Vector3, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var box := BoxMesh.new()
    box.size = size
    return _make_mesh(parent, box, material, position, rotation)


func _make_mesh(parent: Node3D, mesh: Mesh, material: Material, position: Vector3 = Vector3.ZERO, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.mesh = mesh
    instance.material_override = material
    instance.position = position
    instance.rotation = rotation
    parent.add_child(instance)
    return instance
