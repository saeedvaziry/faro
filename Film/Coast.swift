import AppKit

// Wind-sheared cloud noise in the far field with subpixel parallax.
private let haze:CGImage = {
    let w=1600, h=520
    let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,space:rgb,bitmapInfo:videoInfo)!
    let dst=ctx.data!.assumingMemoryBound(to:UInt8.self)
    func noise(_ x:F,_ y:F)->F {
        let i=Int(x.rounded(.down)),j=Int(y.rounded(.down)),idx=i+523*j
        let u=soft(x-F(i),0,1),v=soft(y-F(j),0,1)
        return mix(mix(hash(idx),hash(idx+1),u),mix(hash(idx+523),hash(idx+524),u),v)
    }
    for y in 0..<h {
        for x in 0..<w {
            var amp=0.52, val=0.0, u=F(x)/220, v=F(y)/76
            v += 1.7*noise(u/1.5,v/2)
            for _ in 0...6 {
                val+=amp*noise(u,v);amp*=0.52;u=u*2.15+1;v=v*2.12+9
            }
            let p=4*(y*w+x)
            let a=limit((val-0.31)*1.8)*soft(F(y),0,100)*soft(F(y),520,420)
            dst[p]=UInt8(183*a);dst[p+1]=UInt8(123*a);dst[p+2]=UInt8(78*a);dst[p+3]=UInt8(255*a)
        }
    }
    return ctx.makeImage()!
}()
extension Canvas {
    func sky(_ t:F,_ horiz:F) {
        grad(0,0,0,horiz,[(0,0x010516,1),(0.37,0x061631,1),(0.72,0x10385e,1),(1,0x417b9e,1)])
        glow(1360-120*t,horiz-106,1010,457,0x40b8fc,0.42)
        for i in 0..<1140 {
            let b=hash(i+572),x=hash(i)*2450+105*t-460, y=hash(i+274)*850
            let a=hash(i+269)*0.84*(1-soft(y,180,horiz))
            disk(x,y,0.46+pow(b,8)*1.48,0xceebff,a)
            if b>0.981 {glow(x,y,10,10,0x7ccaff,a*0.69)}
        }
        scope{
            c.setBlendMode(.screen)
            image(haze,rect(-470+88*t,horiz-695,2600,700),0.21)
            image(haze,rect(-260+60*t,horiz-328,2280,330),0.31)
        }
    }
    // The light source follows Blender's camera projection every frame.
    func beacon(_ x:F,_ y:F,_ theta:F,_ z:F,_ power:F) {
        scope{
            c.translateBy(x:x,y:y)
            c.rotate(by:theta)
            c.setBlendMode(.screen)
            let open=0.093*z+0.07*power
            for i in 0..<22 {
                let v=F(i)/22
                let h=2300*open*(0.62+v*0.82)
                scope{
                    c.move(to:CGPoint(x:0,y:-20*z));c.addLine(to:CGPoint(x:-2300,y:-h))
                    c.addLine(to:CGPoint(x:-2300,y:h));c.addLine(to:CGPoint(x:0,y:20*z));c.closePath();c.clip()
                    grad(0,0,-2180,0,[(0,0xffc15c,0.072),(0.38,0xffb03d,0.020),(1,0xff9446,0)])
                }
            }
        }
        flare(x,y,1+power*0.7,z*(1+power*1.9))
        glow(x,y,960,270,0xffac55,power*0.9)
    }
    func ocean(_ f:Int, poster:Bool=false) {
        let coords=track[f-1]
        let x=coords[0],y=coords[1],t=F(f-1)/30
        let rush=soft(t,2.38,2.97)
        let horizon=710+119*soft(t,0.2,2.3)+100*rush
        sky(t,horizon)
        image(readImage(base+String(format:"frames/frame_%04d.png",f)),whole)
        grad(0,670,0,1090,[(0,0x000519,0),(1,0x00030e,0.53)])
        grad(0,0,1280,0,[(0,0x010619,0.47),(1,0x010619,0)])
        glow(880,horizon+30,1600,170,0x67b0ee,0.13)
        dust(t,90,white,0.41)
        let angle=mix(-0.49,0.24,sin(min(t/3,1)*1.56))
        beacon(x,y,angle,0.86+0.29*t,rush*rush)
        if poster {
            grad(0,0,1100,0,[(0,0x010b1a,0.44),(1,0x010b1a,0)])
            text("Meet Bar.",118,506,186,.bold,white,0,-0.047)
            text("AI coding limits in your menu bar.",125,673,51,.medium,0xe3f0ff,0,-0.018)
        } else {
            fade(1-soft(t,2.05,2.50)){
                let px=126-16*t
                reveal("Which one",px,467,122,t-0.07,white,0)
                reveal("runs out first?",px,602,122,t-0.25,white,0)
            }
        }
        if t<0.24 {fill(black,1-soft(t,0,0.24))}
        if t>2.66 {fill(0xffefd0,soft(t,2.66,3.01))}
    }
    func finale(_ t:F) {
        let f=min(122,91+Int(round(max(0,t)*30)))
        let row=track[f-1]
        void(t)
        glow(960,442,800,550,0x105faf,0.52)
        let toMark=soft(t,0.68,1.12)
        let d=1.0-0.72*snap(t,0.04,1.2)
        if toMark<1 {
            scope{
                c.translateBy(x:960,y:540-235*toMark);c.scaleBy(x:d,y:d);c.translateBy(x:-960,y:-540)
                let side=1080-130*soft(t,0.51,1.12)
                let r=rect(960-side/2,540-side/2,side,side)
                let rad=side*0.22*soft(t,0.01,0.79)
                c.addPath(CGPath(roundedRect:r,cornerWidth:rad,cornerHeight:rad,transform:nil));c.clip()
                sky(t,800)
                image(readImage(base+String(format:"frames/frame_%04d.png",f)),whole)
                beacon(row[0],row[1],0.29-0.4*t,1.4,0.58)
            }
        }
        let p=snap(t,0.79,1.55)
        let y=540-235*toMark
        symbol(icon,960,y,337-22*p,toMark)
        let pulse=sin(Double.pi*soft(t,0.58,1.21))
        flare(960,y-48,1.18*pulse,1.05)
        glow(960,305,245,245,0xffcf6c,0.24*exp(-pow((t-2.14)*6,2)))
        reveal("Bar",960,550,180,t-0.85)
        fade(soft(t,1.04,1.36)){
            text("Free & open source",960,703+(1-p)*33,54,.medium,0xc0d4e9)
        }
        fade(soft(t,1.2,1.59)){text("usebar.app",960,861,54,.semibold,white)}
        if t<0.20 {fill(black,1-soft(t,0,0.20))}
        if t>3.32 {fill(black,soft(t,3.32,3.60))}
    }
}
