// Claude als Desktop-Figur: immer im Vordergrund, reagiert ueber Hooks auf Claude Code.
// Bauen, pruefen und neu starten: build.ps1
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;

static class Program
{
    public const string Title = "ClaudePet.Figur";
    static readonly string Folder = AppDomain.CurrentDomain.BaseDirectory;
    public static string StyleFile { get { return Path.Combine(Folder, "stil.txt"); } }

    [STAThread]
    static void Main(string[] args)
    {
        if (args.Length > 0 && args[0] == "hook")
        {
            // Ein Fehler hier darf Claude Code nie stoeren.
            try { Hook(); } catch (Exception e) { Log(e); }
            return;
        }
        bool first;
        using (new Mutex(true, "ClaudePet", out first))
            if (first) Show();
    }

    static void Show()
    {
        var app = new Application();
        // Die Figur soll wegen eines einzelnen Fehlers nicht verschwinden.
        app.DispatcherUnhandledException += (s, e) => { Log(e.Exception); e.Handled = true; };
        app.Run(new Pet());
    }

    static void Log(Exception e) { File.WriteAllText(Path.Combine(Folder, "fehler.log"), DateTime.Now + "\r\n" + e); }

    // Liest nur Ereignis, Werkzeugname und Sitzungs-ID und reicht sie an das Fenster weiter. Nichts wird gespeichert.
    static void Hook()
    {
        string json = new StreamReader(Console.OpenStandardInput(), Encoding.UTF8).ReadToEnd();
        string ev = Get(json, "hook_event_name");
        int code = Brain.Map(ev, Get(json, "tool_name"));
        if (code < 0) return;

        IntPtr h = Native.FindWindow(null, Title);
        if (h == IntPtr.Zero && (ev == "SessionStart" || ev == "UserPromptSubmit"))
        {
            // Ueber den Explorer gestartet gehoert die Figur nicht zu Claude Code und ueberlebt dessen Ende.
            Process.Start("explorer.exe", "\"" + System.Reflection.Assembly.GetExecutingAssembly().Location + "\"");
            for (int i = 0; i < 50 && h == IntPtr.Zero; i++) { Thread.Sleep(100); h = Native.FindWindow(null, Title); }
        }
        if (h != IntPtr.Zero) Native.PostMessage(h, Native.Message, new IntPtr(code), new IntPtr(Get(json, "session_id").GetHashCode()));
    }

    // shortcut: nimmt den ersten Treffer statt JSON zu parsen, denn eine JSON-Bibliothek kostet je Aufruf rund 150 ms.
    // Claude Code schreibt diese Felder vor tool_input; im schlimmsten Fall zeigt die Figur die falsche Pose.
    static string Get(string json, string key)
    {
        int i = json.IndexOf("\"" + key + "\"", StringComparison.Ordinal);
        if (i < 0) return "";
        string[] parts = json.Substring(i, Math.Min(300, json.Length - i)).Split('"');
        return parts.Length > 3 ? parts[3] : "";
    }
}

class Pet : Window
{
    static readonly string[] HatNames = { "Automatisch (passend zur Tätigkeit)", "Ohne", "Weihnachtsmütze", "Schlafmütze", "Bauhelm", "Entdeckerhut", "Doktorhut", "Partyhut", "Zauberhut", "Krone", "Kopfhörer" };
    static readonly string[] ColorNames = { "Claude-Orange", "Himmelblau", "Mint", "Lila", "Rosa", "Graphit" };
    static readonly Color[] Colors_ = { Rgb(0xD97757), Rgb(0x5B9BD5), Rgb(0x55B58F), Rgb(0x9A7BC8), Rgb(0xE58AA5), Rgb(0x7A808C) };
    static readonly string[] ActNames = { "Aufs Sofa legen", "Schlafen", "Kaffee trinken", "Tanzen", "Herumlaufen", "Winken und feiern", "Am Laptop tippen", "Hämmern", "Lesen", "Im Web suchen", "Nachdenken" };
    static readonly Mode[] Acts = { Mode.Couch, Mode.Sleep, Mode.Coffee, Mode.Dance, Mode.Walk, Mode.Done, Mode.Code, Mode.Build, Mode.Read, Mode.Web, Mode.Think };

    readonly Brain brain = new Brain();
    readonly Stopwatch clock = Stopwatch.StartNew();
    readonly DispatcherTimer timer = new DispatcherTimer(DispatcherPriority.Render);
    readonly Pose pose = new Pose();
    readonly Random rnd = new Random();
    readonly Figure figure;
    IntPtr handle;
    Hat hat;
    int color;
    double x, y, vy, last, popAt, happyAt = -9, topAt, fromX, fromY;
    Native.Pt grab;
    bool dragging, quitting;
    Mode mode;

    double Dpi { get { return PresentationSource.FromVisual(this).CompositionTarget.TransformToDevice.M11; } }
    double Now { get { return clock.Elapsed.TotalSeconds; } }

    public Pet()
    {
        LoadStyle();
        figure = new Figure(Colors_[color]);

        Title = Program.Title;
        WindowStyle = WindowStyle.None;
        ResizeMode = ResizeMode.NoResize;
        AllowsTransparency = true;
        Background = null;
        Topmost = true;
        ShowInTaskbar = false;
        ShowActivated = false;
        Width = Figure.Cols * Figure.U;
        Height = Figure.Rows * Figure.U;
        Left = x = SystemParameters.WorkArea.Right - Width * 1.3;
        Top = y = SystemParameters.WorkArea.Bottom - Height;

        BuildMenu();
        MouseLeftButtonDown += OnGrab;
        MouseMove += OnDrag;
        MouseLeftButtonUp += delegate { ReleaseMouseCapture(); };
        LostMouseCapture += OnRelease;
        // Nur "Beenden" im Menue schliesst die Figur, nicht Alt+F4 oder "Desktop anzeigen".
        Closing += (s, e) => e.Cancel = !quitting;
        StateChanged += delegate { if (WindowState != WindowState.Normal) WindowState = WindowState.Normal; };
        SourceInitialized += delegate
        {
            handle = new WindowInteropHelper(this).Handle;
            SetFocusable(false);
            HwndSource.FromHwnd(handle).AddHook(OnMessage);
        };

        brain.Force(Mode.Hello, 0, 4);
        timer.Interval = TimeSpan.FromMilliseconds(30);
        timer.Tick += delegate { Step(); InvalidateVisual(); };
        timer.Start();
    }

    // Werkzeugfenster (0x80): nicht in Alt+Tab. NOACTIVATE (0x8000000): Anfassen nimmt anderen Programmen nicht den Fokus.
    void SetFocusable(bool on)
    {
        int style = Native.GetWindowLong(handle, -20) | 0x80;
        Native.SetWindowLong(handle, -20, on ? style & ~0x8000000 : style | 0x8000000);
    }

    IntPtr OnMessage(IntPtr h, int msg, IntPtr code, IntPtr session, ref bool handled)
    {
        if (msg != Native.Message) return IntPtr.Zero;
        int c = code.ToInt32();
        if (c == Brain.Start || c == (int)Mode.Done) popAt = Now;
        brain.Signal(c, session.ToInt32(), Now);
        handled = true;
        return IntPtr.Zero;
    }

    // Eigenes Ziehen statt DragMove(): das wuerde dem gerade benutzten Programm den Tastaturfokus nehmen.
    void OnGrab(object sender, MouseButtonEventArgs e)
    {
        Native.GetCursorPos(out grab);
        fromX = Left; fromY = Top;
        dragging = CaptureMouse();
    }

    void OnDrag(object sender, MouseEventArgs e)
    {
        if (!dragging) return;
        Native.Pt p;
        Native.GetCursorPos(out p);
        Left = x = fromX + (p.X - grab.X) / Dpi;
        Top = y = fromY + (p.Y - grab.Y) / Dpi;
    }

    void OnRelease(object sender, MouseEventArgs e)
    {
        if (!dragging) return;
        dragging = false;
        brain.WakeUp(Now);
        if (Math.Abs(x - fromX) + Math.Abs(y - fromY) < 3) { happyAt = Now; vy = -480; }   // angestupst
    }

    void Step()
    {
        double now = Now, dt = Math.Min(0.1, now - last);
        last = now;

        Mode before = mode;
        mode = brain.Decide(now);
        if (mode == Mode.Walk && before != Mode.Walk) pose.Dir = rnd.Next(2) == 0 ? -1 : 1;
        // Ruhige Posen kommen mit weniger Bildern aus, das spart Strom.
        bool lively = dragging || vy != 0 || now - Math.Max(brain.Since, Math.Max(popAt, happyAt)) < 1.5;
        double ms = lively ? 30 : FrameTime(mode);
        if (timer.Interval.TotalMilliseconds != ms) timer.Interval = TimeSpan.FromMilliseconds(ms);

        if (!dragging) Move(now, dt);
        else pose.Air = true;

        Native.Pt m;
        Native.GetCursorPos(out m);
        double scale = Dpi;
        double aimX = (m.X / scale - Left - Width / 2) / 250, aimY = (m.Y / scale - Top - Height * 0.7) / 250;
        pose.LookX += (Clamp(aimX, -1, 1) - pose.LookX) * Math.Min(1, dt * 8);
        pose.LookY += (Clamp(aimY, -1, 1) - pose.LookY) * Math.Min(1, dt * 8);

        pose.Mode = mode;
        pose.T = now;
        pose.Since = now - brain.Since;
        pose.Squash *= Math.Exp(-dt * 9);
        pose.Scale = Math.Max(0.01, Figure.Back((now - popAt) / 0.5));
        pose.HappyAge = now - happyAt < 1.4 ? now - happyAt : -1;
        pose.Hat = hat == Hat.Auto ? AutoHat(mode) : hat;

        if (now > topAt && !ContextMenu.IsOpen)
        {
            // Holt die Figur zurueck, falls sich etwas anderes davorgelegt oder sie versteckt hat.
            Native.SetWindowPos(handle, new IntPtr(-1), 0, 0, 0, 0, 0x53);
            topAt = now + 2;
        }
    }

    void Move(double now, double dt)
    {
        // shortcut: nur Hauptbildschirm, bei mehreren Monitoren WorkArea je Monitor abfragen
        Rect area = SystemParameters.WorkArea;
        double floor = area.Bottom - Height, min = area.Left - 3 * Figure.U, max = area.Right - Width + 3 * Figure.U;

        if (vy < 0 || y < floor - 0.5)
        {
            vy += 2600 * dt;
            y += vy * dt;
            if (y >= floor)
            {
                pose.Squash = Math.Min(1, vy / 1000);
                if (vy > 1250) brain.Force(Mode.Dizzy, now, 3);
                vy = 0;
            }
        }
        if (y >= floor) y = floor;
        pose.Air = y < floor - 0.5;

        if (mode == Mode.Walk && !pose.Air) x += pose.Dir * 45 * dt;
        if (x <= min) { x = min; pose.Dir = 1; }
        if (x >= max) { x = max; pose.Dir = -1; }

        double scale = Dpi;
        double left = Math.Round(x * scale) / scale, top = Math.Round(y * scale) / scale;
        if (Left != left) Left = left;
        if (Top != top) Top = top;
    }

    static double FrameTime(Mode m)
    {
        switch (m)
        {
            case Mode.Couch: case Mode.Sleep: return 105;
            case Mode.Code: case Mode.Build: case Mode.Wait: return 45;
            case Mode.Idle: case Mode.Coffee: case Mode.Think: case Mode.Read: case Mode.Web: return 60;
            default: return 30;
        }
    }

    static Hat AutoHat(Mode m)
    {
        switch (m)
        {
            case Mode.Sleep: return Hat.Nightcap;
            case Mode.Code: return Hat.Headphones;
            case Mode.Build: return Hat.Helmet;
            case Mode.Read: return Hat.Scholar;
            case Mode.Web: return Hat.Explorer;
            case Mode.Think: return Hat.Wizard;
            case Mode.Done: return Hat.Party;
            default: return DateTime.Now.Month == 12 ? Hat.Santa : Hat.None;
        }
    }

    protected override void OnRender(DrawingContext dc) { figure.Draw(dc, pose); }

    // ---------- Menue ----------

    void BuildMenu()
    {
        ContextMenu = new ContextMenu();
        // Nur ein aktives Fenster merkt, dass daneben geklickt wurde, und schliesst sein Menue.
        ContextMenuOpening += delegate { SetFocusable(true); Activate(); };
        ContextMenu.Closed += delegate { SetFocusable(false); };
        ContextMenu.Items.Add(Choices("Outfit", HatNames, () => (int)hat, i => { hat = (Hat)i; SaveStyle(); }));
        ContextMenu.Items.Add(Choices("Farbe", ColorNames, () => color, i => { color = i; figure.SetColor(Colors_[i]); SaveStyle(); }));
        ContextMenu.Items.Add(Choices("Mach mal …", ActNames, () => -1, i => { popAt = Now; brain.Force(Acts[i], Now, 20); }));
        ContextMenu.Items.Add(new Separator());
        var quit = new MenuItem { Header = "Beenden" };
        quit.Click += delegate { quitting = true; timer.Stop(); Close(); };
        ContextMenu.Items.Add(quit);
    }

    static MenuItem Choices(string header, string[] names, Func<int> current, Action<int> pick)
    {
        var menu = new MenuItem { Header = header };
        for (int i = 0; i < names.Length; i++)
        {
            int n = i;
            var item = new MenuItem { Header = names[i] };
            item.Click += delegate { pick(n); };
            menu.Items.Add(item);
        }
        menu.SubmenuOpened += delegate { for (int i = 0; i < names.Length; i++) ((MenuItem)menu.Items[i]).IsChecked = i == current(); };
        return menu;
    }

    void LoadStyle()
    {
        if (!File.Exists(Program.StyleFile)) return;
        string[] s = File.ReadAllLines(Program.StyleFile);
        int c;
        if (s.Length > 0) Enum.TryParse(s[0], out hat);
        if (s.Length > 1 && int.TryParse(s[1], out c) && c >= 0 && c < Colors_.Length) color = c;
    }

    void SaveStyle() { File.WriteAllLines(Program.StyleFile, new[] { hat.ToString(), color.ToString() }); }

    static double Clamp(double v, double lo, double hi) { return Math.Max(lo, Math.Min(hi, v)); }
    static Color Rgb(int c) { return Color.FromRgb((byte)(c >> 16), (byte)(c >> 8), (byte)c); }
}

static class Native
{
    public struct Pt { public int X, Y; }
    public static readonly int Message = RegisterWindowMessage("ClaudePet.Meldung");

    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int RegisterWindowMessage(string s);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string cls, string title);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, int msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out Pt p);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
}
