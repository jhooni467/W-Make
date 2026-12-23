shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float pixel_columns : hint_range(360.0, 1000.0, 1.0) = 720.0;
uniform float scanline_strength : hint_range(0.0, 0.2, 0.005) = 0.045;
uniform float dither_strength : hint_range(0.0, 0.08, 0.002) = 0.018;

void fragment() {
    vec2 grid_size = vec2(pixel_columns * 0.5625, pixel_columns);
    vec2 snapped_uv = (floor(SCREEN_UV * grid_size) + vec2(0.5)) / grid_size;
    vec4 source = texture(screen_texture, snapped_uv);
    float row = mod(floor(FRAGCOORD.y), 3.0);
    float scanline = row < 1.0 ? scanline_strength : 0.0;
    float checker = mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0);
    float dither = (checker - 0.5) * dither_strength;
    vec3 retro_color = source.rgb - vec3(scanline) + vec3(dither);
    COLOR = vec4(clamp(retro_color, vec3(0.0), vec3(1.0)), source.a);
}
