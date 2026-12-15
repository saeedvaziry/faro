import AppKit

// The canonical clock is 30 fps. A 15 fps proxy samples exactly every other frame.
extension Canvas {
    func frame(_ f:Int) {
        let t=F(f)/30
        switch f {
        case 0..<90: opening(t)
        case 90..<180: ocean(f-89)
        case 180..<390: product(t-6)
        case 390..<450: gap(t-13)
        case 450..<540: notify(t-15)
        case 540..<612: providers(t-18)
        default: finale(t-20.4)
        }
    }
}
let args=CommandLine.arguments
let w=Int(args[2])!, canvas=Canvas(w)
if args[1]=="poster" {
    canvas.ocean(46,poster:true)
    saveImage(canvas.c.makeImage()!,base+"Bar-poster.jpg")
} else if args[1]=="stills" {
    for s in args.dropFirst(3) {
        autoreleasepool{
            let f=Int(s)!
            canvas.frame(f)
            saveImage(canvas.c.makeImage()!,base+"work/shot-\(f).jpg")
        }
    }
} else {
    let output=FileHandle.standardOutput
    for f in stride(from:Int(args[3])!,to:Int(args[4])!,by:Int(args[5])!){
        autoreleasepool {
            canvas.frame(f)
            canvas.c.flush()
            let data=Data(bytesNoCopy:canvas.c.data!,count:canvas.height*canvas.width*4,deallocator:.none)
            output.write(data)
        }
    }
}
