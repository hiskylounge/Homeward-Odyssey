shader_type canvas_item;
render_mode unshaded;

uniform vec2 center;
uniform vec2 origin;
uniform vec2 drift;
uniform vec3 tint : source_color;
uniform vec3 old_tint : source_color;
uniform float size;
uniform float key;
uniform float clock_time;
uniform float noise_level;

float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(0.103,0.107,0.113));
	q += dot(q,q.yzx+31.32);
	return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
	vec2 a=floor(p);
	vec2 b=fract(p);
	b=b*b*(3.0-2.0*b);
	return mix(mix(h(a),h(a+vec2(1.,0.)),b.x),mix(h(a+vec2(0.,1.)),h(a+1.),b.x),b.y);
}
float clouds(vec2 p) {
	float f=0.;
	float w=0.55;
	for(int i=0;i<5;i++){
		f+=w*noise2(p);
		p=mat2(vec2(1.78,1.07),vec2(-1.07,1.78))*p+19.;
		w*=0.5;
	}
	return f;
}
vec3 planet(vec3 bg,vec2 p,vec3 hue,float variant){
	float r=length(p);
	if (r>1.75) return bg;
	float glow=max(0.,1.0-r/1.75);
	if (r>1.) return bg+hue*(glow*glow*0.5+0.44*exp(-22.*(r-1.)));
	vec3 n=vec3(p,sqrt(max(0.,1.-r*r)));
	vec2 sample_pos=vec2(n.x+0.22*n.z,n.y+0.39*n.z);
	sample_pos.x+=clock_time*.009+variant*16.3;
	sample_pos.y*=1.65;
	float terrain=clouds(sample_pos*3.4);
	float veins=clouds(sample_pos*11.+terrain*1.45);
	float lit=max(dot(n,normalize(vec3(-.92,-.77,.12))),0.);
	vec3 base=mix(hue*.28,hue, smoothstep(.22,.69,terrain));
	base=mix(base,vec3(.88,.94,1.),smoothstep(.49,.74,veins)*.81);
	base*=.68+.51*veins;
	float atm=pow(1.-n.z,3.7);
	vec3 col=mix(vec3(.021,.047,.097),base,lit*.94+.065)+hue*atm*(.42+1.25*lit);
	return col+vec3(.14,.18,.19)*smoothstep(.976,1.,r);
}
void fragment() {
	vec2 p=UV*vec2(1920.,1080.);
	vec2 s=(p+drift*.038)/880.;
	float nebula=clouds(s*1.65+1.9);
	float lane=exp(-abs(s.y-.32-sin(s.x*2.8)*.23+nebula*.32)*4.);
	vec3 c=vec3(.009,.026,.066)+mix(vec3(.018,.084,.185),tint*.29,nebula)*nebula*(.47+lane);
	for(int i=0;i<3;i++){
		float layer=float(i);
		vec2 g=(p+drift*(.06+.19*layer))/(48.+layer*33.);
		vec2 v=floor(g);
		float a=h(v);
		float dist=length(fract(g)-vec2(.1+.8*h(v+31.),.1+.8*h(v-14.)));
		float star=1.-smoothstep(.0,.012+.022*a,dist);
		c+=vec3(.68,.89,1.)*star*pow(a,3.)*(.62+.19*sin(clock_time*.68+a*91.));
	}
	c=planet(c,(p-origin)/234.,old_tint,key-1.);
	c=planet(c,(p-center)/size,tint,key);
	if(noise_level>0.0) c+=noise_level*vec3(.11,.06,.18)*step(.93,h(vec2(floor(p.y*.4),floor(clock_time*13.))));
	COLOR=vec4(c,1.);
}