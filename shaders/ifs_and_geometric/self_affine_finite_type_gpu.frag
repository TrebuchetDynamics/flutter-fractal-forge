#include <flutter/runtime_effect.glsl>
precision highp float;
// Sheared self-affine carpet K = A^-1 (K + D), A = [[2, 1], [0, 3]].
// D holds every digit (i, j), i in {0, 1}, j in {0, 1, 2}, except (0, 1).
// An integer matrix with integer digits satisfies the finite type condition.
// The full-digit tile covers the plane by integer translates, so the carpet
// repeats in every lattice cell and each view shows complete copies.
uniform float uTime; uniform vec2 uResolution; uniform vec2 uCenter; uniform float uZoom; uniform float uIterations; uniform float uBailout; uniform float uColorScheme; uniform float uTransparentBg; uniform float uDepth;
out vec4 fragColor;
vec3 linearToSRGB(vec3 x){x=clamp(x,0.0,1.0);bvec3 c=lessThan(x,vec3(0.0031308));return mix(1.055*pow(max(x,vec3(0.0031308)),vec3(1.0/2.4))-0.055,x*12.92,vec3(c));}
// Left edge of the full-digit tile at height y: g(y) = (g(fract(3y)) - y) / 2.
float tileEdge(float y){float g=0.0;float w=0.5;for(int k=0;k<14;k++){g-=y*w;y=fract(3.0*y);w*=0.5;}return g;}
vec3 palette(float t,float s){return 0.5+0.5*cos(6.28318*(t+0.61803*floor(s+0.5)+vec3(0.0,0.33,0.67)));}
void main(){
  vec2 fc=FlutterFragCoord().xy;
  float sc=max(1.0,min(uResolution.x,uResolution.y));
  float zoom=max(uZoom,1e-6);
  // About two tiles across the short side at zoom 1. The centre has the same
  // scale as the pixel offset, so a drag moves the picture with the finger.
  vec2 p=2.1*((fc-.5*uResolution)/sc/zoom+uCenter)+vec2(0.0,0.5);
  // A level divides the cell height by 3. Stop when a cell is smaller than a
  // pixel, and shade the levels that are left as their expected coverage.
  float wanted=clamp(uDepth,2.0,16.0);
  float visible=floor(log(sc*zoom/2.1)/log(3.0));
  int depth=int(clamp(min(wanted,visible),2.0,16.0));
  float coverage=pow(5.0/6.0,wanted-float(depth));
  // Move the point into the lattice cell (row, column) of its tile.
  float row=floor(p.y);
  float y=p.y-row;
  float column=floor(p.x-tileEdge(y));
  float x=p.x-column;
  float tint=0.15+0.7*y+0.08*mod(row+column,2.0);
  float level=float(depth);
  for(int k=0;k<16;k++){
    if(k>=depth)break;
    float j=min(floor(3.0*y),2.0);
    float y2=3.0*y-j;
    float u=2.0*x+y;
    float i=clamp(floor(u-tileEdge(y2)),0.0,1.0);
    if(i<0.5&&abs(j-1.0)<0.5){level=float(k);break;}
    x=u-i;y=y2;
  }
  bool inSet=level>float(depth)-0.5;
  if(!inSet&&uTransparentBg>0.5){fragColor=vec4(0.0);return;}
  vec3 bg=vec3(0.015,0.018,0.03);
  vec3 ink=palette(tint,uColorScheme);
  vec3 removed=bg+ink*(0.06+0.3*level/float(depth));
  vec3 col=inSet?mix(bg+ink*0.36,ink,coverage):removed;
  fragColor=vec4(linearToSRGB(col),1.0);
}
