// Entscheidet, was die Figur gerade tut: Meldungen von Claude Code zuerst, sonst freie Beschaeftigung.
using System;
using System.Collections.Generic;
using System.Linq;

class Brain
{
    class Session { public Mode Mode; public double At; }

    public const int Start = 100, End = 101;    // Meldungen neben den Modi
    const double MinShow = 2;                   // so lange bleibt ein Arbeits-Outfit mindestens an

    readonly Dictionary<int, Session> sessions = new Dictionary<int, Session>();
    readonly Random rnd = new Random();
    Mode free = Mode.Idle, forced;
    double freeUntil, forcedUntil, doneUntil;
    int doneSession;

    public Mode Shown { get; private set; }
    public double Since { get; private set; }

    // Uebersetzt ein Hook-Ereignis in Modus, Start oder End; -1 = unbekannt.
    public static int Map(string ev, string tool)
    {
        switch (ev)
        {
            case "SessionStart": return Start;
            case "UserPromptSubmit": case "PostToolUse": return (int)Mode.Think;
            case "PermissionRequest": return (int)Mode.Wait;
            case "Stop": return (int)Mode.Done;
            case "StopFailure": case "Interrupt": case "SessionEnd": return End;
            case "PreToolUse": break;
            default: return -1;
        }
        switch (tool)
        {
            case "Edit": case "Write": case "NotebookEdit": return (int)Mode.Code;
            case "Bash": case "PowerShell": return (int)Mode.Build;
            case "Read": case "Grep": case "Glob": case "Skill": return (int)Mode.Read;
            case "WebSearch": case "WebFetch": return (int)Mode.Web;
            case "AskUserQuestion": case "ExitPlanMode": return (int)Mode.Wait;
            default: return (int)(tool.Contains("preview_") || tool.Contains("rowser") ? Mode.Web : Mode.Think);
        }
    }

    public void Signal(int code, int session, double now)
    {
        if (code == Start) { Force(Mode.Hello, now, 3); return; }
        if (code == End) { sessions.Remove(session); return; }
        if (code == (int)Mode.Done)
        {
            sessions.Remove(session);
            doneSession = session; doneUntil = now + 8;
            free = Mode.Couch; freeUntil = doneUntil + 60;   // nach getaner Arbeit erst mal aufs Sofa
            return;
        }
        if (session == doneSession) doneUntil = 0;
        sessions[session] = new Session { Mode = (Mode)code, At = now };
    }

    public void Force(Mode m, double now, double seconds) { forced = m; forcedUntil = now + seconds; }

    // Beim Hochheben oder Anstupsen steht die Figur vom Sofa auf.
    public void WakeUp(double now)
    {
        if (forced == Mode.Couch || forced == Mode.Sleep) forcedUntil = 0;
        if (free == Mode.Couch || free == Mode.Sleep) { free = Mode.Idle; freeUntil = now + 6; }
    }

    public Mode Decide(double now)
    {
        Mode want = Want(now);
        bool hold = Working(want) && Working(Shown) && now - Since < MinShow;
        if (want != Shown && !hold) { Shown = want; Since = now; }
        return Shown;
    }

    static bool Working(Mode m) { return m >= Mode.Think && m <= Mode.Web; }

    Mode Want(double now)
    {
        if (now < forcedUntil) return forced;
        if (now < doneUntil) return Mode.Done;

        // Abgebrochene Sitzungen melden sich evtl. nie ab und verfallen deshalb.
        foreach (int id in sessions.Where(s => now - s.Value.At > (s.Value.Mode == Mode.Wait ? 3600 : 900)).Select(s => s.Key).ToList())
            sessions.Remove(id);
        if (sessions.Values.Any(s => s.Mode == Mode.Wait)) return Mode.Wait;
        if (sessions.Count > 0) return sessions.Values.OrderByDescending(s => s.At).First().Mode;

        if (now >= freeUntil) PickFree(now);
        return free;
    }

    void PickFree(double now)
    {
        double r = rnd.NextDouble(), len;
        if (free == Mode.Couch && r < 0.6) { free = Mode.Sleep; len = rnd.Next(60, 150); }
        else if (r < 0.28) { free = Mode.Walk; len = rnd.Next(6, 15); }
        else if (r < 0.42) { free = Mode.Idle; len = rnd.Next(4, 10); }
        else if (r < 0.54) { free = Mode.Coffee; len = 15; }
        else if (r < 0.66) { free = Mode.Dance; len = 9; }
        else { free = Mode.Couch; len = rnd.Next(40, 90); }
        freeUntil = now + len;
    }
}
