// See it coming. — original score and sound design, 120 BPM, F# minor.
// Run from the repository root. All sources are synthesized, including the keys and surf.
import { writeFileSync } from 'node:fs'
const S=48000, N=24*S, tau=Math.PI*2, buf=()=>new Float64Array(N)
const {min,max,sin,cos,exp,tanh,pow,round}=Math
const pitch=n=>440*2**((n-69)/12)
const curve=x=>min(1,max(0,x)), attack=(t,n)=>curve(t/n), decay=(t,n)=>exp(-t/n)
let seed=11119
const noise=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/2147483648-1}
const stereo=()=>[buf(),buf()]
const drums=stereo(), band=stereo(), fx=stereo(), wet=stereo()
const pump=buf()
function voice(bus,when,length,gain,pan,send,sample){
  const first=round(S*when),count=min(N-first,round(S*length))
  const l=gain*Math.sqrt(1-pan),r=gain*Math.sqrt(1+pan)
  for(let n=0;n<count;n++){
    const i=first+n
    const v=sample(n/S,n)*min(1,(count-n)/120)
    bus[0][i]+=v*l;bus[1][i]+=v*r
    if(send){wet[0][i]+=v*l*send;wet[1][i]+=v*r*send}
  }
}
function kick(at,vol=1,root=30){
  const f=pitch(root)
  voice(drums,at,.48,.65*vol,0,.025,t=>{
    const a=round((at+t)*S)
    pump[a]=max(pump[a],min(1,t/.002)*decay(t,.096)*vol)
    const shape=f*t+3.1*(1-decay(t,.036))+1.43*(1-decay(t,.0055))
    return (tanh(1.74*sin(tau*shape))*decay(t,.147)+.24*noise()*decay(t,.006))*attack(t,.00068)
  })
}
function snare(at,vol=1){
  voice(drums,at,.24,.31*vol,0,.16,t=>tanh(1.9*sin(tau*(182*t+1.6*(1-decay(t,.022)))))*decay(t,.061))
  for(const p of [-.32,.32]){
    let lp=0,sl=0
    voice(drums,at+(p>0?.003:0),.32,.24*vol,p,.29,t=>{
      lp+=.64*(noise()-lp);sl+=.14*(lp-sl)
      const clicks=t<.028?1-.6*((t%.009)/.009):.73
      return tanh(3*(lp-sl))*clicks*decay(t,.079)
    })
  }
}
function hat(at,level=.08,long=false,pan=0){
  let low=0
  voice(drums,at,long?.41:.14,level,pan,.19,t=>{
    let n=noise()+.36*sin(tau*t*7620)*sin(tau*t*4530)
    low+=.71*(n-low)
    return (n-low)*attack(t,.0009)*decay(t,long?.107:.027)
  })
}
function key(at,pitch,pan,level=.19){
  const hz=1800+85*pitch
  for(const [delta,str] of [[0,1],[.023,.39]]){
    let low=0,body=0
    voice(fx,at+delta,.083,level*str,pan,.15,t=>{
      const n=noise()
      low+=.67*(n-low);body+=.087*(n-body)
      return (sin(tau*t*(304+pitch*17))*.32*decay(t,.006)
        +body*2.9*decay(t,.016)
        +(1.6*low+.75*(n-low)+sin(tau*t*hz)*.20+sin(tau*t*hz*1.417)*.19)*decay(t,.005))*attack(t,.00035)
    })
  }
}
function air(at,dur,v,rising=false,shift=0){
  for(const pan of [-.78,.78]){
    let l=0,h=0,mid=0
    voice(fx,at,dur,v,pan,.31,t=>{
      const x=t/dur, u=rising ? x : 1-x
      const n=noise()
      l+=(.006+.34*u**4)*(n-l);h+=.007*(n-h);mid+=.0017*(n-mid)
      const swell=rising?x**2.5*curve((1-x)*27):attack(x,.015)*u**2.4
      return (l-h+mid*3.4)*swell*(1+shift*pan*(x-.5))
    })
  }
}
function undertow(at,dur,level){
  for(const side of [-.84,.84]){
    let lp=0,foam=0
    voice(fx,at,dur,level,side,.24,t=>{
      const x=t/dur
      const wave=sin(x*Math.PI)**1.55
      const n=noise();lp+=.007*(n-lp);foam+=(.03+wave*.21)*(n-foam)
      return (lp*2.7+foam*.36)*wave*(.76+sin(7*t+side)*.2)
    })
  }
}
function hit(at,root=30,vol=1){
  kick(at,vol,root)
  air(at,1.56,vol*.23)
  for(const p of [-.64,.64]){
    voice(fx,at,1.82,.103*vol,p,.41,t=>{
      const a=tau*(pitch(root+12)*(1+.009*p)*t+2.9*(1-decay(t,.11)))
      return tanh(sin(a)*1.76+sin(1.5*a)*.92+sin(2.03*a)*.38)*decay(t,.47)*attack(t,.005)
    })
  }
}
// Syncopated sub with upper harmonics for phone speakers.
function bass(at,n,dur,vol=1){
  const f=pitch(n)
  voice(band,at,dur,.258*vol,0,0,t=>{
    const a=tau*(f*t+.108*(1-decay(t,.011)))
    const b=sin(a)+.46*sin(2*a+.27)+.21*sin(3*a+.53)
    const grit=sin(4*a+1.58*sin(a))+.45*sin(6.01*a)
    return tanh(1.28*b+.62*grit*decay(t,.115))*attack(t,.004)*curve((dur-t)/.043)*(.72+.28*decay(t,.15))
  })
}
function lowPattern(at,n,level){
  for(const [d,semi,time,v] of [[0,0,.37,1],[.375,0,.104,.7],[.625,12,.159,.59],[.835,0,.268,.97],
      [1.124,0,.216,.79],[1.375,7,.099,.65],[1.54,0,.221,1],[1.86,12,.106,.5]])
    bass(at+d,n+semi,time,level*v)
}
// Detuned modal chords. Harmonic falloff and width open on the downbeat.
function pad(at,notes,dur,level,slow=.25){
  notes.forEach((note,i)=>{
    const freq=pitch(note)
    for(const pan of [-.79,.79]){
      const f=freq*(1+pan*(.0028+i*.00042)),phi=2*noise()
      voice(band,at,dur,level,pan,.38,t=>{
        const a=tau*f*t+phi+.09*sin(tau*.37*t+i)
        const e=attack(t,slow)*curve((dur-t)/.59)
        let m=sin(a)+.37*sin(2*a)+.17*sin(3*a)+.08*sin(4*a)+.04*sin(5*a)
        return e*m*(.93+.07*sin(3*t+i))
      })
    }
  })
}
function note(at,n,vol=.09,pan=0,d=.31,tail=.36){
  const f=pitch(n)
  voice(band,at,min(2,d*6),vol,pan,tail,t=>{
    const a=tau*f*t
    const pluck=sin(a+1.22*sin(2*a)*decay(t,.026))+.32*sin(2.004*a)*decay(t,.18)+.17*sin(3.008*a)*decay(t,.103)
    return pluck*decay(t,d)*attack(t,.0022)
  })
}
function bell(at,n,v){
  note(at,n,v,0,.47,.77)
  for(const p of [-.5,.5]){
    const f=pitch(n)*(1+p*.004)
    voice(fx,at,2.1,v*.24,p,.56,t=>attack(t,.007)*decay(t,.49)*(sin(tau*t*f*2.005)+.35*sin(tau*t*f*3.013)))
  }
}
// The first key press and the two readings.
undertow(0,3.55,.18)
for(let i=0;i<9;i++)key(.045+i*.053+.017*noise(),i%4,noise()*.41,.245+.059*noise())
pad(0,[42,49,56,61],3.54,.032,.68)
air(.33,.39,.2,true)
kick(.70,.67);note(.735,61,.132,-.43,.44,.74)
kick(1.46,.74);note(1.48,61,.14,.43,.44,.74)
for(const at of [1.98,2.46,2.71])kick(at,.41)
air(2.11,.87,.20,true,1.4)
// Offshore, accelerating towards the lens.
hit(3,30,.8);undertow(2.73,3.17,.52)
pad(2.92,[38,45,54,57,64],3.33,.038,.61)
for(let i=0;i<12;i++){
  const at=3+i*.25
  note(at,[54,61,64,69,66,61,64,73][i%8],.053+.005*i,i%2?-.4:.4,.165)
  if(i>=4)hat(at,.092,false,i%2?.43:-.43)
}
for(const [i,t] of [4,4.5,5,5.25,5.5,5.625,5.75,5.875].entries())snare(t,.17+.061*i)
air(3.53,2.46,.34,true,1.55)
for(const p of [-.5,.5]){
  voice(fx,4.07,1.91,.042,p,.52,t=>sin(tau*(164+t*81)*t*(1+p*.01))*t/2)
}
// Main pulse. The lamps alternate in the stereo field.
for(const [i,root] of [30,26,33,28].entries()){
  const t=6+i*2
  if(i===0)hit(t,root,1)
  else kick(t,.98,root)
  lowPattern(t,root,1)
  pad(t,[[42,49,57,61,68],[38,45,54,61,64],[45,52,59,61,66],[40,47,54,59,64]][i],2.42,.032,.09)
  for(const [d,v] of [[.5,.84],[1,.93],[1.5,.8]])kick(t+d,v,root)
  for(const d of [.5,1.5])snare(t+d,.87)
  for(let j=0;j<16;j++){
    const main=j%4===2
    hat(t+.125*j+(j%2?.013:0),main?.156:.05+Math.abs(noise())*.047,main,(j%2 ? 1:-1)*.52)
  }
  for(const [j,n] of [61,66,68,73,71,68,66,64].entries()){
    const d=j*.25
    note(t+d,n+[0,0,-3,-2][i],j%3===0?.092:.048,cos(j*.85)*.49,.128)
  }
}
bell(6.38,73,.121);bell(6.88,78,.127)
air(8.17,.96,.20,true,1.1);air(9.12,.62,.126)
note(9.4,78,.105,-.2,.26);note(10.55,73,.132,.18,.36)
air(11.9,1.10,.275,true)
for(const [i,time] of [12.5,12.75,12.875].entries())snare(time,.39+i*.14)
// One entire bar of silence, then the alert and release.
hit(15,26,1);bell(15.15,78,.174);bell(15.398,81,.136)
pad(15,[38,45,54,61,64],2.51,.045,.086)
pad(17,[40,47,54,59,64],1.45,.039,.083)
pad(18,[45,52,59,61,64],2.82,.042,.08)
lowPattern(15,26,.88);lowPattern(17,28,.88);lowPattern(19,33,.88)
for(let j=1;j<=10;j++){
  const t=15+j*.5
  kick(t,j%2?.74:.91)
  if(j%2)snare(t,.95)
}
for(let j=0;j<40;j++)hat(15+j*.125,j%2?.06:.127,j%4===2,cos(j)*.52)
key(16.32,3,0,.37)
for(let j=0;j<13;j++)key(16.557+j*.054,j%6,noise()*.22,.125)
key(17.34,-2,.11,.44)
for(let j=0;j<6;j++){
  note(18+j*.245,[66,69,73,76,80,81][j],.181,-.63+.25*j,.235,.42)
  hat(18+j*.245,.152,true,.43)
}
air(19.33,1.09,.31,true,1.42)
hit(20.40,30,.79);undertow(20.3,3.66,.25)
pad(20.42,[42,49,56,57,61,68],3.53,.031,.17)
bell(21.22,73,.215);bell(21.72,78,.232)
bass(21.21,30,1.45,.47)

// Filtered ping-pong and a small feedback delay network. Clear tails before the return.
const out=stereo()
for(const channel of [0,1]){
  const taps=[1423,1637,1987,2179].map(n=>new Float64Array(n+channel*79))
  const acc=new Float64Array(4)
  const delay=buf()
  let prev=0, hp=0
  for(let i=0;i<N;i++){
    const t=i/S
    if(t>=13&&t<15)continue
    if(i===15*S){for(const x of taps)x.fill(0);acc.fill(0);hp=prev=0}
    const off=channel?18000:12000
    delay[i]=wet[1-channel][i]+(i>=off?delay[i-off]*.38:0)
    const echo=i>=off?delay[i-off]:0
    const input=wet[channel][i]+echo*.24
    let sum=0
    for(let k=0;k<4;k++){
      const tap=taps[k]
      acc[k]+=.24*(tap[i%tap.length]-acc[k]);sum+=acc[k]
    }
    for(let k=0;k<4;k++){
      const tap=taps[k]
      tap[i%tap.length]=input+.76*(sum*.5-acc[k])
    }
    const a=drums[channel][i]+fx[channel][i]+(band[channel][i]+sum*.19+echo*.31)*(1-pump[i]*.81)
    hp=a-prev+.9974*hp;prev=a
    const gate=t<13?min(1,t/.012,(13-t)/.011):min(1,(t-15)/.003,(24-t)/.45)
    out[channel][i]=tanh(hp*1.27)*gate
  }
}
const data=Buffer.alloc(N*4)
let peak=0
for(let i=0;i<N;i++)for(let ch=0;ch<2;ch++){
  const v=out[ch][i]
  peak=max(peak,Math.abs(v))
  data.writeInt16LE(round(v*30145),4*i+2*ch)
}
writeFileSync('dist/film/work/mix.pcm',data)
console.log({samples:N,peak:20*Math.log10(peak*30145/32768)})
