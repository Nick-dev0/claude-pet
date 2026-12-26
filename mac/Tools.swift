// Peitsche und Streichelhand: reine Rechnung ohne Fenster, damit Check.swift sie pruefen kann.
// Einheiten sind Figur-Pixel, y nach unten.
import AppKit

// Stiel in der Hand plus Riemen aus Punkten, die der Mausbewegung mit Schwung folgen.
struct Lash {
    static let parts = 21, link = 1.0, stick = 3.4
    static let reach = stick + Double(parts) * link   // weiter kommt die Spitze nicht vom Mauszeiger weg
    static let hitSpeed = 110.0   // Figur-Pixel je Sekunde; langsames Darueberfahren tut nicht weh

    private(set) var grip: CGPoint
    private(set) var angle = -0.35
    private(set) var points: [CGPoint]
    private var speed = [CGVector](repeating: .zero, count: parts)

    var top: CGPoint { CGPoint(x: grip.x + Self.stick * sin(angle), y: grip.y - Self.stick * cos(angle)) }
    var moving: Bool { speed.contains { hypot($0.dx, $0.dy) > 1 } }

    init(_ grip: CGPoint) {
        self.grip = grip
        points = (0..<Self.parts).map { CGPoint(x: grip.x, y: grip.y - Self.stick + Double($0) * Self.link) }
    }

    // Liefert die Richtung des Schlags (1 = nach rechts), wenn der Riemen schnell genug durch den Koerper zieht.
    mutating func move(to target: CGPoint, dt: Double, body: CGRect) -> Double? {
        guard dt > 0 else { return nil }
        let steps = (dt / 0.004).rounded(.up), h = dt / steps, from = grip
        let vx = (target.x - from.x) / dt
        var hit: Double?
        for step in 1...Int(steps) {
            let k = Double(step) / steps
            grip = CGPoint(x: from.x + (target.x - from.x) * k, y: from.y + (target.y - from.y) * k)
            angle += (max(-1.3, min(1.3, -0.35 + vx * 0.006)) - angle) * (1 - exp(-h * 18))

            let before = points
            for i in 1..<Self.parts {
                points[i].x += speed[i].dx * exp(-h * 2) * h
                points[i].y += (speed[i].dy * exp(-h * 2) + 110 * h) * h
            }
            points[0] = top
            for _ in 0..<20 {
                for i in 1..<Self.parts {
                    let dx = points[i].x - points[i - 1].x, dy = points[i].y - points[i - 1].y
                    let d = max(0.001, hypot(dx, dy)), pull = (d - Self.link) / d / (i == 1 ? 1 : 2)
                    points[i].x -= dx * pull; points[i].y -= dy * pull
                    if i > 1 { points[i - 1].x += dx * pull; points[i - 1].y += dy * pull }
                }
            }
            for i in 0..<Self.parts {
                speed[i] = CGVector(dx: (points[i].x - before[i].x) / h, dy: (points[i].y - before[i].y) / h)
                if body.contains(points[i]), hypot(speed[i].dx, speed[i].dy) > Self.hitSpeed {
                    hit = speed[i].dx < 0 ? -1 : 1
                }
            }
        }
        return hit
    }
}

// Reiben auf der Figur sammelt Weg an, Stillhalten baut ihn ab.
struct Rub {
    private var last: CGPoint?
    private var way = 0.0

    mutating func move(to p: CGPoint, dt: Double, body: CGRect) -> Bool {
        let d = last.map { hypot(p.x - $0.x, p.y - $0.y) } ?? 0
        last = p
        way = min(30, way * exp(-dt * 2) + (body.contains(p) ? d : 0))
        return way > 14 && body.contains(p)
    }
}
