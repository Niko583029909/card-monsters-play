// Browser port of CardDistortion.gdshader: pixel quantization, surface normals,
// emboss, tilt-controlled metallic lobe and spectral interference.
// Keeps the printed wrapper colors instead of replacing them with pure gold.
precision highp float;
varying vec2 v_uv;
uniform sampler2D u_texture;
uniform vec2 u_texel;
uniform vec2 u_tilt;
uniform vec4 u_bounds;
const vec3 LUMA=vec3(0.299,0.587,0.114);
float h12(vec2 p){vec3 q=fract(vec3(p.xyx)*0.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float quant(float v,vec2 px){float a=mod(px.x,2.0),b=mod(px.y,2.0);float th=(a*2.0+b*3.0-a*b*4.0)/4.0;return clamp(floor(v*4.0+th)/4.0,0.0,1.0);}
vec3 palette(float t){return vec3(.5)+vec3(.5)*cos(6.28318*(vec3(t)+vec3(.263,.416,.557)));}
void main(){
  vec4 tex=texture2D(u_texture,v_uv);
  if(tex.a<.01){gl_FragColor=vec4(0.0);return;}
  vec2 uv=(v_uv-u_bounds.xy)/u_bounds.zw;
  vec2 px=floor(uv*vec2(240.0,320.0)),p=(uv-.5)*vec2(1.0,1.3333);
  vec2 T=u_tilt*1.8,o=u_texel*2.0;
  float l0=dot(tex.rgb,LUMA);
  float hl=dot(texture2D(u_texture,v_uv-vec2(o.x,0.0)).rgb,LUMA);
  float hr=dot(texture2D(u_texture,v_uv+vec2(o.x,0.0)).rgb,LUMA);
  float hu=dot(texture2D(u_texture,v_uv-vec2(0.0,o.y)).rgb,LUMA);
  float hd=dot(texture2D(u_texture,v_uv+vec2(0.0,o.y)).rgb,LUMA);
  float rim=step(3.0,px.x)*step(px.x,236.0)*step(3.0,px.y)*step(px.y,316.0);
  vec3 N=normalize(vec3((hl-hr)*1.5*rim,(hu-hd)*1.5*rim,1.0));
  vec3 Ld=normalize(vec3(-.45-T.x*.6,-.55-T.y*.6,.75));
  float diffuse=dot(N,Ld)/Ld.z;
  float spec=pow(max(dot(reflect(-Ld,N),vec3(0.0,0.0,1.0)),0.0),24.0);
  float s=dot(p,vec2(.7,-.7))*1.4+dot(T,vec2(1.4,1.0));
  float lobe=quant(exp(-s*s*10.0),px);
  float ink=smoothstep(.18,.45,l0),amount=clamp(length(u_tilt)*1.4,0.0,1.0);
  float edge=1.0-smoothstep(.03,.15,min(min(uv.x,1.0-uv.x),min(uv.y,1.0-uv.y)));
  vec3 rainbow=palette((uv.x+uv.y)*1.5+(T.x-T.y)*.8);
  vec3 col=tex.rgb*clamp(mix(1.0,diffuse,.33*amount),.75,1.2);
  col*=1.0-.1*amount*(1.0-lobe);
  col+=vec3(1.0,.97,.88)*lobe*.16*amount*ink;
  col+=rainbow*(spec*.18+edge*lobe*.14)*amount*ink;
  float glitter=step(.985,fract(h12(px)+dot(T,vec2(1.3,.7))));
  col+=vec3(1.0,.97,.85)*glitter*.12*amount*ink;
  gl_FragColor=vec4(clamp(col,0.0,1.0),tex.a);
}
