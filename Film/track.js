import { world_to_camera_view } from 'bpy_extras.object_utils'
const s=C.scene, positions=[]
const point=(p)=>{
  const v=world_to_camera_view(s,s.camera,Vector(p))
  return [v.x*1920,(1-v.y)*1080]
}
for(let i=1;i<=s.frame_end;i++){
  s.frame_set(i)
  positions.push([...point([0,0,11.64]),point([0,0,0])[1],point([0,0,14.18])[1]])
}
s.frame_set(46)
fs.write('dist/film/work/track.json',JSON.stringify(positions))
return [positions[0],positions[45],positions[89],positions[121]]
