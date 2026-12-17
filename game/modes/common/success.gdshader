shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float strength = 0.0;
void fragment(){
	COLOR = vec4(textureLod(screen_tex,SCREEN_UV,strength*3.2).rgb,1.0);
}
