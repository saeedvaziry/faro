// Psychoscript for a fresh, empty Baku session. Distances in metres.
const s = C.scene, pi = Math.PI, tau = pi*2
s.render.engine = 'BLENDER_EEVEE'
s.render.film_transparent = true
s.render.image_settings.file_format='PNG'
s.render.image_settings.color_mode='RGBA'
s.render.resolution_percentage=100
s.eevee.taa_render_samples=24
s.eevee.shadow_pool_size='1536'
s.frame_start = 1
s.frame_end = 122
s.view_settings.view_transform = 'AgX'
s.view_settings.look = 'AgX - Medium High Contrast'
s.world = D.worlds.new('After twilight')
s.world.color = [.025,.065,.16]
const link=o=>{s.collection.objects.link(o);return o}
let seed=2743
function rand(){seed=seed*16807%2147483647;return seed/2147483647}
function mat(name,col,metal=0,rough=.36,emit=0){
  const m=D.materials.new(name)
  m.use_nodes=true
  const p=m.node_tree.nodes.get('Principled BSDF')
  const set=(k,v)=>{p.inputs.get(k).default_value=v}
  set('Base Color',[...col,1]);set('Metallic',metal);set('Roughness',rough)
  if(emit){set('Emission Color',[...col,1]);set('Emission Strength',emit)}
  return m
}
const enamel=mat('Porcelain • salt white',[.88,.84,.69],.13,.27),
  red=mat('Vermilion enamel',[.76,.043,.012],.21,.26),
  iron=mat('Gunmetal',[.034,.055,.091],.74,.265),
  brass=mat('Aged bronze',[.72,.29,.045],.73,.26),
  light=mat('Fresnel • hot core',[1,.49,.09],.1,.19,11),
  edge=mat('Sodium light',[1,.30,.027],.26,.24,2.7),
  basalt=mat('Wet basalt',[.052,.085,.141],.45,.31),
  shale=mat('Deep slate',[.023,.049,.09],.32,.39),
  sea=mat('Northern sea',[.008,.078,.152],.44,.2)
function relief(m,scale,dist,strength){
  const nt=m.node_tree, ns=nt.nodes
  const tc=ns.new('ShaderNodeTexCoord'),n=ns.new('ShaderNodeTexNoise'),b=ns.new('ShaderNodeBump')
  n.inputs.get('Scale').default_value=scale;n.inputs.get('Detail').default_value=4.0
  b.inputs.get('Strength').default_value=strength;b.inputs.get('Distance').default_value=dist
  nt.links.new(tc.outputs.get('Object'),n.inputs.get('Vector'))
  nt.links.new(n.outputs.get('Fac'),b.inputs.get('Height'))
  nt.links.new(b.outputs.get('Normal'),ns.get('Principled BSDF').inputs.get('Normal'))
}
relief(sea,1.3,.085,.38);relief(basalt,3,.12,.55);relief(shale,2,.15,.46);relief(enamel,17,.018,.14)
function finish(name,m,b=0){
  const o=C.object;o.name=name;o.data.materials.append(m)
  if(b>0){const mod=o.modifiers.new('Caught light','BEVEL');mod.width=b;mod.segments=3;mod.harden_normals=true}
  return o
}
function lathe(name,m,bottom,top,z0,z1,b=.018,x=0,y=0,n=96){
  bpy.ops.mesh.primitive_cone_add({vertices:n,radius1:bottom,radius2:top,depth:z1-z0,location:[x,y,(z0+z1)/2]})
  return finish(name,m,b)
}
function ring(name,m,r,z,t){
  bpy.ops.mesh.primitive_torus_add({location:[0,0,z],major_radius:r,minor_radius:t,major_segments:96,minor_segments:10})
  const o=finish(name,m);o.data.shade_smooth()
}
function box(name,m,x,y,z,w,d,h,a=0,b=.015){
  bpy.ops.mesh.primitive_cube_add({size:1,location:[x,y,z]})
  const o=finish(name,m,b);o.scale=[w,d,h];o.rotation_euler[2]=a;return o
}
// A layered, tapering navigation tower, a machined gallery and individual lens ribs.
lathe('Breakwater',shale,3.8,2.36,-.6,2.2,.12)
lathe('Plinth',iron,2.44,2.32,2.14,2.52,.07)
lathe('Masonry',enamel,2.2,1.34,2.48,9.78,.045)
lathe('Daymark',red,1.851,1.639,5.55,7.35,.014)
for(const [r,z] of [[2.21,2.62],[2.19,2.78],[1.41,9.41],[1.42,9.56]])ring('Cornice',enamel,r,z,.046)
for(const [a,z,r] of [[0,4.14,2.02],[-1.35,4.14,2.02],[1.35,4.14,2.02],[.64,8.48,1.50],[-.65,8.48,1.5]]){
  const slit=(m,d,w,h,b)=>box('Lantern window',m,Math.sin(a)*(r+d),-Math.cos(a)*(r+d),z,w,.20,h,a,b)
  slit(iron,0,.53,1.02,.16);slit(edge,.029,.36,.83,.14);slit(brass,.043,.41,.035,0)
}
lathe('Corbel',iron,1.37,2.11,9.64,10.05,.05)
lathe('Gallery',iron,2.19,2.19,10.03,10.27,.048)
ring('Gallery trim',brass,2.188,10.16,.038)
ring('Gallery lighting',edge,2.16,10.26,.019)
lathe('Lantern base',red,1.26,1.26,10.26,10.78)
lathe('Sill',iron,1.4,1.4,10.76,10.89)
for(let i=0;i<24;i++){
  const a=i/24*tau, x=Math.cos(a),y=Math.sin(a)
  lathe('Baluster',iron,.03,.03,10.25,10.96,0,2.09*x,2.09*y,10)
  if(i%2===0)lathe('Mullion',iron,.058,.058,10.86,12.42,0,1.26*x,1.26*y,12)
}
for(const z of [10.56,10.94])ring('Balcony rail',iron,2.09,z,.033)
lathe('Optic',light,.8,.8,10.91,12.32)
for(let i=0;i<15;i++)ring('Fresnel prism',i%3===0?light:edge,.84+.06*Math.sin(pi*i/14),11+i*.09,.047)
lathe('Eaves',iron,1.59,1.59,12.35,12.56,.055)
ring('Eaves trim',brass,1.58,12.40,.029)
lathe('Roof',red,1.53,.70,12.55,13.20)
lathe('Cap',red,.71,.12,13.19,13.50)
lathe('Spire',brass,.085,.045,13.42,14.18)
bpy.ops.mesh.primitive_uv_sphere_add({radius:.16,location:[0,0,13.64]});finish('Finial',brass)
// Stepped outcrop and scattered rock shelves.
for(let i=0;i<86;i++){
  const a=rand()*tau,d=2.2+rand()**1.25*6
  const r=1.6*rand()+.48, h=(8.6-d)*.27+r*.44
  bpy.ops.mesh.primitive_ico_sphere_add({subdivisions:2,radius:1,location:[d*Math.cos(a)*1.25,d*Math.sin(a)*.77,.04+rand()*.32]})
  const o=finish('Basalt',i%3?basalt:shale)
  o.scale=[r,r*.76,h];o.rotation_euler=[rand()*.5,rand()*.63,rand()*tau]
  for(const v of o.data.vertices)v.co=v.co.mul(.84+.32*rand())
}
bpy.ops.mesh.primitive_plane_add({size:2,location:[0,0,0]})
// Hold the water material until swell.js supplies the keyed wave geometry.
finish('Swell',sea)
function lamp(name,type,power,rgb,loc,at,size){
  const l=D.lights.new(name,type);l.energy=power;l.color=rgb
  if(type==='AREA'){l.shape='DISK';l.size=size}
  if(type==='POINT')l.shadow_soft_size=size
  const o=link(D.objects.new(name,l));o.location=loc
  if(at)o.rotation_euler=Vector(at).sub(o.location).to_track_quat('-Z','Y').to_euler()
}
lamp('Blue hour','AREA',4700,[.25,.58,1],[-9,-10,17],[0,0,6],9)
lamp('Moon rim','AREA',10600,[.23,.6,1],[6,7,17],[0,0,7],7)
lamp('Firelight','AREA',1810,[1,.45,.16],[6,-8,12],[0,0,8],6)
lamp('Optic glow','POINT',810,[1,.34,.045],[0,-1.23,11.63],null,1.15)
lamp('Reflection','AREA',2400,[1,.41,.08],[0,-2.66,10.36],[0,-7,0],2.35)
lamp('Foam','AREA',3020,[.13,.54,1],[-8,-16,8],[0,-12,0],12)
lamp('Dusk','SUN',.59,[.29,.49,1],[-25,12,22],[0,0,0],1)
const lens=D.cameras.new('Coast 36mm')
const cam=link(D.objects.new('Dolly',lens));s.camera=cam
lens.lens=36
function camera(f,a,d,z,target,shift){
  cam.location=[Math.sin(a)*d,-Math.cos(a)*d,z]
  cam.rotation_euler=Vector([0,0,target]).sub(cam.location).to_track_quat('-Z','Y').to_euler()
  cam.keyframe_insert('location',{frame:f});cam.keyframe_insert('rotation_euler',{frame:f})
  lens.shift_x=shift;lens.keyframe_insert('shift_x',{frame:f})
}
camera(1,-.38,41,1.65,5.8,-.157)
camera(39,-.15,32,2.7,6.6,-.205)
camera(70,.015,25,4.2,7.55,-.18)
camera(83,.081,19,6.5,9.34,-.096)
camera(90,.118,12,9.85,11.36,0)
camera(91,-.65,18,8.9,8.66,0)
camera(104,-.245,25,7.3,7.4,0)
camera(122,0,31,7.2,7.16,0)
s.frame_set(46)
return {objects:D.objects.length,frames:s.frame_end}
