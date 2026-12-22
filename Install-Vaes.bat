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
[assembly: AssemblyVersion("1.6.0.0")]

class App : Form {
    const string Url = "https://github.com/VIZZO2011/vaes-upload-method/releases/latest/download/TikTokOptimizer.exe";
    static Color Ink = Color.FromArgb(40,44,54), Night = Color.FromArgb(16,18,24);
    string file, status = "drop a video in";
    double progress; Process proc; volatile bool busy, cancelled;
    float tick; bool over; Point mouse, grab; Random rng = new Random(); PointF[] stars = new PointF[24];
    float[] glow = new float[3];
    Rectangle[] btn = { new Rectangle(40,372,215,58), new Rectangle(265,372,215,58), new Rectangle(160,440,200,46) };
    Rectangle min = new Rectangle(436,8,34,28), shut = new Rectangle(476,8,34,28), drop = new Rectangle(40,108,440,200);

    App() {
        Text = "Vaes Upload Method"; ClientSize = new Size(520,500); FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.CenterScreen; DoubleBuffered = true; AllowDrop = true; Opacity = 0;
        for (int i = 0; i < stars.Length; i++) stars[i] = new PointF(rng.Next(520), rng.Next(500));
        DragEnter += (s,e) => { if (e.Data.GetDataPresent(DataFormats.FileDrop)) { e.Effect = DragDropEffects.Copy; over = true; } };
        DragLeave += (s,e) => over = false;
        DragDrop += (s,e) => { over = false; Pick(((string[])e.Data.GetData(DataFormats.FileDrop))[0]); };
        MouseDown += (s,e) => grab = e.Y < 90 ? e.Location : Point.Empty;
        MouseUp += (s,e) => grab = Point.Empty;
        MouseMove += (s,e) => {
            mouse = e.Location;
            if (e.Button == MouseButtons.Left && grab != Point.Empty) Location = new Point(Left + e.X - grab.X, Top + e.Y - grab.Y);
        };
        MouseClick += (s,e) => {
            if (shut.Contains(e.Location)) Close();
            else if (min.Contains(e.Location)) WindowState = FormWindowState.Minimized;
            else if (busy) { if (btn[2].Contains(e.Location)) Kill(); }
            else if (btn[0].Contains(e.Location)) Start(false);
            else if (btn[1].Contains(e.Location)) Start(true);
            else if (drop.Contains(e.Location)) {
                var d = new OpenFileDialog { Filter = "Video|*.mp4;*.mov;*.mkv;*.avi;*.webm" };
                if (d.ShowDialog() == DialogResult.OK) Pick(d.FileName);
            }
        };
        var t = new System.Windows.Forms.Timer { Interval = 25 };
        t.Tick += delegate {
            tick += 0.04f; if (Opacity < 1) Opacity += 0.06;
            for (int i = 0; i < 3; i++) glow[i] += ((btn[i].Contains(mouse) ? 1 : 0) - glow[i]) * .2f;
            for (int i = 0; i < stars.Length; i++) stars[i] = new PointF(stars[i].X, (stars[i].Y + 500 - .3f - i % 3 * .25f) % 500);
            Invalidate();
        };
        t.Start();
        FormClosing += delegate { Kill(); };
        Shown += delegate { new Thread(Update_) { IsBackground = true }.Start(); };
    }
    void Pick(string f) { if (busy) return; file = f; progress = 0; status = "ready when you are"; }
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
        for (int i = 0; i < stars.Length; i++) {
            float x = stars[i].X, y = stars[i].Y, z = 2 + 3 * (float)Math.Abs(Math.Sin(tick + i));
            using (var p = new Pen(Color.FromArgb(120,200,215,255))) { g.DrawLine(p, x - z, y, x + z, y); g.DrawLine(p, x, y - z, x, y + z); }
        }
        var title = new RectangleF(0,36,520,56);
        using (var c = Chrome(title)) Words(g, "VAES UPLOAD METHOD", 23, c, title);
        Words(g, "\u2013", 12, Brushes.Silver, min); Words(g, "\u2715", 11, Brushes.Silver, shut);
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
            if ((i == 2) != busy) continue;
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
        double cap = size * 8 / dur / 1000 * 0.85 - (audio > 0 ? audio : 192);   // video kb/s that fits the original size
        string ext = Path.GetExtension(src).ToLower();
        string acodec = ext == ".mp4" || ext == ".mov" ? "copy" : "aac -b:a 192k";
        string vf = "-vf \"hqdn3d=1.5:1.5:3:3,unsharp=5:5:0.7:5:5:0" + (hi ? ",minterpolate=fps=120:mi_mode=mci:mc_mode=obmc:me_mode=bidir:me=epzs:search_param=16:vsbmc=0" : "") + "\" ";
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
            if (now > 0 && now < size && now < currentSize) {
                File.Move(temp, dst);
                progress = 1;
                Say(string.Format("done! {0:0.0} MB -> {1:0.0} MB", currentSize / 1048576.0, now / 1048576.0));
                return;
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

