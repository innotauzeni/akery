# Builds the store-listing images from the raw app renders.
#   1) flutter test tool/store_screenshots/capture_test.dart     (renders the real screens)
#   2) powershell -ExecutionPolicy Bypass -File tool/store_screenshots/compose.ps1
# Output: store-listing/apkpure/{icon_512.png, feature_graphic_1024x500.png, screenshots/*.png}
Add-Type -AssemblyName System.Drawing
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;

public static class Store
{
    static readonly Color Purple = ColorTranslator.FromHtml("#520283");
    static readonly Color Deep = ColorTranslator.FromHtml("#3A0163");
    static readonly Color Gold = ColorTranslator.FromHtml("#F5C518");

    static GraphicsPath Round(RectangleF r, float rad)
    {
        var p = new GraphicsPath();
        float d = rad * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    static Graphics Open(Bitmap b)
    {
        var g = Graphics.FromImage(b);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        return g;
    }

    static void Background(Graphics g, int w, int h)
    {
        using (var br = new LinearGradientBrush(new Rectangle(0, 0, w, h), Purple, Deep, 90f))
            g.FillRectangle(br, 0, 0, w, h);
    }

    /// A phone: dark rounded frame with the screen inside. Bleeds off the canvas bottom when it is taller.
    static void Phone(Graphics g, Bitmap shot, float x, float y, float screenW)
    {
        float scale = screenW / shot.Width;
        float screenH = shot.Height * scale;
        float bez = Math.Max(6f, screenW * 0.022f);
        float rad = screenW * 0.115f;
        var frame = new RectangleF(x - bez, y - bez, screenW + 2 * bez, screenH + 2 * bez);
        var screen = new RectangleF(x, y, screenW, screenH);

        using (var sh = new SolidBrush(Color.FromArgb(80, 0, 0, 0)))
        using (var p = Round(new RectangleF(frame.X, frame.Y + screenW * 0.03f, frame.Width, frame.Height), rad))
            g.FillPath(sh, p);
        using (var fr = new SolidBrush(ColorTranslator.FromHtml("#150B20")))
        using (var p = Round(frame, rad))
            g.FillPath(fr, p);
        using (var rim = new Pen(Color.FromArgb(90, 255, 255, 255), 1.5f))
        using (var p = Round(frame, rad))
            g.DrawPath(rim, p);
        using (var clip = Round(screen, rad - bez * 0.6f))
        {
            g.SetClip(clip);
            g.DrawImage(shot, screen);
            g.ResetClip();
        }
    }

    static Font Fit(Graphics g, string text, string family, FontStyle style, float start, float maxW)
    {
        float s = start;
        while (s > 20)
        {
            var f = new Font(family, s, style, GraphicsUnit.Pixel);
            if (g.MeasureString(text, f).Width <= maxW) return f;
            f.Dispose();
            s -= 2;
        }
        return new Font(family, 20, style, GraphicsUnit.Pixel);
    }

    public static void Icon(string src, string dest)
    {
        using (var img = new Bitmap(src))
        using (var bmp = new Bitmap(512, 512, PixelFormat.Format24bppRgb))
        using (var g = Open(bmp))
        {
            g.DrawImage(img, 0, 0, 512, 512);
            bmp.Save(dest, ImageFormat.Png);
        }
    }

    public static void Screenshot(string rawPath, string dest, string headline, string sub)
    {
        const int W = 1080, H = 1920;
        using (var shot = new Bitmap(rawPath))
        using (var bmp = new Bitmap(W, H, PixelFormat.Format24bppRgb))
        using (var g = Open(bmp))
        {
            Background(g, W, H);
            // soft gold glow behind the phone
            using (var path = new GraphicsPath())
            {
                path.AddEllipse(-200, 700, W + 400, 1500);
                using (var pg = new PathGradientBrush(path))
                {
                    pg.CenterColor = Color.FromArgb(60, 245, 197, 24);
                    pg.SurroundColors = new[] { Color.FromArgb(0, 245, 197, 24) };
                    g.FillPath(pg, path);
                }
            }

            var center = new StringFormat { Alignment = StringAlignment.Center, Trimming = StringTrimming.Word };
            using (var hf = Fit(g, headline, "Segoe UI", FontStyle.Bold, 84, 940))
            using (var sf = new Font("Segoe UI", 40, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var gold = new SolidBrush(Gold))
            using (var white = new SolidBrush(Color.FromArgb(235, 255, 255, 255)))
            {
                g.DrawString(headline, hf, gold, new RectangleF(70, 96, 940, 120), center);
                g.DrawString(sub, sf, white, new RectangleF(90, 96 + hf.Height + 26, 900, 130), center);
            }

            float screenW = 800;
            Phone(g, shot, (W - screenW) / 2f, 420, screenW);
            bmp.Save(dest, ImageFormat.Png);
        }
    }

    /// A crop of the logo whose edges fade to transparent, so it blends into any background.
    static Bitmap Feathered(Bitmap src, Rectangle crop, int w, int h, int feather)
    {
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (var g = Open(bmp))
            g.DrawImage(src, new Rectangle(0, 0, w, h), crop, GraphicsUnit.Pixel);
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                double d = Math.Min(Math.Min(x, w - 1 - x), Math.Min(y, h - 1 - y));
                double a = Math.Max(0, Math.Min(1, d / feather));
                a = a * a * (3 - 2 * a);
                Color c = bmp.GetPixel(x, y);
                bmp.SetPixel(x, y, Color.FromArgb((int)(255 * a), c.R, c.G, c.B));
            }
        }
        return bmp;
    }

    public static void Feature(string icon, string shot1, string shot2, string dest)
    {
        const int W = 1024, H = 500;
        using (var logo = new Bitmap(icon))
        using (var s1 = new Bitmap(shot1))
        using (var s2 = new Bitmap(shot2))
        using (var bmp = new Bitmap(W, H, PixelFormat.Format24bppRgb))
        using (var g = Open(bmp))
        {
            // flat brand purple on the left (so the logo blends in), deepening to the right
            using (var br = new LinearGradientBrush(new Rectangle(0, 0, W, H), Purple, Deep, 0f))
            {
                var blend = new ColorBlend(3)
                {
                    Colors = new[] { Purple, Purple, Deep },
                    Positions = new[] { 0f, 0.45f, 1f }
                };
                br.InterpolationColors = blend;
                g.FillRectangle(br, 0, 0, W, H);
            }

            // logo
            using (var wordmark = Feathered(logo, new Rectangle(20, 250, 984, 540), 500, 274, 70))
                g.DrawImage(wordmark, 18, 30, 500, 274);

            using (var tf = new Font("Segoe UI", 34, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var sf = new Font("Segoe UI", 25, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var gold = new SolidBrush(Gold))
            using (var white = new SolidBrush(Color.FromArgb(235, 255, 255, 255)))
            {
                g.DrawString("Run your shop. Even offline.", tf, gold, new RectangleF(44, 318, 480, 50));
                g.DrawString(string.Format("Stock {0} Sales {0} Profit {0} Customer credit", (char)0x2022), sf, white, new RectangleF(44, 366, 480, 36));
                g.DrawString(string.Format("Reminders {0} Reports {0} Backup", (char)0x2022), sf, white, new RectangleF(44, 398, 480, 36));
            }

            Phone(g, s1, 560, 56, 190);
            Phone(g, s2, 792, 92, 190);
            bmp.Save(dest, ImageFormat.Png);
        }
    }
}
"@

$out = Join-Path $root 'store-listing\apkpure'
$raw = Join-Path $out 'raw'
$shots = Join-Path $out 'screenshots'
New-Item -ItemType Directory -Force -Path $shots | Out-Null

[Store]::Icon((Join-Path $root 'assets\icon.png'), (Join-Path $out 'icon_512.png'))

$items = @(
  @('01_dashboard.png', '01_dashboard_your_whole_shop.png',   'Your whole shop on one screen',   'Sales, profit, cash and who owes you - every day.'),
  @('02_sell.png',      '02_sell_in_seconds.png',             'Sell in seconds',                 'Tap products. Cash, credit or part payment.'),
  @('03_receipt.png',   '03_receipts_on_whatsapp.png',        'Receipts on WhatsApp',            'Send by WhatsApp, SMS or email in one tap.'),
  @('04_customers.png', '04_customer_credit.png',             'Know who owes you',               'Overdue customers and polite one-tap reminders.'),
  @('05_stock.png',     '05_stock_control.png',               'Always know your stock',          'Stock entry, stock take and low-stock alerts.'),
  @('06_reports.png',   '06_reports.png',                     'Reports you can share',           'Daily sales, profit and debtors - as files or CSV.'),
  @('07_backup.png',    '07_works_offline_safe_backup.png',   'Works offline. Data stays safe.', 'Back up and restore in seconds, even on a new phone.')
)
foreach ($i in $items) {
  [Store]::Screenshot((Join-Path $raw $i[0]), (Join-Path $shots $i[1]), $i[2], $i[3])
}

[Store]::Feature((Join-Path $root 'assets\icon.png'), (Join-Path $raw '01_dashboard.png'), (Join-Path $raw '02_sell.png'), (Join-Path $out 'feature_graphic_1024x500.png'))
Write-Host "Done: $out"
