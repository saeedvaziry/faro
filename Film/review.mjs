// Run from the repository root with node Film/review.mjs
import { createServer } from 'node:http'
import { createReadStream, statSync } from 'node:fs'
const root = 'dist/film/'
const paths = {
  '/':'Film/review.html', '/icon.svg':'Scripts/AppIcon.svg',
  '/night.webp':'website/static/assets/tide-night.webp', '/font.ttf':'website/static/assets/dmsans.ttf'
}
for (const name of ['Bar-4K.mp4','Bar-1080p.mp4','Preview.mp4','Bar.wav','Storyboard.jpg',
                    ...Array.from({length:6},(_,i)=>'stills/'+(i+1)+'.jpg')]) paths['/'+name]=root+name
const types = {html:'text/html; charset=utf-8',svg:'image/svg+xml',webp:'image/webp',jpg:'image/jpeg',mp4:'video/mp4',ttf:'font/ttf',wav:'audio/wav'}
const stat = p => statSync(p,{throwIfNoEntry:false})
createServer((req,res)=>{
  const p = req.url.split('?')[0]
  res.setHeader('Cache-Control','no-store')
  res.setHeader('Cross-Origin-Resource-Policy','same-origin')
  if (p==='/list'){
    res.setHeader('Content-Type','application/json')
    return res.end(JSON.stringify(Object.fromEntries(Object.entries(paths).filter(([,v])=>v.startsWith(root)&&stat(v)?.size).map(([k,v])=>[k,stat(v).mtimeMs]))))
  }
  const file = Object.hasOwn(paths,p) && paths[p], s = file && stat(file)
  if (!s || !['HEAD','GET'].includes(req.method)) {res.writeHead(404);return res.end()}
  let a=0, b=s.size-1
  const range = /^bytes=(\d+)-(\d*)$/.exec(req.headers.range??'')
  if (range){
    a=+range[1]; b=range[2]?Math.min(+range[2],b):b
    if(a>b){res.writeHead(416);return res.end()}
    res.setHeader('Content-Range',`bytes ${a}-${b}/${s.size}`)
  }
  res.writeHead(range?206:200,{'Content-Type':types[file.split('.').pop()], 'Accept-Ranges':'bytes','Content-Length':b-a+1})
  if(req.method==='HEAD')return res.end()
  const stream=createReadStream(file,{start:a,end:b})
  res.on('close',()=>stream.destroy())
  stream.on('error',()=>res.destroy()).pipe(res)
}).listen(4724,'127.0.0.1',()=>console.log('http://127.0.0.1:4724'))
