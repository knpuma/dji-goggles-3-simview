import CoreGraphics

// Coordinates in the 100 x 72 design space, origin at the top left.
enum Optics {
    static var visor: CGPath {
        let p = CGMutablePath()
        p.move(to:CGPoint(x:8,y:34)); p.addQuadCurve(to:CGPoint(x:19,y:27),control:CGPoint(x:9,y:28))
        p.addQuadCurve(to:CGPoint(x:82,y:27),control:CGPoint(x:47,y:22))
        p.addQuadCurve(to:CGPoint(x:93,y:37),control:CGPoint(x:94,y:28))
        p.addLine(to:CGPoint(x:88,y:54)); p.addQuadCurve(to:CGPoint(x:72,y:63),control:CGPoint(x:86,y:65))
        p.addLine(to:CGPoint(x:62,y:62)); p.addQuadCurve(to:CGPoint(x:52,y:53),control:CGPoint(x:56,y:61))
        p.addQuadCurve(to:CGPoint(x:45,y:52),control:CGPoint(x:49,y:48))
        p.addLine(to:CGPoint(x:38,y:60)); p.addQuadCurve(to:CGPoint(x:18,y:61),control:CGPoint(x:30,y:66))
        p.addQuadCurve(to:CGPoint(x:12,y:54),control:CGPoint(x:13,y:60))
        p.closeSubpath(); return p
    }
    static var radio: CGPath {
        let p=CGMutablePath()
        p.move(to:CGPoint(x:64,y:9)); p.addQuadCurve(to:CGPoint(x:93,y:15),control:CGPoint(x:81,y:5))
        p.move(to:CGPoint(x:67,y:17)); p.addQuadCurve(to:CGPoint(x:89,y:22),control:CGPoint(x:79,y:15))
        return p
    }
    static var lens: CGPath {
        let p=CGMutablePath()
        p.move(to:CGPoint(x:18,y:38)); p.addQuadCurve(to:CGPoint(x:43,y:33),control:CGPoint(x:29,y:33))
        p.move(to:CGPoint(x:61,y:34)); p.addLine(to:CGPoint(x:81,y:36))
        return p
    }
}
