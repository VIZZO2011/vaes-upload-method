// 2>nul||@goto :setup
/*
:setup
@echo off
set "OUT=%LOCALAPPDATA%\VaesUploadMethod"
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%OUT%" mkdir "%OUT%"
echo Building your app...
"%CSC%" /nologo /langversion:5 /target:winexe /out:"%OUT%\TikTokOptimizer.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll "%~f0"
if errorlevel 1 (echo Build failed, copy the text above. & pause & exit /b 1)
where ffmpeg >nul 2>&1 || (echo Installing FFmpeg, which the app needs... & winget install -e --id Gyan.FFmpeg)
powershell -NoProfile -Command "$s=(New-Object -ComObject WScript.Shell).CreateShortcut([Environment]::GetFolderPath('Desktop')+'\Vaes Upload Method.lnk');$s.TargetPath=$env:LOCALAPPDATA+'\VaesUploadMethod\TikTokOptimizer.exe';$s.Save()"
explorer "%OUT%\TikTokOptimizer.exe"
exit /b
*/
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Globalization;
using System.IO;
using System.Net;
using System.Reflection;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
[assembly: AssemblyVersion("1.7.0.0")]

class App : Form {
    const string Url = "https://github.com/VIZZO2011/vaes-upload-method/releases/latest/download/TikTokOptimizer.exe";
    static Color Ink = Color.FromArgb(40,44,54), Night = Color.FromArgb(16,18,24);
    string file, status = "drop a video in";
    double progress; Process proc; volatile bool busy, cancelled;
    float tick; bool over; Point mouse, grab; Random rng = new Random(); PointF[] stars = new PointF[24];
    float[] glow = new float[3];
    int page, sharpSel = 1, shrinkSel = 0; float navY = 110, burst; Image thumb; string result;
    List<string> history = new List<string>();
    static string Log { get { return Path.Combine(Application.StartupPath, "history.txt"); } }
    Rectangle[] btn = { new Rectangle(40,372,215,58), new Rectangle(265,372,215,58), new Rectangle(160,440,200,46) };
    Rectangle min = new Rectangle(436,8,34,28), shut = new Rectangle(476,8,34,28), drop = new Rectangle(40,108,440,200);

    App() {
        Text = "Vaes Upload Method"; ClientSize = new Size(680,500); FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.CenterScreen; DoubleBuffered = true; AllowDrop = true; Opacity = 0;
        for (int i = 0; i < stars.Length; i++) stars[i] = new PointF(rng.Next(680), rng.Next(500));
        try { if (File.Exists(Log)) history.AddRange(File.ReadAllLines(Log)); } catch {}
        DragEnter += (s,e) => { if (e.Data.GetDataPresent(DataFormats.FileDrop)) { e.Effect = DragDropEffects.Copy; over = true; } };
        DragLeave += (s,e) => over = false;
        DragDrop += (s,e) => { over = false; Pick(((string[])e.Data.GetData(DataFormats.FileDrop))[0]); };
        MouseDown += (s,e) => grab = e.Y < 90 ? e.Location : Point.Empty;
        MouseUp += (s,e) => grab = Point.Empty;
        MouseMove += (s,e) => {
            mouse = new Point(e.X - 160, e.Y);
            if (e.Button == MouseButtons.Left && grab != Point.Empty) Location = new Point(Left + e.X - grab.X, Top + e.Y - grab.Y);
        };
        MouseClick += (s,e) => {
            var m = new Point(e.X - 160, e.Y);
            if (m.X < 0) { for (int i = 0; i < 3; i++) if (e.Y >= 110 + i * 56 && e.Y < 154 + i * 56) page = i; return; }
            if (shut.Contains(m)) Close();
            else if (min.Contains(m)) WindowState = FormWindowState.Minimized;
            else if (page == 1 && !busy) { for (int i = 0; i < 3; i++) { if (Chip(i,150).Contains(m)) sharpSel = i; if (Chip(i,270).Contains(m)) shrinkSel = i; } }
            else if (page != 0) return;
            else if (btn[2].Contains(m)) { if (busy) Kill(); else if (result != null) Process.Start("explorer.exe", "/select,\"" + result + "\""); }
            else if (busy) return;
            else if (btn[0].Contains(m)) Start(false);
            else if (btn[1].Contains(m)) Start(true);
            else if (drop.Contains(m)) {
                var d = new OpenFileDialog { Filter = "Video|*.mp4;*.mov;*.mkv;*.avi;*.webm" };
                if (d.ShowDialog() == DialogResult.OK) Pick(d.FileName);
            }
        };
        var t = new System.Windows.Forms.Timer { Interval = 25 };
        t.Tick += delegate {
            tick += 0.04f; if (Opacity < 1) Opacity += 0.06;
            for (int i = 0; i < 3; i++) glow[i] += ((btn[i].Contains(mouse) ? 1 : 0) - glow[i]) * .2f;
            for (int i = 0; i < stars.Length; i++) stars[i] = new PointF(stars[i].X, (stars[i].Y + 500 - .3f - i % 3 * .25f) % 500);
            navY += (110 + page * 56 - navY) * .25f; burst = Math.Max(0, burst - .012f);
            Invalidate();
        };
        t.Start();
        FormClosing += delegate { Kill(); };
        Shown += delegate { new Thread(Update_) { IsBackground = true }.Start(); };
    }
    void Pick(string f) {
        if (busy) return;
        file = f; progress = 0; page = 0; result = null; thumb = null; status = "ready when you are";
        new Thread(() => {
            try {
                string png = Path.Combine(Path.GetTempPath(), "vaes_" + Guid.NewGuid().ToString("N") + ".png");
                using (var q = Process.Start(new ProcessStartInfo(Ffmpeg(), "-ss 0.5 -i \"" + f + "\" -frames:v 1 -vf scale=440:-2 \"" + png + "\"") { UseShellExecute = false, CreateNoWindow = true })) q.WaitForExit();
                Image img; using (var m = new MemoryStream(File.ReadAllBytes(png))) img = new Bitmap(Image.FromStream(m));
                File.Delete(png);
                BeginInvoke((Action)(() => { if (file == f) thumb = img; }));
            } catch {}
        }) { IsBackground = true }.Start();
    }
    static Rectangle Chip(int i, int y) { return new Rectangle(40 + i * 150, y, 140, 46); }
    void Pill(Graphics g, RectangleF r, string text, bool on) {
        using (var path = Round(r, 22))
        using (Brush b = on ? (Brush)Chrome(r) : new SolidBrush(Ink)) g.FillPath(b, path);
        Words(g, text, 11, on ? Brushes.Black : Brushes.Gainsboro, r);
    }
    void Pages(Graphics g) {
        if (page == 1) {
            Words(g, "how sharp?", 13, Brushes.Silver, new RectangleF(0,108,520,34));
            Words(g, "how much smaller? (at least)", 13, Brushes.Silver, new RectangleF(0,228,520,34));
            string[] a = { "light", "medium", "strong" }, b = { "15%", "30%", "50%" };
            for (int i = 0; i < 3; i++) { Pill(g, Chip(i,150), a[i], i == sharpSel); Pill(g, Chip(i,270), b[i], i == shrinkSel); }
            Words(g, "smaller files lose more detail", 10, Brushes.Gray, new RectangleF(0,330,520,30));
        } else {
            if (history.Count == 0) Words(g, "finished videos show up here", 12, Brushes.Gray, new RectangleF(0,200,520,40));
            for (int i = 0; i < Math.Min(7, history.Count); i++) Pill(g, new RectangleF(30,108 + i * 52,460,42), history[history.Count - 1 - i], false);
        }
    }
    void Done(string dst, long before, long after) {
        BeginInvoke((Action)(() => {
            result = dst; burst = 1;
            history.Add(string.Format("{0}   {1:0.0} > {2:0.0} MB", Path.GetFileName(dst), before / 1048576.0, after / 1048576.0));
            try { File.WriteAllLines(Log, history.ToArray()); } catch {}
        }));
    }
    void Kill() { cancelled = true; try { if (proc != null) proc.Kill(); } catch {} }
    void Say(string s) { try { BeginInvoke((Action)(() => status = s)); } catch {} }

    static GraphicsPath Round(RectangleF r, float d) {
        var p = new GraphicsPath();
        p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure(); return p;
    }
    // banded silver gradient = the chrome look
    static LinearGradientBrush Chrome(RectangleF r) {
        var b = new LinearGradientBrush(r, Color.White, Color.Gray, 90f);
        b.InterpolationColors = new ColorBlend {
            Colors = new[] { Color.White, Color.FromArgb(190,198,212), Color.FromArgb(105,114,134), Color.FromArgb(232,238,248), Color.FromArgb(150,158,176) },
            Positions = new[] { 0f, .42f, .52f, .8f, 1f } };
        return b;
    }
    void Words(Graphics g, string s, float size, Brush b, RectangleF r) {
        using (var f = new Font("Segoe UI", size, FontStyle.Bold))
            g.DrawString(s, f, b, r, new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center, Trimming = StringTrimming.EllipsisCharacter });
    }
    protected override void OnPaint(PaintEventArgs e) {
        var g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
        g.Clear(Night);
        for (int w = 0; w < 3; w++) {
            var pts = new List<PointF> { new PointF(0,500) };
            for (int x = 0; x <= 700; x += 20) pts.Add(new PointF(x, 430 + w * 22 + (float)Math.Sin(x * .012 + tick * (1 + w * .4) + w * 2) * 18));
            pts.Add(new PointF(700,500));
            using (var b = new SolidBrush(Color.FromArgb(28 + w * 8, 180,195,230))) g.FillPolygon(b, pts.ToArray());
        }
        for (int i = 0; i < stars.Length; i++) {
            float x = stars[i].X, y = stars[i].Y, z = 2 + 3 * (float)Math.Abs(Math.Sin(tick + i));
            using (var p = new Pen(Color.FromArgb(120,200,215,255))) { g.DrawLine(p, x - z, y, x + z, y); g.DrawLine(p, x, y - z, x, y + z); }
        }
        using (var b = new SolidBrush(Color.FromArgb(200,26,29,39))) g.FillRectangle(b, 0, 0, 160, 500);
        using (var path = Round(new RectangleF(12,navY,136,44), 20))
        using (var c = Chrome(new RectangleF(12,navY,136,44))) g.FillPath(c, path);
        string[] tabs = { "home", "settings", "history" };
        for (int i = 0; i < 3; i++) Words(g, tabs[i], 12, i == page ? Brushes.Black : Brushes.Silver, new RectangleF(12,110 + i * 56,136,44));
        using (var c = Chrome(new RectangleF(0,28,160,60))) Words(g, "VAES", 22, c, new RectangleF(0,28,160,60));
        g.TranslateTransform(160, 0);
        var title = new RectangleF(0,36,520,56);
        using (var c = Chrome(title)) Words(g, page == 0 ? "UPLOAD METHOD" : page == 1 ? "SETTINGS" : "HISTORY", 23, c, title);
        Words(g, "\u2013", 12, Brushes.Silver, min); Words(g, "\u2715", 11, Brushes.Silver, shut);
        if (page != 0) { Pages(g); return; }
        using (var path = Round(drop, 28))
        using (var fill = new SolidBrush(over ? Color.FromArgb(52,62,90) : Color.FromArgb(28,32,42)))
        using (var rim = Chrome(drop))
        using (var pen = new Pen(rim, over ? 6 : 3)) {
            g.FillPath(fill, path); g.DrawPath(pen, path);
        }
        if (busy) {
            using (var p = new Pen(Ink, 10)) g.DrawEllipse(p, 195, 135, 130, 130);
            using (var p = new Pen(Color.FromArgb(215,224,242), 10) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
                g.DrawArc(p, 195, 135, 130, 130, -90, (float)(360 * progress));
                g.DrawArc(p, 180, 120, 160, 160, tick * 130 % 360, 40);
            }
            Words(g, (int)(progress * 100) + "%", 24, Brushes.White, new RectangleF(195,135,130,130));
        } else if (thumb != null) {
            using (var clip = Round(drop, 28)) g.SetClip(clip);
            float k = Math.Max(440f / thumb.Width, 200f / thumb.Height);
            g.DrawImage(thumb, 260 - thumb.Width * k / 2, 208 - thumb.Height * k / 2, thumb.Width * k, thumb.Height * k);
            using (var b = new SolidBrush(Color.FromArgb(190,16,18,24))) g.FillRectangle(b, 40, 268, 440, 40);
            Words(g, Path.GetFileName(file), 11, Brushes.White, new RectangleF(50,272,420,30));
            g.ResetClip();
        } else
            Words(g, file == null ? "drop a video here\nor click to browse" : Path.GetFileName(file), 13, Brushes.Gainsboro, new RectangleF(55,120,410,175));
        Words(g, status, 11, Brushes.Silver, new RectangleF(20,314,480,30));
        using (var p = Round(new RectangleF(40,350,440,8), 8)) {
            using (var b = new SolidBrush(Ink)) g.FillPath(b, p);
            g.SetClip(p);
            var bar = new RectangleF(40,350,(float)(440 * progress),8);
            using (var b = new SolidBrush(Color.Silver)) g.FillRectangle(b, bar);
            g.IntersectClip(bar);
            g.FillRectangle(Brushes.White, 40 + tick * 160 % 500 - 60, 350, 40, 8);
            g.ResetClip();
        }
        string[] names = { "make it sharp", "sharp + 120 fps", "cancel" };
        for (int i = 0; i < 3; i++) {
            if (i == 2 ? !busy && result == null : busy) continue;
            names[2] = busy ? "cancel" : "show in folder";
            var r = (RectangleF)btn[i]; r.Inflate(glow[i] * 4, glow[i] * 2);
            using (var path = Round(r, 26))
            using (var c = Chrome(r)) {
                g.FillPath(c, path);
                g.SetClip(path);
                using (var shine = new SolidBrush(Color.FromArgb((int)(60 + 100 * glow[i]),255,255,255))) {
                    float x = r.X - 80 + (tick * 110 + i * 90) % 520;
                    g.FillPolygon(shine, new[] { new PointF(x + 20, r.Y), new PointF(x + 45, r.Y), new PointF(x + 25, r.Bottom), new PointF(x, r.Bottom) });
                }
                g.ResetClip();
            }
            using (var ink = new SolidBrush(Night)) Words(g, names[i], 13, ink, r);
        }
        if (burst > 0) for (int i = 0; i < 70; i++) {
            float age = 1 - burst, v = 120 + i * 37 % 230;
            float x = 260 + (float)Math.Cos(i * 2.4) * v * age * 1.5f, y = 220 + (float)Math.Sin(i * 2.4) * v * age + 260 * age * age;
            using (var b = new SolidBrush(Color.FromArgb((int)(255 * burst), i % 3 == 0 ? Color.White : i % 3 == 1 ? Color.Silver : Color.LightSteelBlue))) g.FillRectangle(b, x, y, 7, 7);
        }
    }

    void Start(bool hi) {
        if (file == null || busy) return;
        busy = true; cancelled = false; progress = 0;
        string src = file;
        status = hi ? "warming up... 120 fps can take many minutes" : "warming up...";
        new Thread(() => {
            try { Encode(src, hi); } catch (Exception ex) { Fail(ex.Message); }
            busy = false;
        }) { IsBackground = true }.Start();
    }
    Stopwatch clock; string tail = "";
    static string Ffmpeg() {
        string all = Application.StartupPath;
        foreach (EnvironmentVariableTarget t in Enum.GetValues(typeof(EnvironmentVariableTarget))) all += ";" + Environment.GetEnvironmentVariable("PATH", t);
        all += ";" + Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData) + @"\Microsoft\WinGet\Links";
        foreach (var d in all.Split(';')) { string p = d.Trim().Trim('"') + @"\ffmpeg.exe"; if (File.Exists(p)) return p; }
        throw new Exception("FFmpeg wasn't found. If it was just installed, restart your PC. If not, run Install-Vaes again.");
    }
    void Fail(string s) { Say("something went wrong"); MessageBox.Show(s, "Vaes - please screenshot this"); }
    static double Secs(Match m) { return TimeSpan.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture).TotalSeconds; }
    int Run(string args, Action<string> line) {
        tail = ""; proc = Process.Start(new ProcessStartInfo(Ffmpeg(), args) { UseShellExecute = false, CreateNoWindow = true, RedirectStandardError = true });
        string s; while ((s = proc.StandardError.ReadLine()) != null) { tail = s.Contains("time=") ? tail : tail + s + "\n"; if (tail.Length > 900) tail = tail.Substring(tail.Length - 900); line(s); }
        proc.WaitForExit(); return proc.ExitCode;
    }
    void Encode(string src, bool hi) {
        string stem = Path.Combine(Path.GetDirectoryName(src), Path.GetFileNameWithoutExtension(src) + (hi ? "_vaes_120fps" : "_vaes_sharp"));
        string dst = stem + ".mp4";
        if (File.Exists(dst)) { Say("that file already exists - move it first"); return; }
        double dur = 0, audio = 0;
        Run("-hide_banner -i \"" + src + "\"", s => {
            var d = Regex.Match(s, @"Duration: (\d+:\d+:\d+\.\d+)"); if (d.Success) dur = Secs(d);
            var a = Regex.Match(s, @"Audio:.* (\d+) kb/s"); if (a.Success) audio += double.Parse(a.Groups[1].Value);
        });
        if (dur <= 0) { Fail("Couldn't read that video.\n\n" + tail); return; }
        long size = new FileInfo(src).Length;
        double cap = size * 8 / dur / 1000 * new[] { 0.82, 0.67, 0.47 }[shrinkSel] - (audio > 0 ? audio : 192);   // video kb/s that fits the original size
        string ext = Path.GetExtension(src).ToLower();
        string acodec = ext == ".mp4" || ext == ".mov" ? "copy" : "aac -b:a 192k";
        string vf = "-vf \"hqdn3d=1.5:1.5:3:3,unsharp=5:5:" + new[] { "0.4", "0.7", "1.2" }[sharpSel] + ":5:5:0" + (hi ? ",minterpolate=fps=120:mi_mode=mci:mc_mode=obmc:me_mode=bidir:me=epzs:search_param=16:vsbmc=0" : "") + "\" ";
        string temp = Path.Combine(Path.GetDirectoryName(src), Guid.NewGuid().ToString("N") + ".vaes-temp.mp4");
        try {
            for (int attempt = 0; attempt < (hi ? 3 : 2) && !cancelled; attempt++, cap *= 0.8) {
                int kb = (int)Math.Max(cap, 100);
                clock = Stopwatch.StartNew();
                int code = Run("-hide_banner -n -i \"" + src + "\" -map 0:v:0 -map 0:a? -map_metadata 0 " + vf +
                    "-c:v libx265 -preset medium -crf 18 -maxrate " + kb + "k -bufsize " + kb + "k -pix_fmt yuv420p -tag:v hvc1 -c:a " +
                    acodec + " -movflags +faststart \"" + temp + "\"", s => {
                        var m = Regex.Match(s, @"time=(\d+:\d+:\d+\.\d+)"); if (!m.Success) return;
                        progress = Math.Min(1, Secs(m) / dur); Say("growing... " + (int)(progress * 100) + "%" + (progress > 0.01 ? " - about " + Math.Ceiling(clock.Elapsed.TotalMinutes * (1 - progress) / progress) + " min left" : ""));
                    });
                if (cancelled || code != 0) { if (cancelled) Say("cancelled"); else Fail("FFmpeg failed (code " + code + ")\n\n" + tail); return; }
                long now = new FileInfo(temp).Length;
                long currentSize = new FileInfo(src).Length;
                if (now > 0 && now < size && now < currentSize && now <= Math.Min(size, currentSize) * new[] { 0.85, 0.70, 0.50 }[shrinkSel]) {
                    File.Move(temp, dst);
                    progress = 1; Done(dst, currentSize, now);
                    Say(string.Format("done! {0:0.0} MB -> {1:0.0} MB", currentSize / 1048576.0, now / 1048576.0)); return;
                }
                File.Delete(temp);
            }
            if (cancelled) return;
            if (hi) { Say("can't fit 120 fps into that size"); return; }
            progress = 0; Say("can't get it any smaller - left it alone");
        } finally { if (File.Exists(temp)) File.Delete(temp); }
    }

    void Update_() {
        string me = Application.ExecutablePath, fresh = me + "." + Guid.NewGuid().ToString("N") + ".new", old = me + ".old";
        try {
            Say("checking for updates...");
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072;
            using (var w = new WebClient()) { w.Proxy = WebRequest.DefaultWebProxy; w.DownloadFile(Url, fresh); }
            if (AssemblyName.GetAssemblyName(fresh).Version <= Assembly.GetExecutingAssembly().GetName().Version) {
                File.Delete(fresh); Say("drop a video in"); return;
            }
            BeginInvoke((Action)(() => {
                try {
                    if (busy || file != null) { File.Delete(fresh); return; }
                    File.Delete(old);
                    File.Move(me, old);
                    try { File.Move(fresh, me); } catch { File.Move(old, me); throw; }
                    try { Process.Start(me); } catch { File.Delete(me); File.Move(old, me); throw; }
                    Close();
                } catch { try { File.Delete(fresh); } catch {} if (!busy && file == null) status = "update failed - will retry next launch"; }
            }));
        } catch { try { File.Delete(fresh); } catch {} if (!busy && file == null) Say("drop a video in"); }
    }
    [STAThread] static void Main() { Application.EnableVisualStyles(); Application.Run(new App()); }
}
