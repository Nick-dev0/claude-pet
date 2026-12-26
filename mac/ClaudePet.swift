// Portierung von ClaudePet.cs fuer macOS: immer im Vordergrund, reagiert ueber Hooks auf Claude Code.
// Bauen, pruefen und neu starten: build.sh
import AppKit

private let bundleID = "dev.claudepet.mac"
private let message = Notification.Name("ClaudePet.Meldung")

@main
enum Program {
    static func main() {
        if CommandLine.arguments.dropFirst().first == "hook" { hook(); return }
        // Nur eine Figur, auch wenn die Programmdatei direkt gestartet wird.
        if NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains(where: { $0 != .current }) { return }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let pet = Pet()
        app.delegate = pet
        app.run()
    }

    // Liest nur Ereignis, Werkzeugname und Sitzungs-ID und reicht sie an die Figur weiter. Nichts wird gespeichert.
    // Gibt nichts aus und endet immer erfolgreich, damit Claude Code nie gestoert wird.
    static func hook() {
        let data = FileHandle.standardInput.readDataToEndOfFile()
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let event = json["hook_event_name"] as? String,
              Brain.map(event, json["tool_name"] as? String ?? "") != nil else { return }

        func running() -> Bool {
            NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains { $0.isFinishedLaunching }
        }
        if !running() {
            guard event == "SessionStart" || event == "UserPromptSubmit" else { return }
            // Ueber "open" gestartet gehoert die Figur nicht zu Claude Code und ueberlebt dessen Ende.
            let open = Process()
            open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            open.arguments = ["-g", "-b", bundleID]
            try? open.run()
            open.waitUntilExit()
            for _ in 0..<50 where !running() { RunLoop.current.run(until: Date() + 0.1) }
        }
        DistributedNotificationCenter.default().postNotificationName(message, object: nil, userInfo: [
            "event": event, "tool": json["tool_name"] as? String ?? "", "session": json["session_id"] as? String ?? "",
        ], deliverImmediately: true)
    }
}

private final class PetView: NSView {
    weak var pet: Pet?
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) { pet?.draw() }
    override func mouseDown(with event: NSEvent) { event.modifierFlags.contains(.control) ? pet?.showMenu(event) : pet?.grab() }
    override func mouseDragged(with event: NSEvent) { pet?.drag() }
    override func mouseUp(with event: NSEvent) { pet?.release() }
    override func rightMouseDown(with event: NSEvent) { pet?.showMenu(event) }
}

private final class ToolView: NSView {
    weak var pet: Pet?
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) { pet?.drawTool() }
}

private final class Pet: NSObject, NSApplicationDelegate {
    static let hatNames = ["Automatisch (passend zur Tätigkeit)", "Ohne", "Weihnachtsmütze", "Schlafmütze", "Bauhelm", "Entdeckerhut", "Doktorhut", "Partyhut", "Zauberhut", "Krone", "Kopfhörer"]
    static let colorNames = ["Claude-Orange", "Himmelblau", "Mint", "Lila", "Rosa", "Graphit"]
    static let colors: [UInt32] = [0xD97757, 0x5B9BD5, 0x55B58F, 0x9A7BC8, 0xE58AA5, 0x7A808C]
    static let sizeNames = ["Klein", "Normal", "Groß", "Riesig"]
    static let sizes = [0.7, 1, 1.5, 2]
    static let toolNames = ["Nichts", "Peitsche"]
    static let actNames = ["Aufs Sofa legen", "Schlafen", "Kaffee trinken", "Tanzen", "Herumlaufen", "Winken und feiern", "Am Laptop tippen", "Hämmern", "Lesen", "Im Web suchen", "Nachdenken"]
    static let acts: [Mode] = [.couch, .sleep, .coffee, .dance, .walk, .done, .code, .build, .read, .web, .think]

    var brain = Brain()
    var pose = Pose()
    let figure: Figure
    var panel: NSPanel!
    var view: PetView!
    var toolPanel: NSPanel!   // folgt der Maus ueber alle Bildschirme und laesst Klicks durch
    var tool = Tool.none
    var lash: Lash?
    var rub = Rub()
    var timer: Timer?
    var hat: Hat
    var colorIndex: Int
    var sizeIndex: Int
    // Position der linken oberen Ecke, y nach unten ab Oberkante des Hauptbildschirms.
    var x = 0.0, y = 0.0, vy = 0.0, last = 0.0, popAt = 0.0, happyAt = -9.0, hitAt = -99.0, movedAt = -9.0, fromX = 0.0, fromY = 0.0
    var grabbedAt = NSPoint.zero, lastMouse = NSPoint.zero
    var dragging = false
    var mode = Mode.idle
    let started = ProcessInfo.processInfo.systemUptime
    var zoom: Double { Self.sizes[sizeIndex] }
    var width: Double { Figure.cols * Figure.u * zoom }
    var height: Double { Figure.rows * Figure.u * zoom }

    var now: Double { ProcessInfo.processInfo.systemUptime - started }
    var screenHeight: Double { Double(NSScreen.screens.first?.frame.height ?? 0) }
    var area: (left: Double, right: Double, bottom: Double) {
        let screens = NSScreen.screens
        let middle = CGPoint(x: x + width / 2, y: screenHeight - y - height / 2)
        let f = nearestScreen(middle, screens.map(\.frame)).map { screens[$0].visibleFrame } ?? .zero
        return (f.minX, f.maxX, screenHeight - f.minY)
    }

    override init() {
        let saved = UserDefaults.standard
        hat = Hat(rawValue: saved.integer(forKey: "hat")) ?? .auto
        let c = saved.integer(forKey: "color")
        colorIndex = Self.colors.indices.contains(c) ? c : 0
        figure = Figure(Self.colors[colorIndex])
        let size = saved.object(forKey: "size") as? Int ?? 1
        sizeIndex = Self.sizes.indices.contains(size) ? size : 1
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        x = area.right - width * 1.3
        y = area.bottom - height

        view = PetView()
        view.pet = self
        panel = makePanel(view)
        panel.setContentSize(NSSize(width: width, height: height))
        let toolView = ToolView()
        toolView.pet = self
        toolPanel = makePanel(toolView)
        toolPanel.ignoresMouseEvents = true
        // Meldet nur Klicks ausserhalb der Figur; die auf ihr kommen ueber grab().
        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [unowned self] _ in hold(.none) }
        place()
        panel.orderFrontRegardless()

        DistributedNotificationCenter.default().addObserver(self, selector: #selector(receive), name: message, object: nil,
                                                            suspensionBehavior: .deliverImmediately)
        brain.force(.hello, now: now, seconds: 4)
        schedule(0.03)
    }

    func makePanel(_ content: NSView) -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = content
        return panel
    }

    @objc func receive(_ note: Notification) {
        guard let info = note.userInfo as? [String: String],
              let signal = Brain.map(info["event"] ?? "", info["tool"] ?? "") else { return }
        if signal == .start || signal == .mode(.done) { popAt = now }
        brain.signal(signal, session: info["session"] ?? "", now: now)
    }

    func schedule(_ interval: Double) {
        if timer?.timeInterval == interval { return }
        timer?.invalidate()
        let next = Timer(timeInterval: interval, repeats: true) { [unowned self] _ in step() }
        RunLoop.main.add(next, forMode: .common)   // laeuft auch bei offenem Menue weiter
        timer = next
    }

    func place() {
        panel.setFrameOrigin(NSPoint(x: x.rounded(), y: (screenHeight - y - height).rounded()))
    }

    // Eigenes Ziehen statt Fensterverschieben durch das System: so bleibt Fallen moeglich und der Fokus unberuehrt.
    func grab() {
        hold(.none)
        grabbedAt = NSEvent.mouseLocation
        fromX = x; fromY = y
        dragging = true
    }

    func drag() {
        guard dragging else { return }
        let p = NSEvent.mouseLocation
        x = fromX + p.x - grabbedAt.x
        y = fromY - (p.y - grabbedAt.y)
        place()
    }

    func release() {
        guard dragging else { return }
        dragging = false
        brain.wakeUp(now)
        if abs(x - fromX) + abs(y - fromY) < 3 { happyAt = now; vy = -480 }   // angestupst
    }

    // Schwingen und Streicheln wirken allein durch die Mausbewegung, ohne Klick. Liefert, ob die Maus gerade zu tun hat.
    func useMouse(_ m: NSPoint, _ now: Double, _ dt: Double) -> Bool {
        let k = Figure.u * zoom
        let hand = CGPoint(x: m.x / k, y: (screenHeight - m.y) / k)
        let body = CGRect(x: (x + width / 2) / k - 7, y: y / k + Figure.ground - 17, width: 14, height: 17)
        if dragging { rub = Rub() }

        guard tool == .whip else {
            if !dragging && rub.move(to: hand, dt: dt, body: body) {
                brain.wakeUp(now)
                brain.force(.petted, now: now, seconds: 0.7)
            }
            return body.contains(hand)
        }

        let half = (Lash.reach + 1) * k
        toolPanel.setFrame(NSRect(x: m.x - half, y: m.y - half, width: 2 * half, height: 2 * half), display: false)
        toolPanel.contentView?.needsDisplay = true
        var whip = lash ?? Lash(hand)
        let hit = whip.move(to: hand, dt: dt, body: body)
        lash = whip
        if let hit, !dragging, now - hitAt > 0.3 {
            hitAt = now
            pose.hitSide = -hit
            brain.wakeUp(now)
            brain.force(.ouch, now: now, seconds: 1.7)
        }
        return whip.moving
    }

    func step() {
        let now = now, dt = min(0.1, now - last)
        last = now

        let before = mode
        mode = brain.decide(now)
        if mode == .walk && before != .walk { pose.dir = Bool.random() ? 1 : -1 }
        // Ruhige Posen kommen mit weniger Bildern aus, das spart Strom.
        let lively = dragging || vy != 0 || now - max(brain.since, popAt, happyAt) < 1.5
        let m = NSEvent.mouseLocation
        if m != lastMouse { movedAt = now; lastMouse = m }
        let busy = useMouse(m, now, dt)
        var frame = lively || busy ? 0.03 : frameTime(mode)
        if tool == .whip { frame = busy || now - movedAt < 0.5 ? 1 / 60 : min(frame, 0.05) }
        schedule(frame)

        if dragging { pose.air = true } else { fall(now, dt) }

        let aimX = (m.x - x - width / 2) / 250, aimY = (screenHeight - m.y - y - height * 0.7) / 250
        pose.lookX += (max(-1, min(1, aimX)) - pose.lookX) * min(1, dt * 8)
        pose.lookY += (max(-1, min(1, aimY)) - pose.lookY) * min(1, dt * 8)

        pose.mode = mode
        pose.t = now
        pose.since = now - brain.since
        pose.hitAge = now - hitAt
        pose.squash *= exp(-dt * 9)
        pose.scale = max(0.01, Figure.back((now - popAt) / 0.5))
        pose.happyAge = now - happyAt < 1.4 ? now - happyAt : -1
        pose.hat = hat == .auto ? autoHat(mode) : hat
        view.needsDisplay = true
    }

    func fall(_ now: Double, _ dt: Double) {
        let area = area
        let floor = area.bottom - height, low = area.left - 3 * Figure.u * zoom, high = area.right - width + 3 * Figure.u * zoom

        if vy < 0 || y < floor - 0.5 {
            vy += 2600 * dt
            y += vy * dt
            if y >= floor {
                pose.squash = min(1, vy / 1000)
                if vy > 1250 { brain.force(.dizzy, now: now, seconds: 3) }
                vy = 0
            }
        }
        if y >= floor { y = floor }
        pose.air = y < floor - 0.5

        if mode == .walk && !pose.air { x += pose.dir * 45 * dt }
        if x <= low { x = low; pose.dir = 1 }
        if x >= high { x = high; pose.dir = -1 }
        place()
    }

    func frameTime(_ m: Mode) -> Double {
        switch m {
        case .couch, .sleep: return 0.105
        case .code, .build, .wait: return 0.045
        case .idle, .coffee, .think, .read, .web: return 0.06
        default: return 0.03
        }
    }

    func autoHat(_ m: Mode) -> Hat {
        switch m {
        case .sleep: return .nightcap
        case .code: return .headphones
        case .build: return .helmet
        case .read: return .scholar
        case .web: return .explorer
        case .think: return .wizard
        case .done: return .party
        default: return Calendar.current.component(.month, from: Date()) == 12 ? .santa : .none
        }
    }

    func draw() {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.scaleBy(x: zoom, y: zoom)
        figure.draw(context, pose)
    }

    func drawTool() {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.translateBy(x: toolPanel.frame.width / 2, y: toolPanel.frame.height / 2)
        context.scaleBy(x: zoom, y: zoom)
        if let lash { figure.drawWhip(context, lash) }
    }

    // ---------- Menue ----------

    func showMenu(_ event: NSEvent) {
        let menu = NSMenu()
        func submenu(_ title: String, _ names: [String], _ current: Int, _ action: Selector) {
            let sub = NSMenu()
            for (i, name) in names.enumerated() {
                let item = sub.addItem(withTitle: name, action: action, keyEquivalent: "")
                item.target = self
                item.tag = i
                item.state = i == current ? .on : .off
            }
            menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = sub
        }
        submenu("Outfit", Self.hatNames, hat.rawValue, #selector(pickHat))
        submenu("Farbe", Self.colorNames, colorIndex, #selector(pickColor))
        submenu("Größe", Self.sizeNames, sizeIndex, #selector(pickSize))
        submenu("Werkzeug", Self.toolNames, tool.rawValue, #selector(pickTool))
        submenu("Mach mal …", Self.actNames, -1, #selector(pickAct))
        menu.addItem(.separator())
        menu.addItem(withTitle: "Beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "").target = NSApp
        NSMenu.popUpContextMenu(menu, with: event, for: view)
    }

    @objc func pickHat(_ item: NSMenuItem) {
        hat = Hat(rawValue: item.tag) ?? .auto
        UserDefaults.standard.set(item.tag, forKey: "hat")
    }

    @objc func pickColor(_ item: NSMenuItem) {
        colorIndex = item.tag
        figure.setColor(Self.colors[item.tag])
        UserDefaults.standard.set(item.tag, forKey: "color")
    }

    @objc func pickSize(_ item: NSMenuItem) {
        // Die Fuesse bleiben, wo sie sind: unten und waagerecht mittig.
        let middle = x + width / 2, bottom = y + height
        sizeIndex = item.tag
        lash = nil   // rechnet in Figur-Pixeln, die jetzt anders gross sind
        x = middle - width / 2
        y = bottom - height
        panel.setContentSize(NSSize(width: width, height: height))
        place()
        UserDefaults.standard.set(item.tag, forKey: "size")
    }

    @objc func pickTool(_ item: NSMenuItem) { hold(Tool(rawValue: item.tag) ?? .none) }

    func hold(_ t: Tool) {
        tool = t
        lash = nil
        rub = Rub()
        if tool == .none { toolPanel.orderOut(nil) } else { toolPanel.orderFrontRegardless() }
    }

    @objc func pickAct(_ item: NSMenuItem) {
        popAt = now
        brain.force(Self.acts[item.tag], now: now, seconds: 20)
    }
}
