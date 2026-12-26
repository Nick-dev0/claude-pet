// Portierung von Brain.cs: Meldungen von Claude Code zuerst, sonst freie Beschaeftigung.
import Foundation
import CoreGraphics

enum Signal: Equatable {
    case start, end
    case mode(Mode)
}

struct Brain {
    static let minShow = 2.0   // so lange bleibt ein Arbeits-Outfit mindestens an

    private var sessions: [String: (mode: Mode, at: Double)] = [:]
    private var free = Mode.idle, forced = Mode.idle
    private var freeUntil = 0.0, forcedUntil = 0.0, doneUntil = 0.0
    private var doneSession = ""
    private(set) var shown = Mode.idle
    private(set) var since = 0.0

    // Uebersetzt ein Hook-Ereignis; nil = unbekannt.
    static func map(_ event: String, _ tool: String) -> Signal? {
        switch event {
        case "SessionStart": return .start
        case "UserPromptSubmit", "PostToolUse": return .mode(.think)
        case "PermissionRequest": return .mode(.wait)
        case "Stop": return .mode(.done)
        case "StopFailure", "Interrupt", "SessionEnd": return .end
        case "PreToolUse": break
        default: return nil
        }
        switch tool {
        case "Edit", "Write", "NotebookEdit": return .mode(.code)
        case "Bash", "PowerShell": return .mode(.build)
        case "Read", "Grep", "Glob", "Skill": return .mode(.read)
        case "WebSearch", "WebFetch": return .mode(.web)
        case "AskUserQuestion", "ExitPlanMode": return .mode(.wait)
        default: return .mode(tool.contains("preview_") || tool.contains("rowser") ? .web : .think)
        }
    }

    mutating func signal(_ s: Signal, session: String, now: Double) {
        switch s {
        case .start: force(.hello, now: now, seconds: 3)
        case .end: sessions[session] = nil
        case .mode(.done):
            sessions[session] = nil
            doneSession = session; doneUntil = now + 8
            free = .couch; freeUntil = doneUntil + 60   // nach getaner Arbeit erst mal aufs Sofa
        case .mode(let m):
            if session == doneSession { doneUntil = 0 }
            sessions[session] = (m, now)
        }
    }

    mutating func force(_ m: Mode, now: Double, seconds: Double) { forced = m; forcedUntil = now + seconds }

    // Beim Hochheben oder Anstupsen steht die Figur vom Sofa auf.
    mutating func wakeUp(_ now: Double) {
        if forced == .couch || forced == .sleep { forcedUntil = 0 }
        if free == .couch || free == .sleep { free = .idle; freeUntil = now + 6 }
    }

    mutating func decide(_ now: Double) -> Mode {
        let want = want(now)
        let hold = Self.working(want) && Self.working(shown) && now - since < Self.minShow
        if want != shown && !hold { shown = want; since = now }
        return shown
    }

    private static func working(_ m: Mode) -> Bool { [.think, .code, .build, .read, .web].contains(m) }

    private mutating func want(_ now: Double) -> Mode {
        if now < forcedUntil { return forced }
        if now < doneUntil { return .done }

        // Abgebrochene Sitzungen melden sich evtl. nie ab und verfallen deshalb.
        sessions = sessions.filter { now - $0.value.at <= ($0.value.mode == .wait ? 3600 : 900) }
        if sessions.values.contains(where: { $0.mode == .wait }) { return .wait }
        if let latest = sessions.values.max(by: { $0.at < $1.at }) { return latest.mode }

        if now >= freeUntil { pickFree(now) }
        return free
    }

    private mutating func pickFree(_ now: Double) {
        let r = Double.random(in: 0..<1)
        let len: Int
        if free == .couch && r < 0.6 { free = .sleep; len = .random(in: 60..<150) }
        else if r < 0.28 { free = .walk; len = .random(in: 6..<15) }
        else if r < 0.42 { free = .idle; len = .random(in: 4..<10) }
        else if r < 0.54 { free = .coffee; len = 15 }
        else if r < 0.66 { free = .dance; len = 9 }
        else { free = .couch; len = .random(in: 40..<90) }
        freeUntil = now + Double(len)
    }
}

// Bildschirm, auf dem die Figur steht: der mit dem kleinsten Abstand zu ihrer Mitte (0 = Mitte liegt darauf).
func nearestScreen(_ p: CGPoint, _ frames: [CGRect]) -> Int? {
    func distance(_ f: CGRect) -> Double { hypot(max(f.minX - p.x, 0, p.x - f.maxX), max(f.minY - p.y, 0, p.y - f.maxY)) }
    return frames.indices.min { distance(frames[$0]) < distance(frames[$1]) }
}
