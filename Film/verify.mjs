// Run from the repository root. Probe the container and decode each frame.
import {execFileSync} from 'node:child_process'
import {statSync,readFileSync} from 'node:fs'
import assert from 'node:assert/strict'
const dir='dist/film/'
const probe=path=>JSON.parse(execFileSync('ffprobe',['-v','error','-show_streams','-show_format','-of','json',dir+path],{encoding:'utf8'}))
const formats={'Preview.mp4':[960,540,15],'Bar-1080p.mp4':[1920,1080,30],'Bar-4K.mp4':[3840,2160,30]}
for (const name of (process.argv.length>2 ? process.argv.slice(2) : Object.keys(formats))) {
  const [width,height,fps]=formats[name], {streams,format}=probe(name)
  const video=streams.find(t=>t.codec_type==='video')
  const audio=streams.find(t=>t.codec_type==='audio')
  assert.deepEqual([video.width,video.height,video.r_frame_rate,+video.nb_frames],[width,height,fps+'/1',24*fps])
  assert.deepEqual([video.codec_name,video.pix_fmt,video.color_space],['h264','yuv420p','bt709'])
  assert.deepEqual([audio.codec_name,audio.channels,+audio.sample_rate],['aac',2,48000])
  for (const stream of [format,audio,video]) assert(Math.abs(+stream.duration-24)<.002)
  const samples=execFileSync('ffmpeg',['-v','error','-xerror','-i',dir+name,'-vf','scale=80:45,format=gray','-an','-f','rawvideo','-'],{maxBuffer:4e6})
  assert.equal(samples.length,80*45*24*fps)
  let dark=0
  for(let f=0;f<24*fps;f++){
    const patch=samples.subarray(3600*f,3600*(f+1))
    dark=patch.some(v=>v>38)?0:dark+1
    assert(dark<fps*.36,'Unexpected dark section at frame '+f)
  }
  const track=execFileSync('ffmpeg',['-v','error','-xerror','-i',dir+name,'-vn','-f','s16le','-'],{maxBuffer:6e6})
  const loudest=(a,b)=>{
    let peak=0
    for(let i=4*48000*a;i<4*48000*b;i+=2)peak=Math.max(peak,Math.abs(track.readInt16LE(i)))
    return peak
  }
  assert(loudest(13.05,14.95)<20,'The two-second break should be silent')
  assert(loudest(6,7)>8000 && loudest(15,16)>8000,'Check both downbeats')
  console.log(name,video.nb_frames+' frames',format.duration+'s',audio.sample_rate+' Hz stereo')
}
assert.equal(probe('Bar.wav').streams[0].duration_ts,24*48000)
assert.equal(JSON.parse(readFileSync(dir+'work/track.json')).length,122)
assert.equal(probe('Bar-poster.jpg').streams[0].width,3840)
for(const name of ['Bar.blend','Storyboard.jpg',...Array.from({length:6},(_,i)=>'stills/'+(i+1)+'.jpg')])assert(statSync(dir+name).size>5000)

