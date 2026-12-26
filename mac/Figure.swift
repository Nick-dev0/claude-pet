// Portierung von Figure.cs: Posen, Outfits und Requisiten.
// Koordinaten in Figur-Pixeln, Ursprung zwischen den Fuessen, y nach oben negativ.
// Erwartet einen Kontext mit y nach unten (gespiegelte NSView).
import AppKit

enum Mode: Int, CaseIterable { case idle, walk, couch, sleep, coffee, dance, dizzy, hello, think, code, build, read, web, wait, done, ouch, petted }
enum Hat: Int, CaseIterable { case auto, none, santa, nightcap, helmet, explorer, scholar, party, wizard, crown, headphones }
enum Tool: Int { case none, whip, hand }
enum Eyes { case open, closed, happy, cross, squeezed }

struct Pose {
    var mode = Mode.idle
    var hat = Hat.none
    var t = 0.0, since = 0.0, lookX = 0.0, lookY = 0.0, squash = 0.0, scale = 1.0, happyAge = -1.0
    var dir = 1.0
    var air = false
    // Werkzeug des Nutzers: Lage in Figur-Pixeln, Zeit seit dem letzten Einsatz und von welcher Seite er kam.
    var tool = Tool.none
    var toolX = 0.0, toolY = 0.0, toolAge = 99.0, toolSide = 1.0
    var toolVisible = false
}

private let ink: UInt32 = 0x2B211D, white: UInt32 = 0xFFFFFF, cloth: UInt32 = 0x4E7F86
private let legX: [Double] = [-5, -3, 2, 4]
private let partyColors: [UInt32] = [0xF2C14E, 0x4AA3DF, 0x5DBB7B, 0xE4572E, 0xB07CC6, 0xF78DA7]

// 0xRRGGBB deckend oder 0xAARRGGBB
private func color(_ c: UInt32) -> CGColor {
    let a = c >> 24
    return CGColor(srgbRed: CGFloat(c >> 16 & 255) / 255, green: CGFloat(c >> 8 & 255) / 255, blue: CGFloat(c & 255) / 255,
                   alpha: a == 0 ? 1 : CGFloat(a) / 255)
}

final class Figure {
    static let u = 6.0, cols = 30.0, rows = 25.0
    static let ground = rows - 2 / 3.0

    static let whipHit = 0.2, whipTime = 0.6, petTime = 2.2   // Sekunden: Treffer, ganzer Schlag, Streicheln

    private var skin: CGGradient!
    private var edge: UInt32 = 0
    private var g: CGContext!

    init(_ c: UInt32) { setColor(c) }

    func setColor(_ c: UInt32) {
        func mix(_ to: Double, _ k: Double) -> UInt32 {
            [16, 8, 0].reduce(0) { out, shift in
                let v = Double(c >> shift & 255)
                return out | UInt32(v + (to - v) * k) << shift
            }
        }
        skin = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [color(mix(255, 0.16)), color(c), color(mix(0, 0.12))] as CFArray, locations: [0, 0.45, 1])
        edge = mix(0, 0.45)
    }

    // Ueberschwingendes Aufploppen von 0 auf 1.
    static func back(_ s: Double) -> Double {
        if s >= 1 { return 1 }
        let v = max(0, s) - 1
        return 1 + 2.7 * v * v * v + 1.7 * v * v
    }

    func draw(_ context: CGContext, _ p: Pose) {
        g = context
        g.setLineJoin(.round)
        g.setLineCap(.round)
        push {
            move(Self.cols * Self.u / 2, Self.ground * Self.u)
            scaleBy(Self.u, Self.u)
            let lying = !p.air && (p.mode == .couch || p.mode == .sleep)
            if !p.air { oval(0x38000000, 0, 0, (lying ? 13 : 7) * p.scale, 0.5) }
            push {
                scaleBy(p.scale, p.scale)
                if lying { self.lying(p) } else { standing(p) }
            }
            if p.happyAge >= 0 { text("\u{2665}", 0xF0506E, 0, -16.5 - p.happyAge * 4, 3.2 + p.happyAge, 1 - p.happyAge / 1.4) }
            if p.tool == .whip && (p.toolVisible || p.toolAge < Self.whipTime) { whip(p) }
            if p.tool == .hand && (p.toolVisible || p.toolAge < Self.petTime) { hand(p) }
        }
    }

    // ---------- Posen ----------

    private func standing(_ p: Pose) {
        let t = p.t
        var bob = 0.0, hop = 0.0, lean = 0.0, armL = 0.0, armR = 0.0, sy = 1.0, lx = p.lookX, ly = p.lookY
        var lift = [0.0, 0, 0, 0]
        var eyes = Eyes.open
        let m = p.air ? Mode.idle : p.mode
        let hit = (t * 1.5).truncatingRemainder(dividingBy: 1)
        var sip = 0.0
        let pain = p.toolAge - Self.whipHit   // ab 0 sitzt der Schlag

        if p.air {
            armL = 60 + 10 * sin(t * 22); armR = 60 - 10 * sin(t * 22)
            for i in 0..<4 { lift[i] = 0.5 + 0.5 * sin(t * 22 + Double(i) * .pi) }
        } else {
            switch m {
            case .idle:
                sy = 1 + 0.015 * sin(t * 2.4); armL = 4 * sin(t * 2.4); armR = armL
            case .walk:
                let step = t * 10
                bob = abs(sin(step)) * 0.45; lean = p.dir * 2 + 1.5 * sin(step)
                armL = 16 * sin(step); armR = -armL; lx = p.dir; ly = 0
                for i in 0..<4 { lift[i] = max(0, sin(step + Double(i) * .pi)) * 1.2 }
            case .coffee:
                let c = t.truncatingRemainder(dividingBy: 5) / 5
                sip = c > 0.5 && c < 0.9 ? sin((c - 0.5) / 0.4 * .pi) : 0
                armR = 8 + 48 * sip
                if sip > 0.5 { eyes = .closed }
            case .dance:
                let beat = sin(t * 5.6)
                hop = abs(beat) * 0.9; lean = 7 * beat; armL = 25 + 45 * beat; armR = 25 - 45 * beat
            case .dizzy:
                lean = 5 * sin(t * 5); armL = 15 * sin(t * 5); armR = armL; eyes = .cross
            case .hello:
                armR = 50 + 28 * sin(t * 11); bob = 0.3 * abs(sin(t * 5)); eyes = .happy
            case .think:
                lean = 2 * sin(t * 1.6); lx = 0.8 * sin(t * 0.8); ly = -1; armR = 35 + 4 * sin(t * 3)
            case .code:
                armL = -22 + 9 * sin(t * 24); armR = -22 - 9 * sin(t * 24); bob = 0.12 * sin(t * 12)
                lx = sin(t * 1.7); ly = 0.7
            case .build:
                armR = hit < 0.6 ? -70 + 95 * smooth(hit / 0.6) : 25 - 95 * smooth((hit - 0.6) / 0.15)
                bob = hit > 0.75 && hit < 0.9 ? 0 : 0.3; lx = 1; ly = 0.5
            case .read:
                armL = -20; armR = -20; lx = (t * 0.7).truncatingRemainder(dividingBy: 1) * 2 - 1; ly = 0.8
            case .web:
                armR = 8 + 3 * sin(t * 3); lx = 1; ly = -0.3
            case .wait:
                let w = t.truncatingRemainder(dividingBy: 1.8)
                hop = w < 0.9 ? abs(sin(w / 0.45 * .pi)) * 1.4 : 0; armL = 55 + 18 * sin(t * 14); armR = armL
            case .done:
                armR = 52 + 30 * sin(t * 11); armL = 14; hop = abs(sin(t * 5)) * 0.8; eyes = .happy
            case .ouch:
                if pain < 0 {   // sieht die Peitsche kommen
                    lx = p.toolSide; ly = -1; armL = 20; armR = 20; sy = 0.94
                } else {
                    let shock = exp(-pain * 3)
                    lean = -p.toolSide * 16 * shock * cos(pain * 13)
                    hop = 3 * shock * abs(sin(pain * 9))
                    armL = 45 + 25 * sin(pain * 34); armR = 45 - 25 * sin(pain * 34)
                    for i in 0..<4 { lift[i] = shock * (0.6 + 0.6 * sin(pain * 30 + Double(i) * .pi)) }
                    eyes = .squeezed
                }
            case .petted:
                lean = 4 * sin(p.toolAge * 7); sy = 0.95 + 0.025 * sin(p.toolAge * 14)
                armL = 10 + 6 * sin(t * 7); armR = 10 - 6 * sin(t * 7); eyes = .happy
            case .couch, .sleep: break
            }
        }
        if p.happyAge >= 0 { eyes = .happy }
        if eyes == .open && t.truncatingRemainder(dividingBy: 4.1) < 0.14 { eyes = .closed }

        push {
            move(0, -hop)
            rotate(lean)
            scaleBy(1 + p.squash * 0.22, sy - p.squash * 0.28)
            body(bob, armL, armR, lift)
            if m == .ouch && pain >= 0 { welt(p.toolSide, 1 - pain / 1.6) }
            if m == .petted { for side in [-1.0, 1] { oval(0x70F0506E, side * 4.3, -4.9, 1.1, 0.6) } }

            if m == .build { inHand(bob, armR, hammer) }
            if m == .coffee { inHand(bob, armR, mug) }

            push {
                move(0, -bob)
                face(eyes, lx, ly)
                if m == .code || m == .read { glasses() }
                if m == .dance { shades() }
                drawHat(p.hat)
            }

            if m == .code { laptop() }
            if m == .read { book(t) }
        }

        switch m {
        case .code: float(["{ }", "</>", ";"], 0x7CC4F0, 9, -8, t)
        case .dance: float(["\u{266A}", "\u{266B}"], 0xB07CC6, 9, -9, t); float(["\u{266B}", "\u{266A}"], 0x4AA3DF, -10, -8, t + 0.8)
        case .coffee: if sip < 0.1 { steam(9, -8.6, t) }
        case .web: globe(10.8, -8.6, t)
        case .build: block(hit)
        case .dizzy: stars(t)
        case .hello: bubble("Hallo!", p.hat)
        case .wait: bubble("Schau mal!", p.hat)
        case .done: confetti(p.since); bubble("Fertig!", p.hat)
        case .think: thinkBubble(t)
        case .ouch: if pain >= 0 { impact(p.toolSide, pain); tears(pain); bubble("Aua!", p.hat) }
        case .petted: float(["\u{2665}"], 0xF0506E, 9, -9, t); float(["\u{2665}"], 0xF78DA7, -9, -8, t + 0.8)
        default: break
        }
    }

    private func lying(_ p: Pose) {
        let t = p.t, grow = Self.back(p.since / 0.45), breath = 0.12 * sin(t * 1.7)
        let asleep = p.mode == .sleep

        push {
            scaleBy(grow, grow)
            sofa()

            // Beine liegen auf dem Polster, ein Fuss wippt.
            for pass in 0..<2 {
                for i in 0..<2 {
                    let k = Double(i)
                    push {
                        rotate((asleep ? 0 : 5 * sin(t * 3)) * k - 2, 1, -6)
                        part(pass, CGRect(x: 1, y: -6.4 - k * 0.7, width: 8.4 - k, height: 1.1), 0.2)
                        part(pass, CGRect(x: 8.6 - k, y: -7.6 - k * 0.7, width: 1, height: 2.3), 0.2)
                    }
                }
            }

            let tilt: Double = asleep ? -9 : -15
            let armR = asleep ? -30 : 14 + 5 * sin(t * 1.3)
            push {
                move(-3.6, -3.4 - breath)
                rotate(tilt)
                body(0, asleep ? -10 : 62, armR, nil)
                if !asleep { inHand(0, armR, drink) }
                face(asleep ? .closed : p.happyAge >= 0 ? .happy : .open, p.lookX, p.lookY)
                if !asleep { shades() }
                drawHat(p.hat)
            }

            if asleep {
                push {
                    move(0, -breath)
                    box(0x8E7CC3, -8.6, -7.6, 18, 4.7, 1.1); box(0xB9ACDD, -8.6, -7.6, 18, 1.2, 0.5)
                }
            }
            box(cloth, -13.4, -7.8, 3, 7.1, 1.2)
        }
        if asleep { float(["z", "Z", "z"], 0xDCE6FF, 3, -13, t * 0.6) }
    }

    // ---------- Koerper ----------

    private func body(_ bob: Double, _ armL: Double, _ armR: Double, _ lift: [Double]?) {
        // Erst alle Konturen, dann alle Flaechen: ergibt einen gemeinsamen Umriss ohne innere Kanten.
        for pass in 0..<2 {
            for (i, up) in (lift ?? []).enumerated() {
                push {
                    move(legX[i], -up)
                    part(pass, CGRect(x: 0, y: -3.6, width: 1, height: 3.6), 0.15)
                }
            }
            push {
                move(0, -bob)
                for side in [-1.0, 1] {
                    push {
                        scaleBy(side, 1)
                        let raise = side < 0 ? armL : armR
                        rotate(-raise, 6, -5)
                        part(pass, CGRect(x: 5, y: -6, width: 3 + reach(raise), height: 2), 0.3)
                    }
                }
                part(pass, CGRect(x: -6, y: -10, width: 12, height: 8), 0.45)
                if pass == 1 { rounded(0x40FFFFFF, -5.5, -9.75, 11, 0.5, 0.25) }
            }
        }
    }

    // Durchgang 0 malt die etwas groessere dunkle Kontur, Durchgang 1 die Flaeche darueber.
    private func part(_ pass: Int, _ rect: CGRect, _ r: Double) {
        if pass == 0 {
            g.addPath(roundedPath(rect.insetBy(dx: -0.25, dy: -0.25), r + 0.25))
            g.setFillColor(color(edge))
            g.fillPath()
        } else {
            push {
                g.addPath(roundedPath(rect, r))
                g.clip()
                g.drawLinearGradient(skin, start: CGPoint(x: 0, y: -10), end: .zero, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        }
    }

    private func inHand(_ bob: Double, _ raise: Double, _ item: () -> Void) {
        push {
            move(0, -bob)
            rotate(-raise, 6, -5)
            move(reach(raise), 0)
            item()
        }
    }

    private func face(_ eyes: Eyes, _ lx: Double, _ ly: Double) {
        for side in [-1.0, 1] {
            let x = side * 3.5 + lx * 0.6, y = -7 + ly * 0.45
            switch eyes {
            case .open:
                rounded(ink, x - 0.55, y - 1.05, 1.1, 2.1, 0.3)
                oval(white, x + 0.17, y - 0.6, 0.2, 0.24)
            case .closed: line(ink, 0.42, x - 0.75, y + 0.2, x + 0.75, y + 0.2)
            case .happy:
                line(ink, 0.42, x - 0.8, y + 0.4, x, y - 0.5)
                line(ink, 0.42, x, y - 0.5, x + 0.8, y + 0.4)
            case .cross:
                line(ink, 0.42, x - 0.7, y - 0.7, x + 0.7, y + 0.7)
                line(ink, 0.42, x - 0.7, y + 0.7, x + 0.7, y - 0.7)
            case .squeezed:   // > <
                line(ink, 0.42, x + side * 0.8, y - 0.8, x - side * 0.6, y)
                line(ink, 0.42, x - side * 0.6, y, x + side * 0.8, y + 0.8)
            }
        }
    }

    // ---------- Outfits ----------

    private func drawHat(_ hat: Hat) {
        switch hat {
        case .auto, .none: break
        case .santa: cap(0xD8343F, white)
        case .nightcap: cap(0x5B6FB5, 0xF2E6B8)
        case .helmet:
            path(0xF5C026, "M -5,-10 C -5,-15.6 5,-15.6 5,-10 Z")
            box(0xFFD658, -0.9, -14.9, 1.8, 4.6, 0.6)
            box(0xF5C026, -6.3, -10.7, 12.6, 1.1, 0.5)
        case .explorer:
            path(0xC9A36A, "M -4,-10.2 L -3.5,-13.4 Q 0,-14.9 3.5,-13.4 L 4,-10.2 Z")
            box(0x6B4A2B, -4, -11.6, 8, 1.1, 0.1)
            oval(0xC9A36A, 0, -10.2, 8, 0.75, stroke: 0.22)
        case .scholar:
            box(0x2F3A56, -3.7, -12.2, 7.4, 2.4, 0.2)
            path(0x3D4B70, "M 0,-14.6 L 7,-12.6 L 0,-10.8 L -7,-12.6 Z")
            line(0xF2C14E, 0.3, 0, -12.7, 5.4, -12.3)
            line(0xF2C14E, 0.3, 5.4, -12.3, 5.4, -9.8)
            oval(0xF2C14E, 5.4, -9.6, 0.4, 0.6)
        case .party:
            path(0x4AA3DF, "M -3,-9.9 L 0,-15.4 L 3,-9.9 Z")
            line(0xF2C14E, 0.6, -2, -11.4, 1.4, -12.6)
            line(0xF78DA7, 0.6, -1, -13.4, 2.4, -10.9)
            oval(0xF2C14E, 0, -15.5, 0.8, 0.8, stroke: 0.22)
        case .wizard:
            path(0x5A4AA8, "M -4,-10.2 L -0.6,-14 L 2.4,-16.4 L 2,-13.6 L 4,-10.2 Z")
            oval(0x5A4AA8, 0, -10.2, 7, 0.8, stroke: 0.22)
            text("\u{2605}", 0xF2C14E, 0.4, -12.2, 2, 1)
        case .crown:
            path(0xF2C14E, "M -4,-9.9 L -4.5,-13.6 L -2,-11.9 L 0,-14.3 L 2,-11.9 L 4.5,-13.6 L 4,-9.9 Z")
            oval(0xE4572E, 0, -11.1, 0.55, 0.55)
            oval(0x4AA3DF, -2.5, -10.9, 0.4, 0.4)
            oval(0x4AA3DF, 2.5, -10.9, 0.4, 0.4)
        case .headphones:
            let band = shape("M -6.5,-7 C -6.8,-12.8 6.8,-12.8 6.5,-7")
            stroke(band, ink, 1.1)
            stroke(band, 0x5B6472, 0.65)
            box(0x3BB3A6, -7.6, -8.9, 1.9, 3.6, 0.7); box(0x3BB3A6, 5.7, -8.9, 1.9, 3.6, 0.7)
        }
    }

    private func cap(_ fabric: UInt32, _ trim: UInt32) {
        path(fabric, "M -4.4,-10.6 C -3.4,-14.4 0,-16.2 3,-15 C 5.2,-14.2 6.6,-12.6 6.9,-10.8 C 5.8,-11.8 5.2,-11.8 4.4,-10.6 Z")
        box(trim, -5.3, -11.2, 10.6, 1.7, 0.8)
        oval(trim, 7.1, -10.4, 1, 1, stroke: 0.22)
    }

    private func glasses() {
        for x in [-5.4, 1.6] {
            let lens = roundedPath(CGRect(x: x, y: -8.7, width: 3.8, height: 3.4), 1.2)
            fill(lens, 0x38FFFFFF)
            stroke(lens, ink, 0.32)
        }
        line(ink, 0.32, -1.6, -7.3, 1.6, -7.3)
    }

    private func shades() {
        path(0x1C1C22, "M -5.8,-8.6 L 5.8,-8.6 L 5.4,-6.2 L 2,-6 L 1,-7.8 L -1,-7.8 L -2,-6 L -5.4,-6.2 Z")
        line(0x8FA3C0, 0.25, -4.8, -8, -3.6, -6.9)
        line(0x8FA3C0, 0.25, 2.6, -8, 3.8, -6.9)
    }

    // ---------- Requisiten ----------

    private func hammer() {
        box(0xA9713F, 7, -10, 0.9, 6.2, 0.2)
        box(0x8B95A1, 5.4, -11.6, 4.1, 2.1, 0.3)
    }

    private func mug() {
        oval(nil, 9.9, -5.6, 0.8, 0.8, stroke: 0.75)
        oval(nil, 9.9, -5.6, 0.8, 0.8, stroke: 0.35, strokeColor: white)
        box(white, 7.2, -7, 2.6, 2.8, 0.4)
        box(0x6B4226, 7.5, -7, 2, 0.6, 0.2)
    }

    private func drink() {
        line(0xE4572E, 0.35, 8.6, -5, 9.8, -9)
        path(0xF6A93B, "M 7.2,-7.4 L 9.8,-7.4 L 9.4,-4 L 7.6,-4 Z")
    }

    private func sofa() {
        box(0x5A3E2B, -11.6, -1, 1.3, 1, 0.2); box(0x5A3E2B, 10.3, -1, 1.3, 1, 0.2)
        box(cloth, -12, -11.6, 24, 9.5, 1.5)
        line(0x35595F, 0.25, 0, -11.2, 0, -5.5)
        box(cloth, -12, -3.6, 24, 2.9, 0.5)
        box(0x679CA3, -11, -5.4, 22, 2.4, 0.8)
        box(cloth, 10.4, -7.8, 3, 7.1, 1.2)
    }

    private func laptop() {
        box(0xC4CAD4, -5.6, -5.5, 11.2, 4.8, 0.5)
        for i in 0..<4 {
            let a = Double(i) * .pi / 4, x = cos(a) * 0.95, y = sin(a) * 0.95
            line(0xD97757, 0.36, -x, -3.1 - y, x, -3.1 + y)
        }
        box(0x99A2AF, -6.9, -0.95, 13.8, 0.95, 0.35)
    }

    private func book(_ t: Double) {
        path(0xFFFBEF, "M -5.2,-6 L 0,-5.2 L 5.2,-6 L 5.2,-2 L 0,-1.2 L -5.2,-2 Z")
        let flip = min(1, t.truncatingRemainder(dividingBy: 3) / 0.7) * .pi
        if flip < .pi {
            let x = 5 * cos(flip), y = -5.6 - 1.5 * sin(flip)
            path(0xF1E9D2, String(format: "M 0,-5.2 L %.1f,%.1f L %.1f,-3 L 0,-1.4 Z", x, y, x))
        }
        path(0xA8433A, "M -5.8,-5 L 0,-4.2 L 0,-0.3 L -5.8,-1.1 Z")
        path(0xA8433A, "M 5.8,-5 L 0,-4.2 L 0,-0.3 L 5.8,-1.1 Z")
        line(0xF2C14E, 0.3, 1.6, -3.3, 4.4, -3.7)
    }

    private func globe(_ x: Double, _ y: Double, _ t: Double) {
        oval(0x4AA3DF, x, y, 2.9, 2.9)
        push {
            g.addEllipse(in: CGRect(x: x - 2.9, y: y - 2.9, width: 5.8, height: 5.8))
            g.clip()
            for i in 0..<3 {
                let k = Double(i)
                let off = (t * 2 + k * 3.4).truncatingRemainder(dividingBy: 10.2) - 5.1
                oval(0x5DBB7B, x + off, y - 0.9 + k * 0.9, 1.5, 1.1)
                oval(0x5DBB7B, x + off + 0.8, y + 0.2 + k * 0.5, 0.8, 1)
            }
            oval(0x40FFFFFF, x - 1, y - 1.2, 1, 0.8)
        }
        oval(nil, x, y, 2.9, 2.9, stroke: 0.24)
    }

    private func block(_ hit: Double) {
        box(0x8B95A1, 9.9, -3.2, 3.8, 3.2, 0.3); box(0xAEB7C2, 9.9, -3.2, 3.8, 0.8, 0.3)
        let s = (hit - 0.74) / 0.24
        if s < 0 || s > 1 { return }
        for i in 0..<5 {
            let a = -Double.pi * (0.15 + 0.175 * Double(i)), r = 0.8 + 2 * s
            line(0xF5C026, 0.35, 11.8 + cos(a) * r, -3.8 + sin(a) * r, 11.8 + cos(a) * (r + 0.9), -3.8 + sin(a) * (r + 0.9))
        }
    }

    // ---------- Werkzeuge des Nutzers ----------

    // Der Riemen wird zwischen drei Haltungen ueberblendet: haengen, ausholen, treffen.
    private func whip(_ p: Pose) {
        let age = p.toolAge, busy = age < Self.whipTime
        let side = busy ? p.toolSide : p.toolX < 0 ? -1.0 : 1
        let back = busy ? smooth(age / 0.12) * (1 - smooth((age - 0.13) / 0.07)) : 0
        let strike = busy ? smooth((age - 0.13) / 0.07) * (1 - smooth((age - 0.3) / 0.3)) : 0
        let rest = 1 - back - strike
        func mix(_ a: Double, _ b: Double, _ c: Double) -> Double { a * rest + b * back + c * strike }

        push {
            scaleBy(side, 1)   // ab hier zeigt +x immer von der Figur weg
            let hx = mix(min(10.5, p.toolX * side), 11.5, 11), hy = mix(max(-18, min(-6, p.toolY)), -11, -9)
            let angle = mix(15, 35, -60) * .pi / 180
            let tx = hx + 3.4 * sin(angle), ty = hy - 3.4 * cos(angle)
            let sway = 0.5 * sin(p.t * 3)
            let lash = CGMutablePath()
            lash.move(to: CGPoint(x: tx, y: ty))
            lash.addCurve(to: CGPoint(x: mix(tx + 0.6 + sway, 4, -3.5), y: mix(ty + 7.5, -22.5, -5)),
                          control1: CGPoint(x: mix(tx + 2.4, 14.5, 6), y: mix(ty - 2.4, -19, -13.5)),
                          control2: CGPoint(x: mix(tx + 3.6 - sway, 10, 1), y: mix(ty + 5, -24, -10)))
            stroke(lash, ink, 0.85)
            stroke(lash, 0x8A5A33, 0.45)
            line(ink, 1.5, hx, hy, tx, ty)
            line(0x6B4226, 1.05, hx, hy, tx, ty)
            line(0xF2C14E, 1.05, tx, ty, tx, ty)
        }
    }

    private func hand(_ p: Pose) {
        push {
            if p.toolAge < Self.petTime {
                move(5 * sin(p.toolAge * 7), -12.6 - 0.5 * cos(p.toolAge * 14))
                rotate(14 * cos(p.toolAge * 7))
            } else {
                move(p.toolX, max(-19, p.toolY))
            }
            box(0x4AA3DF, -2, -4.4, 4, 1.8, 0.6)
            // Erst alle Konturen, dann alle Flaechen, damit die Hand ein Stueck ist.
            for pass in 0..<2 {
                func finger(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
                    line(pass == 0 ? ink : white, pass == 0 ? 1.55 : 1.1, x1, y1, x2, y2)
                }
                finger(-2, -0.8, -3.5, 0.6)
                for i in 0..<4 { let x = -1.65 + Double(i) * 1.1; finger(x, 0, x * 1.15, i == 1 || i == 2 ? 2.5 : 2) }
                let grow = pass == 0 ? 0.22 : 0
                rounded(pass == 0 ? ink : white, -2.2 - grow, -2.8 - grow, 4.4 + 2 * grow, 3.4 + 2 * grow, 1)
            }
        }
    }

    private func welt(_ side: Double, _ strength: Double) {
        if strength <= 0 { return }
        let c = UInt32(200 * min(1, strength)) << 24 | 0xB3202A
        line(c, 0.55, side * 4.6, -4.7, -side * 1.6, -3.1)
    }

    private func impact(_ side: Double, _ age: Double) {
        let s = age / 0.3
        if s > 1 { return }
        for i in 0..<8 {
            let a = Double(i) * .pi / 4 + 0.3, r = 1 + 2.6 * s
            line(0xF5C026, 0.5, side * 2 + cos(a) * r, -5 + sin(a) * r, side * 2 + cos(a) * (r + 1.5), -5 + sin(a) * (r + 1.5))
        }
    }

    private func tears(_ age: Double) {
        for i in 0..<6 {
            let s = age * 1.5 - Double(i / 2) * 0.35
            if s < 0 || s > 1 { continue }
            let side = i % 2 == 0 ? -1.0 : 1
            oval(0x7CC4F0, side * (4.6 + 6 * s), -7.5 - 5 * s + 11 * s * s, 0.45, 0.6, stroke: 0.18)
        }
    }

    // ---------- Effekte ----------

    private func steam(_ x: Double, _ y: Double, _ t: Double) {
        for i in 0..<3 {
            let s = (t * 0.45 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let fade = UInt32(1 + 10 * sin(s * .pi)) * 16
            oval(fade << 24 | 0xE8ECF2, x + 0.6 * sin(s * 7 + Double(i)), y - s * 5, 0.4 + 0.5 * s, 0.4 + 0.5 * s)
        }
    }

    private func float(_ glyphs: [String], _ c: UInt32, _ x: Double, _ y: Double, _ t: Double) {
        for i in 0..<3 {
            let s = (t * 0.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            text(glyphs[i % glyphs.count], c, x + 1.4 * sin(s * 5 + Double(i)), y - s * 8, 2 + 0.9 * s, sin(s * .pi))
        }
    }

    private func stars(_ t: Double) {
        for i in 0..<4 {
            let a = t * 4 + Double(i) * .pi / 2
            text("\u{2605}", 0xF5C026, 6 * cos(a), -12.5 + 1.3 * sin(a), 2.2 + 0.5 * sin(a), 1)
        }
    }

    private func confetti(_ since: Double) {
        let age = since.truncatingRemainder(dividingBy: 2.7)
        func rand(_ i: Int) -> Double { let s = sin(Double(i) * 12.9898 + 4.1) * 43758.5453; return s - floor(s) }
        for i in 0..<28 {
            let a = (rand(i) - 0.5) * 2.2, v = 13 + 12 * rand(i + 50)
            let fade = UInt32(1 + 15 * (1 - age / 2.7)) * 16 - 1
            push {
                move(sin(a) * v * age * 0.65, -9 - cos(a) * v * age + 13 * age * age)
                rotate(age * 400 * (rand(i + 90) - 0.5) + Double(i) * 40)
                g.setFillColor(color(fade << 24 | partyColors[i % partyColors.count]))
                g.fill(CGRect(x: -0.45, y: -0.28, width: 0.9, height: 0.56))
            }
        }
    }

    private func bubble(_ s: String, _ hat: Hat) {
        let w = Double(glyphPath(s).boundingBoxOfPath.width) * 0.026 + 2.4
        push {
            move(0, hat == .none ? 4.6 : -0.9)
            path(white, "M -0.9,-18.2 L 0,-16.7 L 0.9,-18.2 Z")
            box(white, -w / 2, -21.9, w, 4, 1.4)
            g.setFillColor(color(white))
            g.fill(CGRect(x: -0.75, y: -18.3, width: 1.5, height: 0.45))
            move(0, -19.9)
            scaleBy(0.026, 0.026)
            fill(glyphPath(s), ink)
        }
    }

    private func thinkBubble(_ t: Double) {
        oval(white, 5.6, -12.2, 0.5, 0.5, stroke: 0.22)
        oval(white, 6.6, -14.1, 0.8, 0.8, stroke: 0.22)
        box(white, 3.4, -20.6, 9.4, 5, 2.4)
        for i in 0..<3 {
            let k = Double(i)
            oval(0x6B7280, 5.7 + k * 2.4, -18.1 - max(0, sin(t * 5 - k * 0.9)) * 0.9, 0.65, 0.65)
        }
    }

    // ---------- Werkzeug ----------

    // Ein gehobener Arm streckt sich, sonst verschwaende er vor dem breiten Koerper.
    private func reach(_ raise: Double) -> Double { max(0, raise) / 60 * 1.9 }
    private func smooth(_ s: Double) -> Double { let v = max(0, min(1, s)); return v * v * (3 - 2 * v) }

    private func push(_ body: () -> Void) { g.saveGState(); body(); g.restoreGState() }
    private func move(_ x: Double, _ y: Double) { g.translateBy(x: x, y: y) }
    private func scaleBy(_ x: Double, _ y: Double) { g.scaleBy(x: x, y: y) }
    private func rotate(_ degrees: Double, _ cx: Double = 0, _ cy: Double = 0) {
        move(cx, cy); g.rotate(by: degrees * .pi / 180); move(-cx, -cy)
    }

    private func fill(_ p: CGPath, _ c: UInt32) { g.addPath(p); g.setFillColor(color(c)); g.fillPath() }
    private func stroke(_ p: CGPath, _ c: UInt32, _ width: Double) {
        g.addPath(p); g.setStrokeColor(color(c)); g.setLineWidth(width); g.strokePath()
    }

    private func roundedPath(_ r: CGRect, _ radius: Double) -> CGPath {
        // CoreGraphics bricht ab, wenn der Radius groesser als die halbe Seite ist.
        CGPath(roundedRect: r, cornerWidth: min(radius, r.width / 2), cornerHeight: min(radius, r.height / 2), transform: nil)
    }

    private func rounded(_ c: UInt32, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) {
        fill(roundedPath(CGRect(x: x, y: y, width: w, height: h), r), c)
    }

    private func box(_ c: UInt32, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) {
        let p = roundedPath(CGRect(x: x, y: y, width: w, height: h), r)
        fill(p, c)
        stroke(p, ink, 0.22)
    }

    private func oval(_ c: UInt32?, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, stroke width: Double = 0, strokeColor: UInt32 = ink) {
        let p = CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil)
        if let c { fill(p, c) }
        if width > 0 { stroke(p, strokeColor, width) }
    }

    private func line(_ c: UInt32, _ width: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        g.move(to: CGPoint(x: x1, y: y1))
        g.addLine(to: CGPoint(x: x2, y: y2))
        g.setStrokeColor(color(c)); g.setLineWidth(width); g.strokePath()
    }

    private func path(_ c: UInt32, _ data: String) {
        let p = shape(data)
        fill(p, c)
        stroke(p, ink, 0.22)
    }

    // Kleine Teilmenge der SVG-Pfadsprache: M, L, Q, C, Z mit absoluten Koordinaten.
    private func shape(_ data: String) -> CGPath {
        let p = CGMutablePath()
        let tokens = data.split(whereSeparator: { $0 == " " || $0 == "," })
        var i = 0
        func point() -> CGPoint { defer { i += 2 }; return CGPoint(x: Double(tokens[i])!, y: Double(tokens[i + 1])!) }
        while i < tokens.count {
            let command = tokens[i]; i += 1
            switch command {
            case "M": p.move(to: point())
            case "L": p.addLine(to: point())
            case "Q": let c = point(); p.addQuadCurve(to: point(), control: c)
            case "C": let a = point(), b = point(); p.addCurve(to: point(), control1: a, control2: b)
            default: p.closeSubpath()
            }
        }
        return p
    }

    private var glyphs: [String: CGPath] = [:]

    // Schriftzug mit 100 Einheiten Hoehe, um den Ursprung zentriert.
    private func glyphPath(_ s: String) -> CGPath {
        if let p = glyphs[s] { return p }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: NSFont.boldSystemFont(ofSize: 100)]))
        let all = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            // Jeder Lauf kann eine eigene Ersatzschrift haben (Sterne, Noten).
            let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
            let n = CTRunGetGlyphCount(run)
            var ids = [CGGlyph](repeating: 0, count: n)
            var positions = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &ids)
            CTRunGetPositions(run, CFRange(), &positions)
            for i in 0..<n {
                if let one = CTFontCreatePathForGlyph(font, ids[i], nil) {
                    all.addPath(one, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: positions[i].x, ty: -positions[i].y))
                }
            }
        }
        let box = all.boundingBoxOfPath
        var center = CGAffineTransform(translationX: -box.midX, y: -box.midY)
        let result = all.copy(using: &center)!
        glyphs[s] = result
        return result
    }

    // Heller Text mit dunklem Rand, damit er auf jedem Hintergrund lesbar bleibt.
    private func text(_ s: String, _ c: UInt32, _ x: Double, _ y: Double, _ size: Double, _ opacity: Double) {
        if opacity <= 0.02 { return }
        push {
            move(x, y)
            scaleBy(size / 100, size / 100)
            g.setAlpha(min(1, opacity))
            g.beginTransparencyLayer(auxiliaryInfo: nil)
            stroke(glyphPath(s), ink, 22)
            fill(glyphPath(s), c)
            g.endTransparencyLayer()
        }
    }
}
