shader_type canvas_item;
uniform float travel = 0.;
float hash(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void fragment(){
	vec2 uv=UV;
	vec2 p=uv*vec2(1920.,1080.);
	vec3 sky=mix(vec3(.035,.065,.175),vec3(.32,.32,.59),smoothstep(0.,.68,uv.y));
	sky=mix(sky,vec3(.99,.59,.48),smoothstep(.42,.79,uv.y));
	vec2 cloud=(p+vec2(travel*.018,p.x*.26))*vec2(.002,.006);
	float haze=noise(cloud)*.65+noise(3.*cloud)*.25+noise(9.*cloud)*.1;
	sky+=vec3(.18,.14,.29)*smoothstep(.42,.85,haze);
	vec2 s=(p+vec2(travel*.012,0.))/59.;
	vec2 i=floor(s);
	float k=hash(i);
	float d=length(fract(s)-.1-.8*vec2(hash(i+1.),hash(i-2.)));
	sky+=vec3(.78,.87,1.)*(1.-smoothstep(.0,.013+.023*k,d))*smoothstep(.08,.7,k)*(1.-smoothstep(.35,.73,uv.y));
	vec2 m=(p-vec2(1450.-travel*.024,386.))/219.;
	float r=length(m);
	vec3 col=sky+vec3(.32,.21,.15)*exp(-abs(r-1.)*8.);
	if(r<1.){
		float z=sqrt(max(0.,1.-r*r));
		float light=dot(vec3(m,z),normalize(vec3(-.82,-.57,-.25)));
		vec2 b=vec2(m.x,m.y+.35*m.x+.22*z)*vec2(9.,42.);
		float bands=noise(b+noise(b*.43)*2.)*.65+noise(b*4.)*.35;
		vec3 planet=mix(vec3(.18,.16,.37),vec3(1.,.72,.54)*(.63+.45*bands),smoothstep(-.12,.8,light));
		col=mix(sky,planet,.68)+vec3(.97,.66,.46)*pow(r,14.)*max(.08,light);
	}
	COLOR=vec4(col,1.);
}
