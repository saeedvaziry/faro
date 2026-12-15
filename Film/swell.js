// Differential motion of deep-water waves. Two phase bases per wavelength.
// The GPU worker gets a portable, seekable mesh on every frame.
const s=C.scene, sea=D.materials.get('Northern sea')
const draft=D.objects.get('Swell')
if(draft)D.objects.remove(draft,{do_unlink:true})
bpy.ops.mesh.primitive_grid_add({x_subdivisions:392,y_subdivisions:432,size:106,location:[0,0,0]})
const surf=C.object
surf.name='Undertow';surf.data.materials.append(sea);surf.data.shade_smooth()
const pos=new Float32Array(surf.data.vertices.length*3)
surf.data.vertices.foreach_get('co',pos)
for(let i=0;i<pos.length;i+=3){
  pos[i]*=.85
  if(pos[i+1]>3)pos[i+1]+=(pos[i+1]-3)**2*.038
}
surf.data.vertices.foreach_set('co',pos)
surf.shape_key_add({name:'Still water'})
for(const [length,amp,angle,phase] of [[14,.35,.34,1],[9.6,.245,-.71,2.1],[6.4,.15,.57,4.6],[4.3,.111,-.32,.82],[2.65,.074,.21,3.8],[1.94,.054,-1.34,.66],[1.32,.038,.82,4.9],[.96,.026,-.47,2.03]]){
  const k=2*Math.PI/length, omega=Math.sqrt(9.81*k)
  for(const delta of [0,Math.PI/2]){
    const sk=surf.shape_key_add({name:length+'m '+(delta?'cos':'sin'),from_mix:false})
    sk.slider_min=-1.05;sk.slider_max=1.05
    const coords=new Float32Array(pos.length)
    for(let i=0;i<pos.length;i+=3){
      const theta=k*(pos[i]*Math.sin(angle)+pos[i+1]*Math.cos(angle))+phase+delta
      const lateral=.6*amp*Math.cos(theta)
      coords[i]=pos[i]+lateral*Math.sin(angle)
      coords[i+1]=pos[i+1]+lateral*Math.cos(angle)
      coords[i+2]=amp*Math.sin(theta)
    }
    sk.data.foreach_set('co',coords)
    for(let f=-2;f<=127;f+=3){
      sk.value=Math.cos(omega*f/30-delta)
      sk.keyframe_insert('value',{frame:f})
    }
  }
}
s.frame_set(46)
return {verts:pos.length/3,tracks:surf.data.shape_keys.key_blocks.length}
