// Peitsche und Streicheln: reine Rechnung ohne Fenster, damit Check.cs sie pruefen kann.
// Einheiten sind Figur-Pixel, y nach unten. Gleiche Rechnung wie mac/Tools.swift.
using System;
using System.Linq;
using System.Windows;

// Stiel in der Hand plus Riemen aus Punkten, die der Mausbewegung mit Schwung folgen.
class Lash
{
    const int Parts = 21;
    const double Link = 1, Stick = 3.4;
    const double HitSpeed = 110;                             // Figur-Pixel je Sekunde; langsames Darueberfahren tut nicht weh
    public const double Reach = Stick + Parts * Link;        // weiter kommt die Spitze nicht vom Mauszeiger weg

    public readonly Point[] Points = new Point[Parts];
    readonly Vector[] speed = new Vector[Parts];
    double angle = -0.35;

    public Point Grip { get; private set; }
    public Point Top { get { return new Point(Grip.X + Stick * Math.Sin(angle), Grip.Y - Stick * Math.Cos(angle)); } }
    public bool Moving { get { return speed.Any(v => v.Length > 1); } }

    public Lash(Point grip)
    {
        Grip = grip;
        for (int i = 0; i < Parts; i++) Points[i] = new Point(grip.X, grip.Y - Stick + i * Link);
    }

    // Liefert die Richtung des Schlags (1 = nach rechts, -1 = nach links), wenn der Riemen schnell genug durch den Koerper zieht, sonst 0.
    public int Move(Point target, double dt, Rect body)
    {
        if (dt <= 0) return 0;
        int steps = (int)Math.Ceiling(dt / 0.004), hit = 0;
        double h = dt / steps, keep = Math.Exp(-h * 2);
        Point from = Grip;
        Vector way = target - from;
        double aim = Math.Max(-1.3, Math.Min(1.3, -0.35 + way.X / dt * 0.006));
        for (int step = 1; step <= steps; step++)
        {
            Grip = from + way * step / steps;
            angle += (aim - angle) * (1 - Math.Exp(-h * 18));

            var before = (Point[])Points.Clone();
            for (int i = 1; i < Parts; i++) Points[i] += (speed[i] * keep + new Vector(0, 110 * h)) * h;
            Points[0] = Top;
            for (int round = 0; round < 20; round++)
                for (int i = 1; i < Parts; i++)
                {
                    Vector d = Points[i] - Points[i - 1];
                    double length = Math.Max(0.001, d.Length);
                    d *= (length - Link) / length / (i == 1 ? 1 : 2);
                    Points[i] -= d;
                    if (i > 1) Points[i - 1] += d;
                }
            for (int i = 0; i < Parts; i++)
            {
                speed[i] = (Points[i] - before[i]) / h;
                if (body.Contains(Points[i]) && speed[i].Length > HitSpeed) hit = speed[i].X < 0 ? -1 : 1;
            }
        }
        return hit;
    }
}

// Reiben auf der Figur sammelt Weg an, Stillhalten baut ihn ab.
class Rub
{
    Point? last;
    double way;

    public bool Move(Point p, double dt, Rect body)
    {
        double d = last.HasValue ? (p - last.Value).Length : 0;
        last = p;
        way = Math.Min(30, way * Math.Exp(-dt * 2) + (body.Contains(p) ? d : 0));
        return way > 14 && body.Contains(p);
    }
}
