import AppKit
extension Canvas {
    func opening(_ t:F) {
        void(t)
        let split=snap(t,1.43,1.98)
        let out=soft(t,2.7,3.0)
        if t<0.70 {
            let code="ship the next build"
            let typed=String(code.prefix(Int(step(t,0.04,0.46)*F(code.count))))
            let scale=0.93+0.12*t+0.21*soft(t,0.62,0.94)
            fade((1-soft(t,0.58,0.70))*soft(t,0,0.11)){
                around(960,540,scale){
                    box(rect(295,326,1330,428),41,0x101925,0.92,0xb7d2ef,1.8,0.32)
                    for i in 0...2 {disk(358+F(i)*39,383,12,[0xf66b62,0xffbc47,0x58c559][i])}
                    text("❯",399,567,64,.bold,0x66e4bc)
                    let length=text(typed,457,569,62,.medium,white,0,-0.01,1,true)
                    box(rect(465+length,534,32,70),3,amber)
                }
            }
        }
        let p=snap(t,0.70,1.12)
        let q=snap(t,1.45,1.95)
        let left=960-424*split
        fade(1-out){
            around(960,540,1.045-0.032*(t-0.8)+0.4*out){
                for i in 0...1 {
                    let x=i==0 ? left:1384, phase=i==0 ? p:q
                    if phase<0.001 {continue}
                    let col=i==0 ? 0xf7773f:0x469fff
                    glow(x,608,700,592,col,phase*0.19)
                    glow(x,765,410,73,col,phase*0.23)
                    fade(min(1,phase*2)){
                        let offset=100*(1-phase)
                        let s=i==0 ? 143.0:97.0
                        symbol(i==0 ? claude:icons[1],x-s,361+offset,63)
                        text(providerNames[i],x-s+52,362+offset,58,.medium,white,0,-0.03)
                        text("50%",x,574+offset,291,.bold,white,0.5,-0.05)
                        let ww=482*phase
                        box(rect(x-ww/2,777,ww,5.5),2.75,white,0.15)
                        box(rect(x-ww/2,777,ww/2,5.5),2.75,i==0 ? 0xffae80:0x94d8ff)
                        glow(x,780,35,20,col,0.95)
                        disk(x,780,5,white)
                    }
                }
                line(960,540-278*split,960,540+278*split,0x98b7d9,1.65,0.28*split)
            }
        }
        fill(black,out)
    }

    func menu(_ t:F) {
        let bounds=rect(0,0,374,182)
        scope{
            c.setShadow(offset:CGSize(width:0,height:-10*scale),blur:72*scale,color:color(0x00010a,0.65))
            box(bounds,20,0x151e2f)
        }
        scope{
            c.addPath(CGPath(roundedRect:bounds,cornerWidth:20,cornerHeight:20,transform:nil));c.clip()
            grad(7,8,309,178,[(0,0x303b4c,1),(0.52,0x222c3f,1),(1,0x18283a,1)])
            glow(297,219,182,115,0x335276,0.19)
        }
        box(bounds,20,0,0,white,0.53,0.37)
        text("Usage",20,19,14,.semibold,white,0,-0.016)
        text("↻",317,19,18,.medium)
        for k in 0..<3 {
            let y=14+F(k)*5
            line(342,y,355,y,white,1.3)
            let x=k==1 ? 346.0:351.0
            disk(x,y,2.52,white);disk(x,y,1.3,0x233145)
        }
        let focus=soft(t,3.8,4.47)
        for i in 0...1 {
            let y=55+F(i)*54
            let col=i==0 ? mint:orange
            let tick=54+300*(i==0 ? 0.4:0.6)
            let anim=snap(t,i==0 ? 0.27:0.16,i==0 ? 1.18:0.78)
            let attention=i==0 ? soft(t,3.08,3.45)*(1-focus):focus
            box(rect(10,y-14,354,53),10,white,0.063*attention)
            box(rect(20,y,24,24),6,white,0.075)
            symbol(icons[i],32,y+12,14,0.91)
            text(providerNames[i],54,y,13,.medium,white,0,-0.013)
            text("50% left",354,y,13,.semibold,white,1,-0.014)
            box(rect(54,y+10.5,300,3),1.5,white,0.14)
            box(rect(54,y+10.5,150*anim,3),1.5,col)
            box(rect(tick-1,y+8,2,8),1,white,0.58)
            let flick=exp(-pow((t-(i==0 ? 3.38:4.54))*3,2))
            glow(tick,y+12,36,16,col,0.55*flick)
            let label=i==0 ? "5 hours, under pace":"Runs out in 2h"
            let ink=(i==1 && t>4.94) ? 0xffc583:0xc9d2dd
            text(label,54,y+25.3,11,.regular,ink,0,-0.009)
            text(i==0 ? "Refills in 2h":"Refills in 3h",354,y+25.3,11,.regular,0xc9d2dd,1,-0.009)
        }
        line(20,147,354,147,white,0.42,0.13)
        text("Updated just now",354,163,11,.regular,0xb7c4d2,1,-0.01)
        let spark=1-soft(t,0.32,0.82)
        if spark>0{flare(234,121,spark,0.26)}
    }
    func status(_ t:F,_ center:F) {
        box(rect(0,0,1920,86),0,0x0d1523,0.54)
        line(0,86,1920,86,white,1.2,0.11)
        box(rect(center-152,7,304,72),15,white,0.17)
        symbol(icons[0],center-118,43,43)
        text("50%",center-86,43,39,.medium,white,0,-0.017)
        symbol(icons[1],center+23,43,43)
        text("50%",center+55,43,39, .medium,white,0,-0.017)
        let x=center+200
        box(rect(x,28,63,29),6,white,0,white,2.1,0.8)
        box(rect(x+4,32,49,21),3,white)
        box(rect(x+66,38,3,9),1,white)
        for radius in [10.0,20,30]{
            c.setLineWidth(6.0);c.setStrokeColor(color(white))
            c.addArc(center:CGPoint(x:x+121,y:60),radius:radius,startAngle: -.pi*0.76,endAngle: -.pi*0.24,clockwise:false);c.strokePath()
        }
        disk(x+121,60,3.2,white)
        text("9:41",x+185,43,40,.medium,white,0,-0.015)
    }
    func product(_ t:F) {
        let push=soft(t,2.28,3.32)
        let detail=soft(t,4.05,4.84)
        let zoom=snap(t,0.09,0.98)
        let out=soft(t,6.6,7)
        let a=1-push
        let ratio=mix(2.46,4.05,push)+0.62*detail
        let z=ratio+8*pow(1-zoom,1.5)
        let cx=mix(1370,960,push)
        let cy=mix(387,540,push)-72*detail
        let x=mix(960-234*z,cx-187*z,zoom)
        let y=mix(540-121*z,cy-91*z,zoom)
        fill(black)
        let w=2960+500*push+38*t
        image(night,rect(1960-w,-0.03*w,w,w*836/1881),0.94-0.44*push)
        grad(0,0,1650,0,[(0,0x010618,0.77),(0.57,0x020b22,0.42),(1,0x000922,0.11)])
        glow(1156,680,1080,795,0x3169ad,0.48)
        fade(a*soft(t,0.16,0.56)){status(t,1370)}
        fade(a){
            let textX=123-300*push
            reveal("Meet Bar.",textX,457,162,t-0.36,white,0)
            fade(soft(t,0.7,1.06)){
                text("AI coding limits in your",textX+4,626,59,.medium,0xdaeaff,0,-0.023)
                text("Mac’s menu bar.",textX+4,697,59,.medium,0xdaeaff,0,-0.023)
            }
        }
        scope{c.translateBy(x:x,y:y);c.scaleBy(x:z,y:z);menu(t)}
        if t<0.7 {
            let p=1-soft(t,0,0.66)
            glow(960,540,1840,230*p,0xffbb60,p)
            glow(960,540,1760,47*p,0xffedb5,p)
            fill(0xffefd0,1-soft(t,0,0.26))
        }
        if detail>0.45{
            let intensity=soft(t,4.58,5.25)
            grad(0,50,0,564,[(0,0x030615,0.71*intensity),(1,0x040913,0)])
        }
        fill(0x010308,out)
    }
    func gap(_ t:F) {
        fill(0x010308)
        let p=snap(t,0,0.45)
        let exit=1-soft(t,1.72,2)
        glow(1217,643,490,300,0x893805,0.18*p*exit)
        fade(exit) {
            around(960,518,1+0.026*t){
                reveal("An hour short.",960,469,165,t+0.08)
                // Three hours until refill, amber for the unsupplied last hour.
                let start=420.0, width=1080.0, h=667.0
                box(rect(start,h,width,6),3,white,0.16)
                box(rect(start,h,720,6),3,white,0.87)
                line(start+360,h-11,start+360,h+17,0x71777d,3)
                for i in 0..<23 {
                    let x=start+726+15.35*F(i)
                    let a=soft(t,0.01*F(i),0.32+0.01*F(i))
                    line(x,h+11,x+7,h-5,amber,4.5,a)
                }
                line(start+720,h-19,start+720,h+25,amber,4.5)
                line(start+width,h-19,start+width,h+25,amber,4.5)
                text("2h",1140,742,38,.medium,0xc2c9d2,0.5,-0.01,p)
                text("3h",1500,742,38,.medium,0xc2c9d2,0.5,-0.01,p)
            }
        }
    }

    func notify(_ t:F) {
        void(t)
        glow(1360,80,970,852,0x1c66bc,0.42)
        let end=1-soft(t,2.77,3)
        let pop=snap(t,0.015,0.52)
        let swap=snap(t,1.32,1.63)
        let tx=Int(step(t,1.54,2.28)*20)
        let typed=String("ship the next build".prefix(tx))
        fade(end){
            let fly=(1-snap(t,0.14,0.61))*220
            scope{
                c.translateBy(x:0,y:fly)
                box(rect(250,432,1420,394),40,0x090f1a,0.93,white,1.7,0.24)
                box(rect(252,434,1416,86),38,0x425069,0.16)
                for i in 0...2 {disk(310+F(i)*34,477,10,[0xff6158,0xffbd36,0x2dc948][i])}
                box(rect(982-517*swap,441,509,71),19,white,0.105,white,1.0,0.12)
                for i in 0...1 {
                    let x=719+517*F(i)
                    symbol(icons[i],x-(i==0 ? 138:84),476,38)
                    text(providerNames[i],x+28,476,37,.medium,white,0.5,-0.021,(i==0 ? 0.53+swap*0.47:1-swap*0.47))
                }
                line(251,522,1669,522,white,1.5,0.13)
                text("❯",346,671,52,.bold,0x63e3b6)
                let length=text(typed,402,671,50,.medium,white,0,-0.01,1,true)
                if t<2.34 {box(rect(407+length,643,23,56),2,amber)}
                else{text("↵",455+length,671,48,.medium,0x70edbf)}
                let u=soft(t,0.78,1.34)
                let cx=1198-u*440, cy=670-170*u-81*sin(u * .pi)
                if t<1.6 {
                    fade(soft(t,0.6,0.82)*(1-soft(t,1.34,1.6))){
                        c.setFillColor(color(0x040608));c.setStrokeColor(color(white));c.setLineWidth(4)
                        for (i,p) in [(0,0),(2,49),(15,39),(26,60),(36,55),(25,34),(42,33)].enumerated(){
                            let pt=CGPoint(x:cx+F(p.0),y:cy+F(p.1))
                            if i==0 {c.move(to:pt)}else{c.addLine(to:pt)}
                        }
                        c.closePath();c.drawPath(using:.fillStroke)
                    }
                }
            }
            scope {
                c.translateBy(x:(1-pop)*1700,y:0)
                box(rect(486,100,1072,259),55,0x263954,0.96,white,1.7,0.35)
                symbol(icon,621,229,169)
                text("Codex runs out in 2h",742,177,49,.semibold,white,0,-0.022)
                text("now",1476,176,32,.regular,0xb6c4d7,1)
                text("At this pace, the 5-hour limit runs out",742,242,41,.regular,0xdee8f4,0,-0.015)
                text("1h before it refills.",742,295,41,.regular,0xdee8f4,0,-0.015)
            }
            reveal("See it coming.",960,937,93,t-0.31)
        }
    }
    func providers(_ t:F) {
        void(t)
        let end=soft(t,2.07,2.4)
        fade(1-end){
            reveal("Your AI limits.",960,251,119,t+0.12)
            reveal("One menu bar.",960,382,119,t-0.02)
            for i in 0..<6 {
                let elapsed=t-F(i)*0.245
                if elapsed<0 {continue}
                let p=snap(elapsed,0,0.33)
                let ring=exp(-pow((elapsed-0.16)*5.0,2))
                let x=240+288*F(i), y=660+92*(1-p)
                let tint=[0xe96a36,0x3c80da,0xaab5d0,0x577eff,0x7094a8,0x7d7bfc][i]
                fade(p){
                    around(x,660,0.56+0.44*p+0.13*ring){
                        glow(x,y,240,240,tint,0.15+0.29*ring)
                        symbol(icons[i],x,y,128)
                    }
                    text(providerNames[i],x,827,37,.medium,0xe4eeff)
                }
            }
        }
        let flash=sin(soft(t,2.04,2.40) * .pi)
        flare(960,638,flash,1.43)
    }
}
