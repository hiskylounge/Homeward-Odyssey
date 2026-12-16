shader_type canvas_item;
float hash(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void fragment(){
	vec2 uv=UV;
	vec2 p=(uv-vec2(.828,.59))*vec2(1.77778,1.)*2.44;
	float r=length(p);
	vec3 c=mix(vec3(.018,.035,.084),vec3(.055,.14,.24),uv.x*uv.x);
	c+=vec3(.10,.32,.45)*exp(-abs(r-1.)*5.);
	vec2 star=floor(uv*vec2(960.,540.));
	c+=step(.9976,hash(star))*vec3(.62,.81,.96)*hash(star+2.);
	if(r<1.){
		vec3 n=vec3(p,sqrt(max(0.,1.-r*r)));
		float lit=max(0.,dot(n,normalize(vec3(-.8,-.7,-.32))));
		vec2 m=vec2(p.x,p.y+.27*p.x+.12*n.z)*vec2(7.,37.);
		float clouds=noise(m+noise(m*.57)*2.)*.6+noise(m*3.)*.27+noise(m*9.)*.13;
		c=vec3(.023,.052,.119)+lit*mix(vec3(.03,.27,.52),vec3(.58,.92,.93),clouds*clouds);
		c+=vec3(.34,.8,.95)*pow(r,16.)*(lit+.04);
	}
	c+=vec3(.48,.93,1.)*exp(-abs(r-1.)*220.)*clamp(.16-p.x-p.y,0.,1.);
	COLOR=vec4(c,1.);
}
