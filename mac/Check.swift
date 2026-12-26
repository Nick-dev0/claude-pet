// Selbsttest wie Check.cs: prueft die Entscheidungslogik und zeichnet alle Posen und Outfits in ein Kontaktblatt.
import AppKit

@main
enum Check {
    static var bad = 0

    static func expect<T: Equatable>(_ what: String, _ want: T, _ got: T) {
        if want == got { return }
        bad += 1
        print("FEHLER \(what): erwartet \(want), ist \(got)")
    }

    static func main() {
        logic()
        screens()
        tools()
        sheet(CommandLine.arguments[1])
        print(bad == 0 ? "Selbsttest ok" : "\(bad) Fehler")
        exit(Int32(bad))
    }

    static func logic() {
        expect("unbekanntes Ereignis", nil, Brain.map("PreCompact", ""))

        var b = Brain()
        func send(_ event: String, _ tool: String, _ session: String, _ now: Double) {
            b.signal(Brain.map(event, tool)!, session: session, now: now)
        }
        func use(_ tool: String, _ session: String, _ now: Double) { send("PreToolUse", tool, session, now) }
        func at(_ what: String, _ want: Mode, _ now: Double) { expect(what, want, b.decide(now)) }

        send("UserPromptSubmit", "", "1", 10)
        at("nach Prompt", .think, 10)
        use("Edit", "1", 11)
        at("Outfit flackert nicht", .think, 11)
        at("Edit", .code, 12.1)

        use("Bash", "2", 15)
        at("zweite Sitzung", .build, 15)
        send("Stop", "", "2", 20)
        at("fertig winkt", .done, 20)
        use("Read", "1", 21)
        at("andere Sitzung unterbricht das Winken nicht", .done, 27.9)
        at("danach weiter arbeiten", .read, 28.1)

        use("AskUserQuestion", "1", 30)
        use("Bash", "3", 31)
        at("Rueckfrage hat Vorrang", .wait, 33)
        send("PostToolUse", "AskUserQuestion", "1", 34)
        send("Interrupt", "", "3", 35)
        at("beantwortet", .think, 36)

        send("Stop", "", "1", 40)
        at("fertig", .done, 40)
        at("danach Sofa", .couch, 49)
        b.wakeUp(50)
        at("angestupst steht auf", .idle, 50)

        b.force(.sleep, now: 60, seconds: 20)
        at("schlaeft", .sleep, 60)
        b.wakeUp(61)
        b.force(.ouch, now: 61, seconds: 1.9)
        at("Peitsche weckt auf", .ouch, 61)
        expect("danach nicht weiterschlafen", false, b.decide(63) == .sleep)

        b = Brain()
        use("Bash", "1", 0)
        _ = b.decide(0)
        expect("tote Sitzung verfaellt", false, b.decide(901) == .build)
    }

    static func screens() {
        let two = [CGRect(x: 0, y: 0, width: 1000, height: 800), CGRect(x: 1000, y: 200, width: 1000, height: 800)]
        expect("Hauptbildschirm", 0, nearestScreen(CGPoint(x: 500, y: 400), two))
        expect("zweiter Bildschirm", 1, nearestScreen(CGPoint(x: 1500, y: 900), two))
        expect("in der Luecke", 1, nearestScreen(CGPoint(x: 1100, y: 150), two))
        expect("kein Bildschirm", nil, nearestScreen(.zero, []))
    }

    // Zieht ein Werkzeug mit gleichmaessigem Tempo von x1 nach x2.
    static func swing(_ x1: Double, _ x2: Double, _ speed: Double, _ y: Double = -14, _ use: (CGPoint) -> Void) {
        let n = max(1, Int(abs(x2 - x1) / speed * 60))
        for i in 0...n { use(CGPoint(x: x1 + (x2 - x1) * Double(i) / Double(n), y: y)) }
    }

    static func tools() {
        let body = CGRect(x: -7, y: -17, width: 14, height: 17)
        func whip(_ x1: Double, _ x2: Double, _ speed: Double, _ y: Double = -14) -> Double? {
            var lash = Lash(CGPoint(x: x1, y: y)), hit: Double?
            swing(x1, x2, speed, y) { hit = hit ?? lash.move(to: $0, dt: 1 / 60, body: body) }
            for p in lash.points { expect("Riemen bleibt an der Hand", true, hypot(p.x - lash.grip.x, p.y - lash.grip.y) < Lash.reach) }
            return hit
        }
        expect("Hieb nach rechts", 1, whip(-40, 40, 250))
        expect("Hieb nach links", -1, whip(40, -40, 250))
        expect("langsam tut nicht weh", nil, whip(-40, 40, 30))
        expect("daneben", nil, whip(-40, 40, 250, -60))

        var rub = Rub(), petted = false
        swing(-30, 30, 60, -40) { petted = rub.move(to: $0, dt: 1 / 60, body: body) || petted }
        expect("Hand neben der Figur", false, petted)
        for i in 0..<4 { swing(i % 2 == 0 ? -5 : 5, i % 2 == 0 ? 5 : -5, 40) { petted = rub.move(to: $0, dt: 1 / 60, body: body) || petted } }
        expect("Reiben streichelt", true, petted)
        for _ in 0..<60 { petted = rub.move(to: CGPoint(x: 0, y: -14), dt: 1 / 60, body: body) }
        expect("Stillhalten hoert auf", false, petted)
    }

    static func sheet(_ file: String) {
        let cols = 7, w = Figure.cols * Figure.u, h = Figure.rows * Figure.u, zoom = 2.0
        let modes = Mode.allCases, hats = Array(Hat.allCases.dropFirst(2))
        let count = modes.count + hats.count, rows = (count + cols) / cols
        let pw = Int(w * Double(cols) * zoom), ph = Int(h * Double(rows) * zoom)
        let g = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        g.translateBy(x: 0, y: CGFloat(ph))
        g.scaleBy(x: zoom, y: -zoom)
        g.setFillColor(CGColor(gray: 0.96, alpha: 1))
        g.fill(CGRect(x: 0, y: 0, width: w * Double(cols), height: h * Double(rows)))
        g.setFillColor(CGColor(gray: 0.14, alpha: 1))
        g.fill(CGRect(x: w * 4, y: 0, width: w * 3, height: h * Double(rows)))

        let figure = Figure(0xD97757)
        for i in 0...count {
            var p = Pose()
            p.t = 1.45; p.since = 0.9
            if i < modes.count { p.mode = modes[i] }
            else if i < count { p.hat = hats[i - modes.count] }
            else { p.air = true; p.happyAge = 0.4 }
            if p.mode == .sleep { p.hat = .nightcap }
            if p.mode == .code { p.hat = .headphones }
            if p.mode == .build { p.hat = .helmet; p.t = 1.21 }
            if p.mode == .read { p.hat = .scholar }
            if p.mode == .web { p.hat = .explorer }
            if p.mode == .done { p.hat = .party }
            if p.mode == .ouch { p.hitAge = 0.1 }
            g.saveGState()
            g.translateBy(x: w * Double(i % cols), y: h * Double(i / cols))
            figure.draw(g, p)
            g.translateBy(x: w / 2 + 12, y: h - 92)
            if p.mode == .ouch {
                var lash = Lash(CGPoint(x: 60, y: 0))
                swing(60, 0, 250, 0) { _ = lash.move(to: $0, dt: 1 / 60, body: .zero) }
                figure.drawWhip(g, lash)
            }
            if p.mode == .petted { figure.drawHand(g) }
            g.restoreGState()
        }
        let png = NSBitmapImageRep(cgImage: g.makeImage()!).representation(using: .png, properties: [:])!
        do { try png.write(to: URL(fileURLWithPath: file)) } catch { bad += 1; print("FEHLER Kontaktblatt: \(error)") }
    }
}
