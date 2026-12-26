// Selbsttest: prueft die Entscheidungslogik und zeichnet alle Posen und Outfits in ein Kontaktblatt.
using System;
using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

static class Check
{
    static int bad;

    static void Is(string what, object want, object got)
    {
        if (want.Equals(got)) return;
        bad++;
        Console.WriteLine("FEHLER " + what + ": erwartet " + want + ", ist " + got);
    }

    [STAThread]
    static int Main(string[] args)
    {
        Logic();
        Sheet(args[0]);
        Console.WriteLine(bad == 0 ? "Selbsttest ok" : bad + " Fehler");
        return bad;
    }

    static void Tool(Brain b, string tool, int session, double now) { b.Signal(Brain.Map("PreToolUse", tool), session, now); }

    static void Logic()
    {
        Is("unbekanntes Ereignis", -1, Brain.Map("PreCompact", ""));

        var b = new Brain();
        b.Signal(Brain.Map("UserPromptSubmit", ""), 1, 10);
        Is("nach Prompt", Mode.Think, b.Decide(10));
        Tool(b, "Edit", 1, 11);
        Is("Outfit flackert nicht", Mode.Think, b.Decide(11));
        Is("Edit", Mode.Code, b.Decide(12.1));

        Tool(b, "Bash", 2, 15);
        Is("zweite Sitzung", Mode.Build, b.Decide(15));
        b.Signal((int)Mode.Done, 2, 20);
        Is("fertig winkt", Mode.Done, b.Decide(20));
        Tool(b, "Read", 1, 21);
        Is("andere Sitzung unterbricht das Winken nicht", Mode.Done, b.Decide(27.9));
        Is("danach weiter arbeiten", Mode.Read, b.Decide(28.1));

        Tool(b, "AskUserQuestion", 1, 30);
        Tool(b, "Bash", 3, 31);
        Is("Rueckfrage hat Vorrang", Mode.Wait, b.Decide(33));
        b.Signal(Brain.Map("PostToolUse", "AskUserQuestion"), 1, 34);
        b.Signal(Brain.Map("Interrupt", ""), 3, 35);
        Is("beantwortet", Mode.Think, b.Decide(36));

        b.Signal((int)Mode.Done, 1, 40);
        Is("fertig", Mode.Done, b.Decide(40));
        Is("danach Sofa", Mode.Couch, b.Decide(49));
        b.WakeUp(50);
        Is("angestupst steht auf", Mode.Idle, b.Decide(50));

        var c = new Brain();
        Tool(c, "Bash", 1, 0);
        c.Decide(0);
        Is("tote Sitzung verfaellt", false, c.Decide(901) == Mode.Build);
    }

    static void Sheet(string file)
    {
        const int cols = 7;
        double w = Figure.Cols * Figure.U, h = Figure.Rows * Figure.U;
        var modes = (Mode[])Enum.GetValues(typeof(Mode));
        var hats = (Hat[])Enum.GetValues(typeof(Hat));
        int count = modes.Length + hats.Length - 2, rows = (count + cols) / cols;
        var fig = new Figure(Color.FromRgb(0xD9, 0x77, 0x57));
        var visual = new DrawingVisual();
        using (var dc = visual.RenderOpen())
        {
            dc.DrawRectangle(Brushes.WhiteSmoke, null, new Rect(0, 0, w * cols, h * rows));
            dc.DrawRectangle(new SolidColorBrush(Color.FromRgb(0x20, 0x22, 0x28)), null, new Rect(w * 4, 0, w * 3, h * rows));
            for (int i = 0; i <= count; i++)
            {
                var p = new Pose { T = 1.45, Since = 0.9 };
                if (i < modes.Length) p.Mode = modes[i];
                else if (i < count) p.Hat = hats[i - modes.Length + 2];
                else { p.Air = true; p.HappyAge = 0.4; }
                if (p.Mode == Mode.Sleep) p.Hat = Hat.Nightcap;
                if (p.Mode == Mode.Code) p.Hat = Hat.Headphones;
                if (p.Mode == Mode.Build) { p.Hat = Hat.Helmet; p.T = 1.21; }
                if (p.Mode == Mode.Read) p.Hat = Hat.Scholar;
                if (p.Mode == Mode.Web) p.Hat = Hat.Explorer;
                if (p.Mode == Mode.Done) p.Hat = Hat.Party;
                dc.PushTransform(new TranslateTransform(w * (i % cols), h * (i / cols)));
                fig.Draw(dc, p);
                dc.Pop();
            }
        }
        var bmp = new RenderTargetBitmap((int)(w * cols * 1.5), (int)(h * rows * 1.5), 144, 144, PixelFormats.Pbgra32);
        bmp.Render(visual);
        var png = new PngBitmapEncoder();
        png.Frames.Add(BitmapFrame.Create(bmp));
        using (var f = File.Create(file)) png.Save(f);
    }
}
