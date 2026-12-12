// Shimmer for the glitter bow of the "white-bow" skin (three.js).
//
// The bow's glitter pattern is baked into its texture inside white-bow.glb,
// but a .glb file can't store the animated twinkle. This module adds it at runtime:
// every flake flashes in its own rhythm and catches the light as the camera moves.
// The flakes are computed with the same formula as the baked texture, so the flashes
// line up with the flakes you see.
//
// Usage:
//   import { enableSkinGlitter } from './skins/white-bow/glitter.js';
//   const skin = await new GLTFLoader().loadAsync('skins/white-bow/white-bow.glb');
//   const glitter = enableSkinGlitter(skin.scene);
//   // in the render loop:
//   glitter.update(clock.getDelta());
//
// Without this module the skin still works, the bow just doesn't twinkle.

import * as THREE from 'three';

const GLSL = /* glsl */`
vec3 gH(vec3 p){p=vec3(dot(p,vec3(127.1,311.7,74.7)),dot(p,vec3(269.5,183.3,246.1)),dot(p,vec3(113.5,271.9,124.6)));return fract(sin(p)*43758.5453);}
vec3 gPal(float r){
  if(r<.24)return vec3(1.,.45,.68); if(r<.46)return vec3(.95,.30,.56); if(r<.62)return vec3(1.,.60,.78);
  if(r<.76)return vec3(.80,.20,.45); if(r<.88)return vec3(1.,.72,.85); return vec3(.98,.38,.62);}
`;

export function enableSkinGlitter(root, opts = {}) {
  let host = null;
  root.traverse((o) => { if (!host && o.userData && o.userData.skinGlitter) host = o; });
  if (!host) return { update() {} };

  const cfg = host.userData.skinGlitter; // { cell, shine, speed } — saved in the .glb
  const U = {
    gTime: { value: 0 },
    gCell: { value: cfg.cell },
    gShine: { value: opts.shine ?? cfg.shine },
    gSpeed: { value: opts.speed ?? cfg.speed },
    gInv: { value: new THREE.Matrix4() },
  };

  host.traverse((m) => {
    if (!m.isMesh) return;
    m.material.onBeforeCompile = (sh) => {
      Object.assign(sh.uniforms, U);
      sh.vertexShader = 'varying vec3 vBowP;\nuniform mat4 gInv;\n' + sh.vertexShader.replace(
        '#include <project_vertex>',
        '#include <project_vertex>\nvBowP=(gInv*modelMatrix*vec4(transformed,1.0)).xyz;');
      sh.fragmentShader = 'varying vec3 vBowP;uniform float gTime,gCell,gShine,gSpeed;\n' + GLSL + sh.fragmentShader.replace(
        '#include <emissivemap_fragment>',
        `#include <emissivemap_fragment>
        {
          vec3 q=vBowP/gCell,ip=floor(q),fp=fract(q);float best=-1.;vec3 id=vec3(0.);
          for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++)for(int z=-1;z<=1;z++){
            vec3 g=vec3(x,y,z),c=ip+g,o=gH(c);vec3 r=g+o-fp;float rad=.55+.45*fract(o.x*7.3);float d=length(r)/rad;
            float layer=fract(o.y*13.1+o.z*5.7);
            if(d<1.&&layer>best){best=layer;id=c;}
          }
          if(best>=0.){
            vec3 h=gH(id*1.37+3.1),col=gPal(h.x);
            float tw=pow(.5+.5*sin(gTime*gSpeed*(1.5+3.*h.y)+h.z*6.283),14.);
            vec3 fn=normalize(gH(id+7.7)-.5);float view=pow(max(0.,dot(fn,normalize(vViewPosition))),20.);
            float fl=(tw*.9+view*1.6)*gShine*step(.4,h.z+h.x*.3);
            totalEmissiveRadiance+=col*fl*.9+mix(col,vec3(1.),.6)*fl*.2;
          }
        }`);
    };
    m.material.needsUpdate = true;
  });

  return {
    update(dt) {
      U.gTime.value += dt;
      host.updateWorldMatrix(true, false);
      U.gInv.value.copy(host.matrixWorld).invert();
    },
    uniforms: U,
  };
}
