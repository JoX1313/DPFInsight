import SwiftUI

// Orthographic projection of the cartridge and open longitudinal channels.
// No saturation is drawn unless a reference mass is available.
struct FilterDrawing: View {
    var fill: Double
    var burning: Bool
    var phase: Int
    var rpm: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var rotation = 0.0
    @GestureState private var drag = 0.0
    var body: some View {
        let angle = max(-0.74,min(0.74,0.31+rotation+drag))
        Canvas { c, size in
            c.scaleBy(x:size.width/352,y:size.height/146)
            let ink = Color(red:0.68,green:0.74,blue:0.78)
            let heat = burning ? Color(red:1,green:0.42,blue:0.16) : Color.amber
            let k = CGFloat(sin(angle))
            let length = CGFloat(cos(angle))
            func p(_ x:CGFloat,_ y:CGFloat,_ z:CGFloat) -> CGPoint {
                CGPoint(x:176+x*length+z*k,y:73+y-0.09*x+0.12*z)
            }
            func ring(_ x:CGFloat,_ r:CGFloat) -> Path {
                var path = Path()
                for i in 0...48 {
                    let a = CGFloat(i)*CGFloat.pi/24
                    let v = p(x,r*cos(a),r*sin(a))
                    if i == 0 { path.move(to:v) } else { path.addLine(to:v) }
                }
                return path
            }
            func line(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ width:CGFloat = 1) {
                var path = Path()
                path.move(to:a); path.addLine(to:b)
                c.stroke(path,with:.color(color),lineWidth:width)
            }
            for side:CGFloat in [-1,1] {
                for n in 0..<24 {
                    let y = cos(CGFloat(n)*CGFloat.pi/12)
                    let z = sin(CGFloat(n)*CGFloat.pi/12)
                    let joint = p(134*side,y*13,z*13)
                    line(p(90*side,y*50,z*50),joint,ink.opacity(0.21),0.65)
                    line(joint,p(166*side,y*13,z*13),ink.opacity(0.22),0.65)
                }
                for x:CGFloat in [92,96,134,166] {
                    c.stroke(ring(x*side,x<100 ? 51 : 13),with:.color(ink.opacity(0.74)),lineWidth:1)
                }
            }
            for i in -10...10 {
                let y = CGFloat(i)*4.6
                let z = sqrt(max(0,2500-y*y))
                line(p(-90,y,-z),p(90,y,-z),ink.opacity(0.22),0.65)
                line(p(-90,y,z),p(90,y,z),ink.opacity(0.55),1)
                if i.isMultiple(of:2), fill >= 0 {
                    let x: CGFloat = -90 + 180*CGFloat(min(100,fill))/100
                    line(p(-90,y+1,z),p(x,y+1,z),heat,2)
                }
                if burning {
                    let x = CGFloat((phase + (i+10)*11)%120)*1.3-90
                    line(p(x,y,z),p(x+22,y,z),heat.opacity(0.85),1.6)
                }
            }
            let face:CGFloat = k >= 0 ? -90 : 90
            c.fill(ring(face,50),with:.color(Color(white:0.105)))
            c.stroke(ring(face,50),with:.color(ink),lineWidth:1.3)
            for i in -7...7 {
                let y = CGFloat(i)*6
                let z = sqrt(2256-y*y)
                line(p(face,y,z),p(face,y,-z),ink.opacity(0.6),0.7)
                line(p(face,z,y),p(face,-z,y),ink.opacity(0.6),0.7)
            }
            if rpm > 0 && !reduce {
                for i in 0..<12 {
                    let x = CGFloat((phase*3 + i*31)%322)-161
                    if abs(x)>102 { line(p(x,CGFloat(i%5)*3-6,0),p(x+7,CGFloat(i%5)*3-6,0),heat,1.5) }
                }
            }
        }
        .aspectRatio(352.0/146.0,contentMode:.fit)
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance:12).updating($drag) { v,s,_ in
            s = Double(v.translation.width)/180
        }.onEnded { v in rotation = max(-1.05,min(0.43,rotation+Double(v.translation.width)/180)) })
        .accessibilityLabel(diagnosticText("Schemat filtra DPF","DPF schematic"))
        .accessibilityValue(fill < 0 ? "—" : "≈ " + String(Int(fill)) + "%")
    }
}
