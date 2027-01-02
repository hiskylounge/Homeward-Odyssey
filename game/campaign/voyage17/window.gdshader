shader_type canvas_item;
render_mode unshaded;

// Window coordinates follow the painted frame in assets/campaign/cockpit.jpg.
uniform float travel=-1.;
uniform vec3 destination : source_color;
uniform vec3 departure : source_color;
uniform float shade=0.;

float hash(float n) {
	return fract(sin(mod(n,773.)*97.169+3.271)*7421.1);
}

float trails(vec2 p,float t,float size,float seed){
	float a=(atan(p.y,p.x)+3.14159265)*size;
	float lane=floor(a);
	float rnd=hash(lane+seed);
	float ray=abs(fract(a)-0.13-0.74*rnd);
	float r=length(p);
	float phase=fract(hash(lane+45.0)+t*(.7+1.48*rnd));
	float pos=phase*phase*1.55;
	float dist=(pos-r)/max(.004,pos);
	float profile=(1.-smoothstep(.023,.30,ray)) * smoothstep(-.02,.02,dist);
	return profile*(1.-smoothstep(.0,.84,dist))*smoothstep(.01,.17,r)*(.35+rnd);
}

void fragment() {
	vec2 q=UV*vec2(1280.,720.);
	vec3 c=texture(TEXTURE,UV).rgb;
	float dx=abs(q.x-640.);
	float top=188.-.00027*dx*dx;
	float base=547.+.000101*dx*dx;
	float side=527.-.30*max(0.,465.-q.y)-.49*max(0.,q.y-473.);
	float mask=smoothstep(-3.,12.,min(min(q.y-top,base-q.y),side-dx));
	mask*=smoothstep(0.,10.,max(abs(q.x-445.)-70.,531.-q.y));
	float t=clamp(travel,0.,1.);
	float mix_amount=travel<0.0 ? 1.0 : smoothstep(.3,.72,t);
	vec3 hue=mix(departure,destination,mix_amount);
	float body=1.-smoothstep(325.,374.,length(q-vec2(1154.,123.)));
	float luminance=dot(c,vec3(.3,.54,.16));
	vec3 planet=mix(c,c*.25+hue*luminance*1.55+pow(luminance,3.)*.55,body);
	planet+=hue*.094*body;
	c=mix(c,planet,mask);
	if(travel>=0.0 && mask>0.0){
		vec2 p=(q-vec2(640.,359.))/428.;
		float fade=smoothstep(.0,.2,t)*(1.-smoothstep(.72,1.,t));
		float r=length(p);
		float streams=trails(p,t,61.,31.)+trails(p,t,101.,87.)+trails(p,t,132.,671.);
		vec3 speed=vec3(.009,.025,.065)+vec3(.13,.27,.50)*r*.27;
		speed+=mix(vec3(.44,.76,1.),vec3(1.),min(1.,streams*.9))*streams*1.3;
		speed+=vec3(.54,.8,1.)*exp(-9.*r)*(.68+1.5*t);
		float flash=exp(-450.*(t-.786)*(t-.786));
		c=mix(c,speed,mask*fade)+mask*flash*vec3(.67,.87,1.);
	}
	COLOR=vec4(c*(1.-shade),1.);
}
