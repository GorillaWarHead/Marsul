import AppKit
for base in [16,32,128,256,512] {
 for scale in [1,2] {
  let n=base*scale
  let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
  let ctx=NSGraphicsContext.current!.cgContext
  ctx.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
  let tile=NSBezierPath(roundedRect:NSRect(x:92,y:92,width:840,height:840),xRadius:192,yRadius:192)
  NSGradient(starting:NSColor(srgbRed:0.06,green:0.79,blue:0.96,alpha:1),ending:NSColor(srgbRed:0.29,green:0.13,blue:0.92,alpha:1))!.draw(in:tile,angle:-63)
  NSColor.white.setFill()
  NSBezierPath(roundedRect:NSRect(x:211,y:296,width:602,height:478),xRadius:202,yRadius:202).fill()
  let tail=NSBezierPath()
  tail.move(to:NSPoint(x:310,y:425));tail.line(to:NSPoint(x:301,y:227));tail.line(to:NSPoint(x:510,y:340));tail.close();tail.fill()
  let line=NSBezierPath()
  line.move(to:NSPoint(x:349,y:469));line.line(to:NSPoint(x:421,y:602));line.line(to:NSPoint(x:512,y:504));line.line(to:NSPoint(x:603,y:602));line.line(to:NSPoint(x:675,y:469))
  line.lineWidth=57;line.lineCapStyle = .round;line.lineJoinStyle = .round
  NSColor(srgbRed:0.18,green:0.37,blue:0.96,alpha:1).setStroke();line.stroke()
  NSGraphicsContext.restoreGraphicsState()
  let suffix=scale==2 ? "@2x":""
  try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Marsul.iconset/icon_\(base)x\(base)\(suffix).png"))
 }
}
func lengthBytes(_ n:Int)->Data {
 var v=UInt32(n).bigEndian
 return withUnsafeBytes(of:&v){Data($0)}
}
func chunk(_ type:String,_ data:Data)->Data{
 Data(type.utf8)+lengthBytes(data.count+8)+data
}
var chunks=Data()
for (type,file) in [("icp4","16x16"),("icp5","32x32"),("ic11","16x16@2x"),("ic12","32x32@2x"),("ic07","128x128"),("ic08","256x256"),("ic09","512x512"),("ic13","128x128@2x"),("ic14","256x256@2x"),("ic10","512x512@2x")] {
 let png=try Data(contentsOf:URL(fileURLWithPath:"Marsul.iconset/icon_\(file).png"))
 chunks.append(chunk(type,png))
}
try chunk("icns",chunks).write(to:URL(fileURLWithPath:"Marsul.app/Contents/Resources/Marsul.icns"))
