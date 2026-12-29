import AppKit
// El ícono: la C abierta a la derecha, con trazo de grosor que cambia, y el punto ámbar en la abertura. Uso: swift
// scripts/icono/dibujar-icono.swift <carpeta.appiconset> [carpeta del reloj]
func c(_ h:UInt32)->CGColor{CGColor(srgbRed:CGFloat(h>>16&255)/255,green:CGFloat(h>>8&255)/255,blue:CGFloat(h&255)/255,alpha:1)}
func cPath()->CGPath{ // coordenadas del SVG (y hacia abajo)
 let p=CGMutablePath(); let n=180
 let a0 = -47.97*Double.pi/180, a1 = -(360-47.97)*Double.pi/180 // exterior: por la izquierda
 for i in 0...n{let a=a0+(a1-a0)*Double(i)/Double(n); let pt=CGPoint(x:512+300*cos(a),y:512+300*sin(a)); i==0 ? p.move(to:pt):p.addLine(to:pt)}
 let b0 = 51.99*Double.pi/180, b1 = (360-51.99)*Double.pi/180 // interior, de regreso
 for i in 0...n{let a=b0+(b1-b0)*Double(i)/Double(n); p.addLine(to:CGPoint(x:510+200*cos(a),y:512+200*sin(a)))}
 p.closeSubpath(); return p
}
func render(_ name:String, size s:Int=1024, bg:(UInt32,UInt32), arc:(UInt32,UInt32), dot:(UInt32,UInt32)){
 let cs=CGColorSpace(name:CGColorSpace.sRGB)!
 let ctx=CGContext(data:nil,width:s,height:s,bitsPerComponent:8,bytesPerRow:0,space:cs,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
 ctx.translateBy(x:0,y:CGFloat(s)); ctx.scaleBy(x:CGFloat(s)/1024,y:-CGFloat(s)/1024)
 func grad(_ g:(UInt32,UInt32),_ y0:CGFloat,_ y1:CGFloat){let gr=CGGradient(colorsSpace:cs,colors:[c(g.0),c(g.1)] as CFArray,locations:[0,1])!;ctx.drawLinearGradient(gr,start:CGPoint(x:0,y:y0),end:CGPoint(x:0,y:y1),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])}
 grad(bg,0,1024)
 ctx.saveGState(); ctx.addPath(cPath()); ctx.clip(); grad(arc,212,812); ctx.restoreGState()
 ctx.saveGState(); ctx.addEllipse(in:CGRect(x:686,y:456,width:112,height:112)); ctx.clip(); grad(dot,456,568); ctx.restoreGState()
 let rep=NSBitmapImageRep(cgImage:ctx.makeImage()!)
 try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name))
}
let d=CommandLine.arguments[1]
let light=((UInt32(0x26231f),UInt32(0x070707)),(UInt32(0xFBFAF6),UInt32(0xD9D4CA)),(UInt32(0xF6C27A),UInt32(0xCF7E2A)))
render(d+"/AppIcon.png",bg:light.0,arc:light.1,dot:light.2)
render(d+"/AppIcon-Dark.png",bg:(0x0c0c0e,0x000000),arc:light.1,dot:light.2)
render(d+"/AppIcon-Tinted.png",bg:(0x000000,0x000000),arc:(0xFFFFFF,0xE6E6E6),dot:(0xA8A8A8,0x8C8C8C))
if CommandLine.arguments.count>2 { render(CommandLine.arguments[2]+"/AppIcon.png",bg:light.0,arc:light.1,dot:light.2) }
