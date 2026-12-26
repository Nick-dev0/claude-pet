// Zeichnet die Figur mit Posen, Outfits und Requisiten.
// Koordinaten in Figur-Pixeln, Ursprung zwischen den Fuessen, y nach oben negativ.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

enum Mode { Idle, Walk, Couch, Sleep, Coffee, Dance, Dizzy, Hello, Think, Code, Build, Read, Web, Wait, Done, Ouch, Petted }
enum Hat { Auto, None, Santa, Nightcap, Helmet, Explorer, Scholar, Party, Wizard, Crown, Headphones }
enum Eyes { Open, Closed, Happy, Cross, Squeezed }

class Pose
{
    public Mode Mode;
    public Hat Hat = Hat.None;
    public double T, Since, LookX, LookY, Squash, Scale = 1, HappyAge = -1;
    public double HitAge = 99, HitSide = 1;   // letzter Peitschenhieb: Zeit seitdem und von welcher Seite er kam
    public int Dir = 1;
    public bool Air;
}

class Figure
{
    public const double U = 6, Cols = 30, Rows = 25;
    public const double Ground = Rows - 2 / 3.0;   // so liegen die Kanten bei 150 % Skalierung auf ganzen Pixeln
    const uint Ink = 0x2B211D, White = 0xFFFFFF, Cloth = 0x4E7F86;
    static readonly double[] LegX = { -5, -3, 2, 4 };
    static readonly uint[] Party = { 0xF2C14E, 0x4AA3DF, 0x5DBB7B, 0xE4572E, 0xB07CC6, 0xF78DA7 };

    Brush skin, edge;
    string look;    // Farbe als Schluessel fuer die gemalten Koerperteile

    public Figure(Color c) { SetColor(c); }

    public void SetColor(Color c)
    {
        var g = new LinearGradientBrush { MappingMode = BrushMappingMode.Absolute, StartPoint = new Point(0, -10), EndPoint = new Point(0, 0) };
        g.GradientStops.Add(new GradientStop(Mix(c, Colors.White, 0.16), 0));
        g.GradientStops.Add(new GradientStop(c, 0.45));
        g.GradientStops.Add(new GradientStop(Mix(c, Colors.Black, 0.12), 1));
        g.Freeze();
        skin = g;
        edge = new SolidColorBrush(Mix(c, Colors.Black, 0.45));
        edge.Freeze();
        look = c.ToString();
    }

    // Ueberschwingendes Aufploppen von 0 auf 1.
    public static double Back(double s)
    {
        if (s >= 1) return 1;
        s = Math.Max(0, s) - 1;
        return 1 + 2.7 * s * s * s + 1.7 * s * s;
    }

    public void Draw(DrawingContext dc, Pose p)
    {
        dc.PushTransform(new MatrixTransform(U, 0, 0, U, Cols * U / 2, Ground * U));
        bool lying = !p.Air && (p.Mode == Mode.Couch || p.Mode == Mode.Sleep);
        if (!p.Air) dc.DrawEllipse(B(0x38000000), null, new Point(0, 0), (lying ? 13 : 7) * p.Scale, 0.5);
        dc.PushTransform(new ScaleTransform(p.Scale, p.Scale));
        if (lying) Lying(dc, p); else Standing(dc, p);
        dc.Pop();
        if (p.HappyAge >= 0) Text(dc, "\u2665", 0xF0506E, 0, -16.5 - p.HappyAge * 4, 3.2 + p.HappyAge, 1 - p.HappyAge / 1.4);
        dc.Pop();
    }

    // ---------- Posen ----------

    void Standing(DrawingContext dc, Pose p)
    {
        double t = p.T, bob = 0, hop = 0, lean = 0, armL = 0, armR = 0, sy = 1, lx = p.LookX, ly = p.LookY;
        var lift = new double[4];
        var eyes = Eyes.Open;
        Mode m = p.Air ? Mode.Idle : p.Mode;
        double hit = t * 1.5 % 1, sip = 0, pain = p.HitAge;

        if (p.Air)
        {
            armL = 60 + 10 * Math.Sin(t * 22); armR = 60 - 10 * Math.Sin(t * 22);
            for (int i = 0; i < 4; i++) lift[i] = 0.5 + 0.5 * Math.Sin(t * 22 + i * Math.PI);
        }
        else switch (m)
        {
            case Mode.Idle:
                sy = 1 + 0.015 * Math.Sin(t * 2.4); armL = armR = 4 * Math.Sin(t * 2.4);
                break;
            case Mode.Walk:
                double step = t * 10;
                bob = Math.Abs(Math.Sin(step)) * 0.45; lean = p.Dir * 2 + 1.5 * Math.Sin(step);
                armL = 16 * Math.Sin(step); armR = -armL; lx = p.Dir; ly = 0;
                for (int i = 0; i < 4; i++) lift[i] = Math.Max(0, Math.Sin(step + i * Math.PI)) * 1.2;
                break;
            case Mode.Coffee:
                double c = t % 5 / 5;
                sip = c > 0.5 && c < 0.9 ? Math.Sin((c - 0.5) / 0.4 * Math.PI) : 0;
                armR = 8 + 48 * sip; if (sip > 0.5) eyes = Eyes.Closed;
                break;
            case Mode.Dance:
                double beat = Math.Sin(t * 5.6);
                hop = Math.Abs(beat) * 0.9; lean = 7 * beat; armL = 25 + 45 * beat; armR = 25 - 45 * beat;
                break;
            case Mode.Dizzy:
                lean = 5 * Math.Sin(t * 5); armL = armR = 15 * Math.Sin(t * 5); eyes = Eyes.Cross;
                break;
            case Mode.Hello:
                armR = 50 + 28 * Math.Sin(t * 11); bob = 0.3 * Math.Abs(Math.Sin(t * 5)); eyes = Eyes.Happy;
                break;
            case Mode.Think:
                lean = 2 * Math.Sin(t * 1.6); lx = 0.8 * Math.Sin(t * 0.8); ly = -1; armR = 35 + 4 * Math.Sin(t * 3);
                break;
            case Mode.Code:
                armL = -22 + 9 * Math.Sin(t * 24); armR = -22 - 9 * Math.Sin(t * 24); bob = 0.12 * Math.Sin(t * 12);
                lx = Math.Sin(t * 1.7); ly = 0.7;
                break;
            case Mode.Build:
                armR = hit < 0.6 ? -70 + 95 * Smooth(hit / 0.6) : 25 - 95 * Smooth((hit - 0.6) / 0.15);
                bob = hit > 0.75 && hit < 0.9 ? 0 : 0.3; lx = 1; ly = 0.5;
                break;
            case Mode.Read:
                armL = armR = -20; lx = t * 0.7 % 1 * 2 - 1; ly = 0.8;
                break;
            case Mode.Web:
                armR = 8 + 3 * Math.Sin(t * 3); lx = 1; ly = -0.3;
                break;
            case Mode.Wait:
                double w = t % 1.8;
                hop = w < 0.9 ? Math.Abs(Math.Sin(w / 0.45 * Math.PI)) * 1.4 : 0; armL = armR = 55 + 18 * Math.Sin(t * 14);
                break;
            case Mode.Done:
                armR = 52 + 30 * Math.Sin(t * 11); armL = 14; hop = Math.Abs(Math.Sin(t * 5)) * 0.8; eyes = Eyes.Happy;
                break;
            case Mode.Ouch:
                double shock = Math.Exp(-pain * 3);
                lean = -p.HitSide * 16 * shock * Math.Cos(pain * 13); hop = 3 * shock * Math.Abs(Math.Sin(pain * 9));
                armL = 45 + 25 * Math.Sin(pain * 34); armR = 45 - 25 * Math.Sin(pain * 34); eyes = Eyes.Squeezed;
                for (int i = 0; i < 4; i++) lift[i] = shock * (0.6 + 0.6 * Math.Sin(pain * 30 + i * Math.PI));
                break;
            case Mode.Petted:
                lean = 4 * Math.Sin(t * 7); sy = 0.95 + 0.025 * Math.Sin(t * 14);
                armL = 10 + 6 * Math.Sin(t * 7); armR = 10 - 6 * Math.Sin(t * 7); eyes = Eyes.Happy;
                break;
        }
        if (p.HappyAge >= 0) eyes = Eyes.Happy;
        if (eyes == Eyes.Open && t % 4.1 < 0.14) eyes = Eyes.Closed;

        dc.PushTransform(new TranslateTransform(0, -hop));
        dc.PushTransform(new RotateTransform(lean));
        dc.PushTransform(new ScaleTransform(1 + p.Squash * 0.22, sy - p.Squash * 0.28));
        Body(dc, bob, armL, armR, lift);
        if (m == Mode.Ouch) Welt(dc, p.HitSide, 1 - pain / 1.6);
        if (m == Mode.Petted)
            for (int side = -1; side <= 1; side += 2) dc.DrawEllipse(B(0x70F0506E), null, new Point(side * 4.3, -4.9), 1.1, 0.6);

        if (m == Mode.Build) InHand(dc, bob, armR, "hammer", new Rect(5, -12, 5, 8.6), Hammer);
        if (m == Mode.Coffee) InHand(dc, bob, armR, "tasse", new Rect(6.9, -7.4, 4.4, 3.6), Mug);

        dc.PushTransform(new TranslateTransform(0, -bob));
        Face(dc, eyes, lx, ly);
        if (m == Mode.Code || m == Mode.Read) Cached(dc, "brille", new Rect(-6, -9.2, 12, 4.4), Glasses);
        if (m == Mode.Dance) Cached(dc, "sonnenbrille", new Rect(-6.2, -9, 12.4, 3.4), Shades);
        DrawHat(dc, p.Hat);
        dc.Pop();

        if (m == Mode.Code) Cached(dc, "laptop", new Rect(-7.2, -6, 14.4, 6.2), Laptop);
        if (m == Mode.Read) Book(dc, t);
        dc.Pop(); dc.Pop(); dc.Pop();

        switch (m)
        {
            case Mode.Code: Float(dc, new[] { "{ }", "</>", ";" }, 0x7CC4F0, 9, -8, t); break;
            case Mode.Dance: Float(dc, new[] { "\u266A", "\u266B" }, 0xB07CC6, 9, -9, t); Float(dc, new[] { "\u266B", "\u266A" }, 0x4AA3DF, -10, -8, t + 0.8); break;
            case Mode.Coffee: if (sip < 0.1) Steam(dc, 9, -8.6, t); break;
            case Mode.Web: Globe(dc, 10.8, -8.6, t); break;
            case Mode.Build: Block(dc, hit); break;
            case Mode.Dizzy: Stars(dc, t); break;
            case Mode.Hello: Bubble(dc, "Hallo!", p.Hat); break;
            case Mode.Wait: Bubble(dc, "Schau mal!", p.Hat); break;
            case Mode.Done: Confetti(dc, p.Since); Bubble(dc, "Fertig!", p.Hat); break;
            case Mode.Think: ThinkBubble(dc, t); break;
            case Mode.Ouch: Impact(dc, p.HitSide, pain); Tears(dc, pain); Bubble(dc, "Aua!", p.Hat); break;
            case Mode.Petted: Float(dc, new[] { "\u2665" }, 0xF0506E, 9, -9, t); Float(dc, new[] { "\u2665" }, 0xF78DA7, -9, -8, t + 0.8); break;
        }
    }

    void Lying(DrawingContext dc, Pose p)
    {
        double t = p.T, grow = Back(p.Since / 0.45), breath = 0.12 * Math.Sin(t * 1.7);
        bool asleep = p.Mode == Mode.Sleep;

        dc.PushTransform(new ScaleTransform(grow, grow));
        Cached(dc, "sofa", new Rect(-12.4, -12, 26.2, 12.3), Sofa);

        // Beine liegen auf dem Polster, ein Fuss wippt.
        for (int pass = 0; pass < 2; pass++)
            for (int i = 0; i < 2; i++)
            {
                dc.PushTransform(new RotateTransform((asleep ? 0 : 5 * Math.Sin(t * 3)) * i - 2, 1, -6));
                int n = pass, k = i;
                Cached(dc, look + "liegebein" + k + n, new Rect(0.5, -9, 9.5, 4.5), c =>
                {
                    Part(c, n, new Rect(1, -6.4 - k * 0.7, 8.4 - k, 1.1), 0.2);
                    Part(c, n, new Rect(8.6 - k, -7.6 - k * 0.7, 1, 2.3), 0.2);
                });
                dc.Pop();
            }

        double tilt = asleep ? -9 : -15, armR = asleep ? -30 : 14 + 5 * Math.Sin(t * 1.3);
        dc.PushTransform(new TranslateTransform(-3.6, -3.4 - breath));
        dc.PushTransform(new RotateTransform(tilt));
        Body(dc, 0, asleep ? -10 : 62, armR, null);
        if (!asleep) InHand(dc, 0, armR, "drink", new Rect(6.9, -9.4, 3.3, 5.8), Drink);
        Face(dc, asleep ? Eyes.Closed : p.HappyAge >= 0 ? Eyes.Happy : Eyes.Open, p.LookX, p.LookY);
        if (!asleep) Cached(dc, "sonnenbrille", new Rect(-6.2, -9, 12.4, 3.4), Shades);
        DrawHat(dc, p.Hat);
        dc.Pop(); dc.Pop();

        if (asleep)
        {
            dc.PushTransform(new TranslateTransform(0, -breath));
            Cached(dc, "decke", new Rect(-8.9, -7.9, 18.6, 5.2), c => { Box(c, 0x8E7CC3, -8.6, -7.6, 18, 4.7, 1.1); Box(c, 0xB9ACDD, -8.6, -7.6, 18, 1.2, 0.5); });
            dc.Pop();
        }
        Cached(dc, "lehne", new Rect(-13.7, -8.1, 3.6, 7.7), c => Box(c, Cloth, -13.4, -7.8, 3, 7.1, 1.2));
        dc.Pop();
        if (asleep) Float(dc, new[] { "z", "Z", "z" }, 0xDCE6FF, 3, -13, t * 0.6);
    }

    // ---------- Koerper ----------

    void Body(DrawingContext dc, double bob, double armL, double armR, double[] lift)
    {
        // Erst alle Konturen, dann alle Flaechen: ergibt einen gemeinsamen Umriss ohne innere Kanten.
        for (int pass = 0; pass < 2; pass++)
        {
            int n = pass;
            for (int i = 0; lift != null && i < 4; i++)
            {
                dc.PushTransform(new TranslateTransform(LegX[i], -lift[i]));
                Cached(dc, look + "bein" + n, new Rect(-0.5, -4, 2, 4.5), c => Part(c, n, new Rect(0, -3.6, 1, 3.6), 0.15));
                dc.Pop();
            }
            dc.PushTransform(new TranslateTransform(0, -bob));
            for (int side = -1; side <= 1; side += 2)
            {
                dc.PushTransform(new ScaleTransform(side, 1));
                double raise = side < 0 ? armL : armR;
                dc.PushTransform(new RotateTransform(-raise, 6, -5));
                Part(dc, n, new Rect(5, -6, 3 + Reach(raise), 2), 0.3);
                dc.Pop(); dc.Pop();
            }
            Cached(dc, look + "rumpf" + n, new Rect(-6.5, -10.5, 13, 9), c =>
            {
                Part(c, n, new Rect(-6, -10, 12, 8), 0.45);
                if (n == 1) c.DrawRoundedRectangle(B(0x40FFFFFF), null, new Rect(-5.5, -9.75, 11, 0.5), 0.25, 0.25);
            });
            dc.Pop();
        }
    }

    // Durchgang 0 malt die etwas groessere dunkle Kontur, Durchgang 1 die Flaeche darueber.
    void Part(DrawingContext dc, int pass, Rect a, double r)
    {
        if (pass == 0) { a.Inflate(0.25, 0.25); r += 0.25; }
        dc.DrawRoundedRectangle(pass == 0 ? edge : skin, null, a, r, r);
    }

    static void InHand(DrawingContext dc, double bob, double raise, string key, Rect area, Action<DrawingContext> item)
    {
        dc.PushTransform(new TranslateTransform(0, -bob));
        dc.PushTransform(new RotateTransform(-raise, 6, -5));
        dc.PushTransform(new TranslateTransform(Reach(raise), 0));
        Cached(dc, key, area, item);
        dc.Pop(); dc.Pop(); dc.Pop();
    }

    static void Face(DrawingContext dc, Eyes eyes, double lx, double ly)
    {
        for (int side = -1; side <= 1; side += 2)
        {
            double x = side * 3.5 + lx * 0.6, y = -7 + ly * 0.45;
            Pen pen = P(Ink, 0.42);
            switch (eyes)
            {
                case Eyes.Open:
                    dc.DrawRoundedRectangle(B(Ink), null, new Rect(x - 0.55, y - 1.05, 1.1, 2.1), 0.3, 0.3);
                    dc.DrawEllipse(B(White), null, new Point(x + 0.17, y - 0.6), 0.2, 0.24);
                    break;
                case Eyes.Closed: dc.DrawLine(pen, new Point(x - 0.75, y + 0.2), new Point(x + 0.75, y + 0.2)); break;
                case Eyes.Happy:
                    dc.DrawLine(pen, new Point(x - 0.8, y + 0.4), new Point(x, y - 0.5));
                    dc.DrawLine(pen, new Point(x, y - 0.5), new Point(x + 0.8, y + 0.4));
                    break;
                case Eyes.Cross:
                    dc.DrawLine(pen, new Point(x - 0.7, y - 0.7), new Point(x + 0.7, y + 0.7));
                    dc.DrawLine(pen, new Point(x - 0.7, y + 0.7), new Point(x + 0.7, y - 0.7));
                    break;
                case Eyes.Squeezed:   // > <
                    dc.DrawLine(pen, new Point(x + side * 0.8, y - 0.8), new Point(x - side * 0.6, y));
                    dc.DrawLine(pen, new Point(x - side * 0.6, y), new Point(x + side * 0.8, y + 0.8));
                    break;
            }
        }
    }

    // ---------- Outfits ----------

    static void DrawHat(DrawingContext dc, Hat hat)
    {
        if (hat != Hat.None) Cached(dc, "hut" + hat, new Rect(-9, -17, 18, 12), c => PaintHat(c, hat));
    }

    static void PaintHat(DrawingContext dc, Hat hat)
    {
        switch (hat)
        {
            case Hat.Santa: Cap(dc, 0xD8343F, White); break;
            case Hat.Nightcap: Cap(dc, 0x5B6FB5, 0xF2E6B8); break;
            case Hat.Helmet:
                Path(dc, 0xF5C026, "M -5,-10 C -5,-15.6 5,-15.6 5,-10 Z");
                Box(dc, 0xFFD658, -0.9, -14.9, 1.8, 4.6, 0.6);
                Box(dc, 0xF5C026, -6.3, -10.7, 12.6, 1.1, 0.5);
                break;
            case Hat.Explorer:
                Path(dc, 0xC9A36A, "M -4,-10.2 L -3.5,-13.4 Q 0,-14.9 3.5,-13.4 L 4,-10.2 Z");
                Box(dc, 0x6B4A2B, -4, -11.6, 8, 1.1, 0.1);
                dc.DrawEllipse(B(0xC9A36A), P(Ink, 0.22), new Point(0, -10.2), 8, 0.75);
                break;
            case Hat.Scholar:
                Box(dc, 0x2F3A56, -3.7, -12.2, 7.4, 2.4, 0.2);
                Path(dc, 0x3D4B70, "M 0,-14.6 L 7,-12.6 L 0,-10.8 L -7,-12.6 Z");
                dc.DrawLine(P(0xF2C14E, 0.3), new Point(0, -12.7), new Point(5.4, -12.3));
                dc.DrawLine(P(0xF2C14E, 0.3), new Point(5.4, -12.3), new Point(5.4, -9.8));
                dc.DrawEllipse(B(0xF2C14E), null, new Point(5.4, -9.6), 0.4, 0.6);
                break;
            case Hat.Party:
                Path(dc, 0x4AA3DF, "M -3,-9.9 L 0,-15.4 L 3,-9.9 Z");
                dc.DrawLine(P(0xF2C14E, 0.6), new Point(-2, -11.4), new Point(1.4, -12.6));
                dc.DrawLine(P(0xF78DA7, 0.6), new Point(-1, -13.4), new Point(2.4, -10.9));
                dc.DrawEllipse(B(0xF2C14E), P(Ink, 0.22), new Point(0, -15.5), 0.8, 0.8);
                break;
            case Hat.Wizard:
                Path(dc, 0x5A4AA8, "M -4,-10.2 L -0.6,-14 L 2.4,-16.4 L 2,-13.6 L 4,-10.2 Z");
                dc.DrawEllipse(B(0x5A4AA8), P(Ink, 0.22), new Point(0, -10.2), 7, 0.8);
                Text(dc, "\u2605", 0xF2C14E, 0.4, -12.2, 2, 1);
                break;
            case Hat.Crown:
                Path(dc, 0xF2C14E, "M -4,-9.9 L -4.5,-13.6 L -2,-11.9 L 0,-14.3 L 2,-11.9 L 4.5,-13.6 L 4,-9.9 Z");
                dc.DrawEllipse(B(0xE4572E), null, new Point(0, -11.1), 0.55, 0.55);
                dc.DrawEllipse(B(0x4AA3DF), null, new Point(-2.5, -10.9), 0.4, 0.4);
                dc.DrawEllipse(B(0x4AA3DF), null, new Point(2.5, -10.9), 0.4, 0.4);
                break;
            case Hat.Headphones:
                Geometry band = Shape("M -6.5,-7 C -6.8,-12.8 6.8,-12.8 6.5,-7");
                dc.DrawGeometry(null, P(Ink, 1.1), band);
                dc.DrawGeometry(null, P(0x5B6472, 0.65), band);
                Box(dc, 0x3BB3A6, -7.6, -8.9, 1.9, 3.6, 0.7); Box(dc, 0x3BB3A6, 5.7, -8.9, 1.9, 3.6, 0.7);
                break;
        }
    }

    static void Cap(DrawingContext dc, uint cloth, uint trim)
    {
        Path(dc, cloth, "M -4.4,-10.6 C -3.4,-14.4 0,-16.2 3,-15 C 5.2,-14.2 6.6,-12.6 6.9,-10.8 C 5.8,-11.8 5.2,-11.8 4.4,-10.6 Z");
        Box(dc, trim, -5.3, -11.2, 10.6, 1.7, 0.8);
        dc.DrawEllipse(B(trim), P(Ink, 0.22), new Point(7.1, -10.4), 1, 1);
    }

    static void Glasses(DrawingContext dc)
    {
        Pen pen = P(Ink, 0.32);
        dc.DrawRoundedRectangle(B(0x38FFFFFF), pen, new Rect(-5.4, -8.7, 3.8, 3.4), 1.2, 1.2);
        dc.DrawRoundedRectangle(B(0x38FFFFFF), pen, new Rect(1.6, -8.7, 3.8, 3.4), 1.2, 1.2);
        dc.DrawLine(pen, new Point(-1.6, -7.3), new Point(1.6, -7.3));
    }

    static void Shades(DrawingContext dc)
    {
        Path(dc, 0x1C1C22, "M -5.8,-8.6 L 5.8,-8.6 L 5.4,-6.2 L 2,-6 L 1,-7.8 L -1,-7.8 L -2,-6 L -5.4,-6.2 Z");
        dc.DrawLine(P(0x8FA3C0, 0.25), new Point(-4.8, -8), new Point(-3.6, -6.9));
        dc.DrawLine(P(0x8FA3C0, 0.25), new Point(2.6, -8), new Point(3.8, -6.9));
    }

    // ---------- Requisiten ----------

    static void Hammer(DrawingContext dc)
    {
        Box(dc, 0xA9713F, 7, -10, 0.9, 6.2, 0.2);
        Box(dc, 0x8B95A1, 5.4, -11.6, 4.1, 2.1, 0.3);
    }

    static void Mug(DrawingContext dc)
    {
        dc.DrawEllipse(null, P(Ink, 0.75), new Point(9.9, -5.6), 0.8, 0.8);
        dc.DrawEllipse(null, P(White, 0.35), new Point(9.9, -5.6), 0.8, 0.8);
        Box(dc, White, 7.2, -7, 2.6, 2.8, 0.4);
        Box(dc, 0x6B4226, 7.5, -7, 2, 0.6, 0.2);
    }

    static void Drink(DrawingContext dc)
    {
        dc.DrawLine(P(0xE4572E, 0.35), new Point(8.6, -5), new Point(9.8, -9));
        Path(dc, 0xF6A93B, "M 7.2,-7.4 L 9.8,-7.4 L 9.4,-4 L 7.6,-4 Z");
    }

    static void Sofa(DrawingContext dc)
    {
        Box(dc, 0x5A3E2B, -11.6, -1, 1.3, 1, 0.2); Box(dc, 0x5A3E2B, 10.3, -1, 1.3, 1, 0.2);
        Box(dc, Cloth, -12, -11.6, 24, 9.5, 1.5);
        dc.DrawLine(P(0x35595F, 0.25), new Point(0, -11.2), new Point(0, -5.5));
        Box(dc, Cloth, -12, -3.6, 24, 2.9, 0.5);
        Box(dc, 0x679CA3, -11, -5.4, 22, 2.4, 0.8);
        Box(dc, Cloth, 10.4, -7.8, 3, 7.1, 1.2);
    }

    static void Laptop(DrawingContext dc)
    {
        Box(dc, 0xC4CAD4, -5.6, -5.5, 11.2, 4.8, 0.5);
        for (int i = 0; i < 4; i++)
        {
            double a = i * Math.PI / 4, x = Math.Cos(a) * 0.95, y = Math.Sin(a) * 0.95;
            dc.DrawLine(P(0xD97757, 0.36), new Point(-x, -3.1 - y), new Point(x, -3.1 + y));
        }
        Box(dc, 0x99A2AF, -6.9, -0.95, 13.8, 0.95, 0.35);
    }

    static void Book(DrawingContext dc, double t)
    {
        Path(dc, 0xFFFBEF, "M -5.2,-6 L 0,-5.2 L 5.2,-6 L 5.2,-2 L 0,-1.2 L -5.2,-2 Z");
        double flip = Math.Min(1, t % 3 / 0.7) * Math.PI;
        if (flip < Math.PI)
        {
            double x = 5 * Math.Cos(flip), y = -5.6 - 1.5 * Math.Sin(flip);
            Path(dc, 0xF1E9D2, string.Format(CultureInfo.InvariantCulture, "M 0,-5.2 L {0:0.0},{1:0.0} L {0:0.0},-3 L 0,-1.4 Z", x, y));
        }
        Cached(dc, "einband", new Rect(-6.1, -5.3, 12.2, 5.3), c =>
        {
            Path(c, 0xA8433A, "M -5.8,-5 L 0,-4.2 L 0,-0.3 L -5.8,-1.1 Z");
            Path(c, 0xA8433A, "M 5.8,-5 L 0,-4.2 L 0,-0.3 L 5.8,-1.1 Z");
            c.DrawLine(P(0xF2C14E, 0.3), new Point(1.6, -3.3), new Point(4.4, -3.7));
        });
    }

    static void Globe(DrawingContext dc, double x, double y, double t)
    {
        var c = new Point(x, y);
        dc.DrawEllipse(B(0x4AA3DF), null, c, 2.9, 2.9);
        var clip = new EllipseGeometry(c, 2.9, 2.9);
        dc.PushClip(clip);
        for (int i = 0; i < 3; i++)
        {
            double off = (t * 2 + i * 3.4) % 10.2 - 5.1;
            dc.DrawEllipse(B(0x5DBB7B), null, new Point(x + off, y - 0.9 + i * 0.9), 1.5, 1.1);
            dc.DrawEllipse(B(0x5DBB7B), null, new Point(x + off + 0.8, y + 0.2 + i * 0.5), 0.8, 1);
        }
        dc.DrawEllipse(B(0x40FFFFFF), null, new Point(x - 1, y - 1.2), 1, 0.8);
        dc.Pop();
        dc.DrawEllipse(null, P(Ink, 0.24), c, 2.9, 2.9);
    }

    static void Block(DrawingContext dc, double hit)
    {
        Cached(dc, "block", new Rect(9.6, -3.5, 4.4, 3.7), c =>
        {
            Box(c, 0x8B95A1, 9.9, -3.2, 3.8, 3.2, 0.3); Box(c, 0xAEB7C2, 9.9, -3.2, 3.8, 0.8, 0.3);
        });
        double s = (hit - 0.74) / 0.24;
        if (s < 0 || s > 1) return;
        for (int i = 0; i < 5; i++)
        {
            double a = -Math.PI * (0.15 + 0.175 * i), r = 0.8 + 2 * s;
            dc.DrawLine(P(0xF5C026, 0.35), new Point(11.8 + Math.Cos(a) * r, -3.8 + Math.Sin(a) * r), new Point(11.8 + Math.Cos(a) * (r + 0.9), -3.8 + Math.Sin(a) * (r + 0.9)));
        }
    }

    // ---------- Peitsche ----------

    // Zeichnet um den Mauszeiger herum, der im Ursprung liegt.
    public static void DrawWhip(DrawingContext dc, Lash w)
    {
        dc.PushTransform(new MatrixTransform(U, 0, 0, U, -w.Grip.X * U, -w.Grip.Y * U));
        Point[] p = w.Points;
        var strap = new StreamGeometry();
        using (var c = strap.Open())
        {
            c.BeginFigure(p[0], false, false);
            for (int i = 1; i < p.Length - 1; i++) c.QuadraticBezierTo(p[i], p[i] + (p[i + 1] - p[i]) / 2, true, true);
            c.LineTo(p[p.Length - 1], true, true);
        }
        strap.Freeze();
        dc.DrawGeometry(null, P(Ink, 0.85), strap);
        dc.DrawGeometry(null, P(0x8A5A33, 0.45), strap);
        dc.DrawLine(P(Ink, 1.5), w.Grip, w.Top);
        dc.DrawLine(P(0x6B4226, 1.05), w.Grip, w.Top);
        dc.DrawEllipse(B(0xF2C14E), null, w.Top, 0.525, 0.525);
        dc.Pop();
    }

    static void Welt(DrawingContext dc, double side, double strength)
    {
        if (strength <= 0) return;
        uint fade = (uint)(1 + 11 * Math.Min(1, strength)) * 16;
        dc.DrawLine(P(fade << 24 | 0xB3202A, 0.55), new Point(side * 4.6, -4.7), new Point(-side * 1.6, -3.1));
    }

    static void Impact(DrawingContext dc, double side, double age)
    {
        double s = age / 0.3;
        if (s > 1) return;
        for (int i = 0; i < 8; i++)
        {
            double a = i * Math.PI / 4 + 0.3, r = 1 + 2.6 * s, x = side * 2;
            dc.DrawLine(P(0xF5C026, 0.5), new Point(x + Math.Cos(a) * r, -5 + Math.Sin(a) * r), new Point(x + Math.Cos(a) * (r + 1.5), -5 + Math.Sin(a) * (r + 1.5)));
        }
    }

    static void Tears(DrawingContext dc, double age)
    {
        for (int i = 0; i < 6; i++)
        {
            double s = age * 1.5 - i / 2 * 0.35;
            if (s < 0 || s > 1) continue;
            int side = i % 2 == 0 ? -1 : 1;
            dc.DrawEllipse(B(0x7CC4F0), P(Ink, 0.18), new Point(side * (4.6 + 6 * s), -7.5 - 5 * s + 11 * s * s), 0.45, 0.6);
        }
    }

    // ---------- Effekte ----------

    static void Steam(DrawingContext dc, double x, double y, double t)
    {
        for (int i = 0; i < 3; i++)
        {
            double s = (t * 0.45 + i / 3.0) % 1;
            uint fade = (uint)(1 + 10 * Math.Sin(s * Math.PI)) * 16;
            dc.DrawEllipse(B(fade << 24 | 0xE8ECF2), null, new Point(x + 0.6 * Math.Sin(s * 7 + i), y - s * 5), 0.4 + 0.5 * s, 0.4 + 0.5 * s);
        }
    }

    static void Float(DrawingContext dc, string[] glyphs, uint color, double x, double y, double t)
    {
        for (int i = 0; i < 3; i++)
        {
            double s = (t * 0.4 + i / 3.0) % 1;
            Text(dc, glyphs[i % glyphs.Length], color, x + 1.4 * Math.Sin(s * 5 + i), y - s * 8, 2 + 0.9 * s, Math.Sin(s * Math.PI));
        }
    }

    static void Stars(DrawingContext dc, double t)
    {
        for (int i = 0; i < 4; i++)
        {
            double a = t * 4 + i * Math.PI / 2;
            Text(dc, "\u2605", 0xF5C026, 6 * Math.Cos(a), -12.5 + 1.3 * Math.Sin(a), 2.2 + 0.5 * Math.Sin(a), 1);
        }
    }

    static void Confetti(DrawingContext dc, double since)
    {
        double age = since % 2.7;
        for (int i = 0; i < 28; i++)
        {
            double a = (Rand(i) - 0.5) * 2.2, v = 13 + 12 * Rand(i + 50);
            uint fade = (uint)(1 + 15 * (1 - age / 2.7)) * 16 - 1;   // 16 Stufen; eine eigene Ebene je Schnipsel waere teuer
            dc.PushTransform(new TranslateTransform(Math.Sin(a) * v * age * 0.65, -9 - Math.Cos(a) * v * age + 13 * age * age));
            dc.PushTransform(new RotateTransform(age * 400 * (Rand(i + 90) - 0.5) + i * 40));
            dc.DrawRectangle(B(fade << 24 | Party[i % Party.Length]), null, new Rect(-0.45, -0.28, 0.9, 0.56));
            dc.Pop(); dc.Pop();
        }
    }

    static void Bubble(DrawingContext dc, string text, Hat hat)
    {
        double w = Glyphs(text).Bounds.Width * 0.026 + 2.4;
        dc.PushTransform(new TranslateTransform(0, hat == Hat.None ? 4.6 : -0.9));
        Cached(dc, "blase" + text, new Rect(-w / 2 - 0.3, -22.2, w + 0.6, 5.8), c => PaintBubble(c, text, w));
        dc.Pop();
    }

    static void PaintBubble(DrawingContext dc, string text, double w)
    {
        Path(dc, White, "M -0.9,-18.2 L 0,-16.7 L 0.9,-18.2 Z");
        Box(dc, White, -w / 2, -21.9, w, 4, 1.4);
        dc.DrawRectangle(B(White), null, new Rect(-0.75, -18.3, 1.5, 0.45));
        dc.PushTransform(new MatrixTransform(0.026, 0, 0, 0.026, 0, -19.9));
        dc.DrawGeometry(B(Ink), null, Glyphs(text));
        dc.Pop();
    }

    static void ThinkBubble(DrawingContext dc, double t)
    {
        Cached(dc, "denkblase", new Rect(3.1, -20.9, 10, 9.5), c =>
        {
            c.DrawEllipse(B(White), P(Ink, 0.22), new Point(5.6, -12.2), 0.5, 0.5);
            c.DrawEllipse(B(White), P(Ink, 0.22), new Point(6.6, -14.1), 0.8, 0.8);
            Box(c, White, 3.4, -20.6, 9.4, 5, 2.4);
        });
        for (int i = 0; i < 3; i++)
            dc.DrawEllipse(B(0x6B7280), null, new Point(5.7 + i * 2.4, -18.1 - Math.Max(0, Math.Sin(t * 5 - i * 0.9)) * 0.9), 0.65, 0.65);
    }

    // ---------- Werkzeug ----------

    // Ein gehobener Arm streckt sich, sonst verschwaende er vor dem breiten Koerper.
    static double Reach(double raise) { return Math.Max(0, raise) / 60 * 1.9; }
    // Unveraenderliche Teile werden einmal in etwa doppelter Aufloesung gemalt und danach als Bild eingesetzt.
    static void Cached(DrawingContext dc, string key, Rect area, Action<DrawingContext> paint, double px = 18)
    {
        ImageSource image;
        if (!images.TryGetValue(key, out image))
        {
            var v = new DrawingVisual();
            using (var c = v.RenderOpen()) { c.PushTransform(new MatrixTransform(px, 0, 0, px, -area.X * px, -area.Y * px)); paint(c); }
            var b = new RenderTargetBitmap((int)Math.Ceiling(area.Width * px), (int)Math.Ceiling(area.Height * px), 96, 96, PixelFormats.Pbgra32);
            b.Render(v);
            b.Freeze();
            images[key] = image = b;
        }
        dc.DrawImage(image, new Rect(area.X, area.Y, image.Width / px, image.Height / px));
    }

    static double Smooth(double s) { s = Math.Max(0, Math.Min(1, s)); return s * s * (3 - 2 * s); }
    static double Rand(int i) { double s = Math.Sin(i * 12.9898 + 4.1) * 43758.5453; return s - Math.Floor(s); }
    static Color Mix(Color a, Color b, double k)
    {
        return Color.FromRgb((byte)(a.R + (b.R - a.R) * k), (byte)(a.G + (b.G - a.G) * k), (byte)(a.B + (b.B - a.B) * k));
    }

    static void Box(DrawingContext dc, uint c, double x, double y, double w, double h, double r)
    {
        dc.DrawRoundedRectangle(B(c), P(Ink, 0.22), new Rect(x, y, w, h), r, r);
    }

    static void Path(DrawingContext dc, uint c, string data) { dc.DrawGeometry(B(c), P(Ink, 0.22), Shape(data)); }

    // Heller Text mit dunklem Rand, damit er auf jedem Hintergrund lesbar bleibt.
    static void Text(DrawingContext dc, string s, uint c, double x, double y, double size, double opacity)
    {
        int level = (int)Math.Round(12 * Math.Max(0, Math.Min(1, opacity)));   // 12 Stufen Transparenz, je ein fertiges Bild
        if (level == 0) return;
        Rect area = Glyphs(s).Bounds;
        area.Inflate(13, 13);
        dc.PushTransform(new MatrixTransform(size / 100, 0, 0, size / 100, x, y));
        Cached(dc, "text" + s + c + "/" + level, area, g =>
        {
            g.PushOpacity(level / 12.0);
            g.DrawGeometry(null, P(Ink, 22), Glyphs(s));
            g.DrawGeometry(B(c), null, Glyphs(s));
            g.Pop();
        }, 0.6);
        dc.Pop();
    }

    static readonly Dictionary<string, ImageSource> images = new Dictionary<string, ImageSource>();
    static readonly Dictionary<uint, Brush> brushes = new Dictionary<uint, Brush>();
    static readonly Dictionary<ulong, Pen> pens = new Dictionary<ulong, Pen>();
    static readonly Dictionary<string, Geometry> glyphs = new Dictionary<string, Geometry>();
    static readonly Dictionary<string, Geometry> shapes = new Dictionary<string, Geometry>();

    // 0xRRGGBB deckend oder 0xAARRGGBB
    static Brush B(uint c)
    {
        Brush b;
        if (brushes.TryGetValue(c, out b)) return b;
        byte a = (byte)(c >> 24);
        b = new SolidColorBrush(Color.FromArgb(a == 0 ? (byte)255 : a, (byte)(c >> 16), (byte)(c >> 8), (byte)c));
        b.Freeze();
        return brushes[c] = b;
    }

    static Pen P(uint c, double w)
    {
        ulong key = (ulong)c << 32 | (uint)(w * 1000);
        Pen p;
        if (pens.TryGetValue(key, out p)) return p;
        p = new Pen(B(c), w) { LineJoin = PenLineJoin.Round, StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round };
        p.Freeze();
        return pens[key] = p;
    }

    static Geometry Shape(string data)
    {
        Geometry g;
        if (shapes.TryGetValue(data, out g)) return g;
        g = Geometry.Parse(data);
        g.Freeze();
        return shapes[data] = g;
    }

    // Schriftzug mit 100 Einheiten Hoehe, um den Ursprung zentriert.
    static Geometry Glyphs(string s)
    {
        Geometry g;
        if (glyphs.TryGetValue(s, out g)) return g;
        var face = new Typeface(new FontFamily("Segoe UI, Segoe UI Symbol"), FontStyles.Normal, FontWeights.Bold, FontStretches.Normal);
#pragma warning disable 618
        g = new FormattedText(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, face, 100, Brushes.Black).BuildGeometry(new Point());
#pragma warning restore 618
        Rect b = g.Bounds;
        g = g.Clone();
        g.Transform = new TranslateTransform(-b.X - b.Width / 2, -b.Y - b.Height / 2);
        g.Freeze();
        return glyphs[s] = g;
    }
}
