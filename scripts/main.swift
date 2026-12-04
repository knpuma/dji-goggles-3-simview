import AppKit
import Foundation
let url = URL(fileURLWithPath:CommandLine.arguments[1])
let image = NSImage(size:NSSize(width:1024,height:1024))
image.lockFocus()
NSColor(red:0.075,green:0.105,blue:0.12,alpha:1).setFill()
NSBezierPath(roundedRect:NSRect(x:53,y:53,width:918,height:918),xRadius:211,yRadius:211).fill()
let ctx=NSGraphicsContext.current!.cgContext
ctx.translateBy(x:106,y:785); ctx.scaleBy(x:8.1,y:-8.1)
ctx.setFillColor(NSColor(red:0.95,green:0.945,blue:0.91,alpha:1).cgColor)
ctx.addPath(Optics.visor); ctx.fillPath()
ctx.setLineCap(.round); ctx.setLineWidth(4); ctx.setStrokeColor(NSColor.darkGray.cgColor)
ctx.addPath(Optics.lens); ctx.strokePath()
ctx.setStrokeColor(NSColor(red:0.93,green:0.68,blue:0.34,alpha:1).cgColor)
ctx.setLineWidth(5); ctx.addPath(Optics.radio); ctx.strokePath()
image.unlockFocus()
let bitmap = NSBitmapImageRep(data:image.tiffRepresentation!)!
try bitmap.representation(using:.png,properties:[:])!.write(to:url)
