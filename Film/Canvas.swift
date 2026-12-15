import AppKit
import CoreText
import ImageIO

typealias F = Double
let base = "dist/film/"
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
let white=0xf5f8ff, amber=0xffb454, pale=0xaac0d9, blue=0x70cbff
let black=0x030711, mint=0x40db7e, orange=0xff9f22

func limit(_ x:F)->F { min(1,max(0,x)) }
func step(_ t:F,_ a:F,_ b:F)->F {limit((t-a)/(b-a))}
func soft(_ t:F,_ a:F,_ b:F)->F {let x=step(t,a,b);return x*x*(3-2*x)}
func snap(_ t:F,_ a:F,_ b:F)->F {1-pow(1-step(t,a,b),4)}
func mix(_ a:F,_ b:F,_ t:F)->F {a+(b-a)*t}
func hash(_ i:Int)->F {
    var v = UInt32(truncatingIfNeeded:i) &* 0x9e3779b9
    v = (v ^ (v >> 16)) &* 0x21f0aaad
    v = (v ^ (v >> 15)) &* 0x735a2d97
    return F(v ^ (v >> 15))/4294967296
}
func color(_ hex:Int, _ alpha:F=1)->CGColor {
    CGColor(colorSpace:rgb,components:[F((hex>>16)&255)/255,F((hex>>8)&255)/255,F(hex&255)/255,limit(alpha)])!
}
func rect(_ x:F,_ y:F,_ w:F,_ h:F)->CGRect { CGRect(x:x,y:y,width:w,height:h) }
let whole=rect(0,0,1920,1080)
func readImage(_ file:String)->CGImage {
    let url = URL(fileURLWithPath:file) as CFURL
    guard let src=CGImageSourceCreateWithURL(url,nil),let im=CGImageSourceCreateImageAtIndex(src,0,nil) else {
        fatalError("Missing or unreadable image \(file)")
    }
    return im
}
func saveImage(_ img:CGImage,_ path:String) {
    let jpg=path.hasSuffix(".jpg")
    let out=CGImageDestinationCreateWithURL(URL(fileURLWithPath:path) as CFURL,(jpg ? "public.jpeg":"public.png") as CFString,1,nil)!
    CGImageDestinationAddImage(out,img,[kCGImageDestinationLossyCompressionQuality:0.94] as CFDictionary)
    precondition(CGImageDestinationFinalize(out))
}
func raster(_ file:String, _ size:Int, _ tint:Int?=nil)->CGImage {
    var src=try! String(contentsOfFile:file,encoding:.utf8)
    if let tint {
        src=src.replacingOccurrences(of:"currentColor",with:String(format:"#%06x",tint))
            .replacingOccurrences(of:"1em",with:"256")
    }
    let im=NSImage(data:Data(src.utf8))!
    return drawIcon(im,size)
}
func drawIcon(_ im:NSImage,_ size:Int)->CGImage {
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let ctx=NSGraphicsContext(bitmapImageRep:rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=ctx
    ctx.imageInterpolation = .high
    im.draw(in:rect(0,0,F(size),F(size)))
    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage!
}
let providerNames=["Claude Code","Codex","Grok","Antigravity","OpenCode","GitHub Copilot"]
let iconNames=["claude","openai","grok","antigravity","opencode","copilot"]
let icons=iconNames.map{raster("Sources/AIUsage/Icons/"+$0+".svg",384,white)}
let claude=raster("Sources/AIUsage/Icons/claude.svg",384,0xe68c62)
let icon=raster("Scripts/AppIcon.svg",1200)
let track=try! JSONDecoder().decode([[F]].self,from:Data(contentsOf:URL(fileURLWithPath:base+"work/track.json")))
let night=readImage("website/static/assets/tide-night.webp")
let videoInfo=CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

final class Canvas {
    let c:CGContext
    let width:Int, height:Int
    let scale:F
    init(_ w:Int){
        width=w;height=w*9/16;scale=F(w)/1920
        c=CGContext(data:nil,width:w,height:height,bitsPerComponent:8,bytesPerRow:w*4,space:rgb,bitmapInfo:videoInfo)!
        c.translateBy(x:0,y:F(height));c.scaleBy(x:scale,y:-scale)
        c.interpolationQuality = .high
        c.setShouldSmoothFonts(false)
        c.setShouldAntialias(true)
    }
    func scope(_ block:()->Void) {c.saveGState();block();c.restoreGState()}
    func fade(_ alpha:F,_ block:()->Void) {
        if alpha<=0 {return}
        if alpha>=1 {block();return}
        scope{c.setAlpha(alpha);c.beginTransparencyLayer(auxiliaryInfo:nil);block();c.endTransparencyLayer()}
    }
    func around(_ x:F,_ y:F,_ z:F,_ block:()->Void) {
        scope{c.translateBy(x:x,y:y);c.scaleBy(x:z,y:z);c.translateBy(x:-x,y:-y);block()}
    }
    func image(_ img:CGImage,_ r:CGRect,_ a:F=1) {
        if a<=0{return}
        scope{
            if a<1{c.setAlpha(a)}
            c.translateBy(x:r.minX,y:r.maxY);c.scaleBy(x:1,y:-1)
            c.draw(img,in:rect(0,0,r.width,r.height))
        }
    }
    func symbol(_ img:CGImage,_ x:F,_ y:F,_ s:F,_ a:F=1){image(img,rect(x-s/2,y-s/2,s,s),a)}
    func fill(_ ink:Int,_ a:F=1){c.setFillColor(color(ink,a));c.fill(whole)}
    func disk(_ x:F,_ y:F,_ r:F,_ ink:Int,_ a:F=1){c.setFillColor(color(ink,a));c.fillEllipse(in:rect(x-r,y-r,2*r,2*r))}
    func box(_ r:CGRect,_ radius:F,_ ink:Int,_ alpha:F=1,_ stroke:Int=0,_ weight:F=0,_ opacity:F=1) {
        let path=CGPath(roundedRect:r,cornerWidth:radius,cornerHeight:radius,transform:nil)
        c.addPath(path);c.setFillColor(color(ink,alpha));c.fillPath()
        if weight>0 {c.addPath(path);c.setStrokeColor(color(stroke,opacity));c.setLineWidth(weight);c.strokePath()}
    }
    func line(_ x:F,_ y:F,_ u:F,_ v:F,_ ink:Int,_ w:F=1,_ a:F=1){
        c.setStrokeColor(color(ink,a));c.setLineWidth(w);c.move(to:CGPoint(x:x,y:y));c.addLine(to:CGPoint(x:u,y:v));c.strokePath()
    }
    func grad(_ x:F,_ y:F,_ u:F,_ v:F,_ stops:[(F,Int,F)]) {
        let g=CGGradient(colorsSpace:rgb,colors:stops.map{color($0.1,$0.2)} as CFArray,locations:stops.map { stop in CGFloat(stop.0) })!
        c.drawLinearGradient(g,start:CGPoint(x:x,y:y),end:CGPoint(x:u,y:v),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
    }
    func glow(_ x:F,_ y:F,_ w:F,_ h:F,_ ink:Int,_ a:F,_ mode:CGBlendMode = .screen) {
        if a<0.0001 || w<=0 || h<=0{return}
        scope{
            c.setBlendMode(mode);c.translateBy(x:x,y:y);c.scaleBy(x:w,y:h)
            let g=CGGradient(colorsSpace:rgb,colors:[color(ink,a),color(ink,a*0.52),color(ink,a*0.14),color(ink,0)] as CFArray,locations:[0,0.28,0.64,1])!
            c.drawRadialGradient(g,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:1,options:[])
        }
    }
    @discardableResult
    func text(_ s:String,_ x:F,_ y:F,_ size:F,_ w:NSFont.Weight = .semibold,_ ink:Int=white,_ align:F=0.5,_ tight:F = -0.035,_ a:F=1,_ mono:Bool=false)->F {
        let font = mono ? NSFont.monospacedSystemFont(ofSize:size,weight:w) : NSFont.systemFont(ofSize:size,weight:w)
        let attr:[NSAttributedString.Key:Any]=[.font:font,.kern:size*tight,.foregroundColor:NSColor(cgColor:color(ink,a))!]
        let label=CTLineCreateWithAttributedString(NSAttributedString(string:s,attributes:attr))
        let width=CTLineGetTypographicBounds(label,nil,nil,nil)
        scope{
            c.translateBy(x:x-width*align,y:y+font.capHeight/2);c.scaleBy(x:1,y:-1)
            c.textMatrix = .identity;c.textPosition = .zero
            CTLineDraw(label,c)
        }
        return width
    }
    func reveal(_ s:String,_ x:F,_ y:F,_ size:F,_ t:F,_ ink:Int=white,_ align:F=0.5,_ weight:NSFont.Weight = .bold) {
        if t<=0{return}
        let p=snap(t,0,0.48)
        scope{
            c.clip(to:rect(-2000,y-size,6000,size*1.72))
            text(s,x,y+(1-p)*size*1.38,size,weight,ink,align,-0.036,soft(t,0,0.17))
        }
    }
    func dust(_ t:F,_ n:Int,_ ink:Int=white,_ opacity:F=0.3) {
        for i in 0..<n {
            let b=hash(i+852),x=(hash(i)*2100+14*b*t).truncatingRemainder(dividingBy:2100)-90
            let y=hash(i+640)*1180-50-6*t*b
            let a=opacity*hash(i+91)*(0.65+0.35*cos(t*1.4+F(i)))
            disk(x,y,0.4+1.6*pow(b,3),ink,a)
        }
    }
    func void(_ t:F) {
        fill(black)
        glow(840+sin(t)*320,960,1580,870,0x114173,0.54)
        glow(1470-100*t,120,1000,510,0x194479,0.38)
        dust(t,260,0x9cd6ff,0.34)
    }
    func flare(_ x:F,_ y:F,_ strength:F,_ size:F=1) {
        glow(x,y,590*size,540*size,0xff8421,0.4*strength)
        glow(x,y,205*size,180*size,0xff9b25,0.94*strength)
        glow(x,y,1000*size,11*size,0xffcc79,0.86*strength)
        glow(x,y,150*size,66*size,0xffde8a,strength)
        glow(x,y,86*size,70*size,0xfffbde,strength)
    }
}
