// Optional Windows player for this single-module HAP. DevEco renders the real
// ArkUI bytecode; this window only relays the SDK's preview frames and input.
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.IO.Pipes;
using System.Net;
using System.Net.Sockets;
using System.Net.WebSockets;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: AssemblyTitle("叠浪 2048")]
[assembly: AssemblyDescription("使用 DevEco Studio 本地预览器运行鸿蒙游戏")]

internal sealed class TidePreview : Form
{
    const int FrameWidth = 780, FrameHeight = 1580;
    readonly string session = Guid.NewGuid().ToString("N");
    readonly string storage = Path.Combine(Environment.GetFolderPath(
        Environment.SpecialFolder.LocalApplicationData), "Tide2048", "Preview");
    readonly ClientWebSocket socket = new ClientWebSocket();
    readonly CancellationTokenSource lifetime = new CancellationTokenSource();
    NamedPipeServerStream commands;
    Process engine;
    bool pressed;

    [STAThread]
    static void Main()
    {
        Application.EnableVisualStyles();
        bool first;
        using (var single = new Mutex(true, @"Local\Tide2048_Preview", out first))
        {
            if (first) Application.Run(new TidePreview());
            else MessageBox.Show("试玩窗口已打开。", "叠浪 2048");
        }
    }

    public TidePreview()
    {
        Text = "叠浪 2048  ·  拖动棋盘或按方向键";
        BackColor = Color.FromArgb(220, 245, 246);
        StartPosition = FormStartPosition.CenterScreen;
        FormBorderStyle = FormBorderStyle.FixedSingle;
        MaximizeBox = false;
        DoubleBuffered = true;
        int h = Math.Min(960, (int)(Screen.PrimaryScreen.WorkingArea.Height * 0.85));
        ClientSize = new Size(h * FrameWidth / FrameHeight, h);
        BackgroundImageLayout = ImageLayout.Stretch;
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        if (BackgroundImage == null)
            TextRenderer.DrawText(e.Graphics, "正在启动叠浪 2048…", Font, ClientRectangle, Color.Teal,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
    }

    static string FindSdk()
    {
        var sdk = Environment.GetEnvironmentVariable("DEVECO_SDK_HOME");
        if (String.IsNullOrEmpty(sdk))
        {
            var bin = Environment.GetEnvironmentVariable("DevEco Studio");
            sdk = String.IsNullOrEmpty(bin)
                ? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"Huawei\DevEco Studio\sdk")
                : Path.Combine(bin, @"..\sdk");
        }
        if (Directory.Exists(Path.Combine(sdk, "default"))) sdk = Path.Combine(sdk, "default");
        return Path.GetFullPath(sdk);
    }

    Process StartPreviewer(int port)
    {
        string sdk = FindSdk();
        string bin = Path.Combine(sdk, @"openharmony\previewer\common\bin");
        string program = Path.Combine(bin, "Previewer.exe");
        if (!File.Exists(program))
            throw new FileNotFoundException("未找到 DevEco Studio 预览器，请检查 DEVECO_SDK_HOME。");

        string root = Path.Combine(storage, session);
        Directory.CreateDirectory(Path.Combine(storage, "HuaweiDevEcoStudioPreferences"));
        Directory.CreateDirectory(Path.Combine(root, @".idea\previewer"));
        using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("game.hap"))
        using (var zip = new ZipArchive(stream)) zip.ExtractToDirectory(root);
        string loader = Path.Combine(root, "loader.json");
        string config = Path.Combine(root, @".idea\previewer\config.json");
        File.WriteAllText(config, "{}");
        File.WriteAllText(loader, "{\"modulePathMap\":{\"entry\":\"" + root.Replace('\\', '/') +
            "\"},\"compileMode\":\"esmodule\",\"moduleName\":\"entry\",\"hspNameOhmMap\":{}}");
        string args = String.Format(
            "-j \"{0}\\ets\" -arp \"{0}\" -ljPath \"{1}\" -hsp \"{2}\\hms\" -f \"{3}\" " +
            "-s {4} -sid {4} -lws {5} -or {6} {7} -cr {6} {7} -sd 320 -device phone " +
            "-url pages/Index -pages main_pages -bn com.tidepuzzle.hm2048 -pm Stage " +
            "-av ACE_2_0 -l zh_CN -cm light -sm dynamic -refresh full -ilt true " +
            "-d -abp ets/entryability/EntryAbility.abc -abn EntryAbility",
            root, loader, sdk, config, session, port, FrameWidth, FrameHeight);
        var info = new ProcessStartInfo(program, args) {
            UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = bin
        };
        info.EnvironmentVariables["TEMP"] = info.EnvironmentVariables["TMP"] = storage;
        return Process.Start(info);
    }

    protected override async void OnShown(EventArgs e)
    {
        base.OnShown(e);
        try
        {
            var listener = new TcpListener(IPAddress.Loopback, 0);
            listener.Start();
            int port = ((IPEndPoint)listener.LocalEndpoint).Port;
            listener.Stop();
            commands = new NamedPipeServerStream(session + "_commandPipe", PipeDirection.InOut,
                1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous);
            engine = StartPreviewer(port);
            lifetime.CancelAfter(15000);
            await commands.WaitForConnectionAsync(lifetime.Token);
            var ready = new TaskCompletionSource<bool>();
            Task drain = ReadReplies(ready);
            await ready.Task;
            socket.Options.Proxy = null;
            socket.Options.AddSubProtocol("ws");
            await socket.ConnectAsync(new Uri("ws://127.0.0.1:" + port + "/" + session), lifetime.Token);
            await Task.WhenAny(ShowFrames(), drain).Unwrap();
            if (!lifetime.IsCancellationRequested) throw new IOException("预览器连接已断开。");
        }
        catch (Exception error)
        {
            if (!IsDisposed)
            {
                MessageBox.Show("无法运行 DevEco 预览器。\n" + error.Message, "叠浪 2048");
                Close();
            }
        }
    }

    async Task ReadReplies(TaskCompletionSource<bool> ready)
    {
        var data = new byte[8192];
        string pending = "";
        try
        {
            while (!lifetime.IsCancellationRequested)
            {
                // Consume replies off the UI thread, including during rapid pointer input.
                int n = await commands.ReadAsync(data, 0, data.Length, lifetime.Token).ConfigureAwait(false);
                if (n == 0) break;
                if (!ready.Task.IsCompleted)
                {
                    pending += Encoding.UTF8.GetString(data, 0, n);
                    if (pending.Contains("imageWebsocket")) ready.TrySetResult(true);
                }
            }
        }
        catch (IOException) { /* The previewer closed its end of the pipe. */ }
        catch (ObjectDisposedException) { /* Window closed during a read. */ }
        finally { ready.TrySetCanceled(); }
    }

    async Task ShowFrames()
    {
        // DevEco 26 sends a 40-byte frame header followed by the complete JPEG.
        var data = new byte[FrameWidth * FrameHeight * 4];
        while (!lifetime.IsCancellationRequested)
        {
            int size = 0;
            WebSocketReceiveResult packet;
            do
            {
                packet = await socket.ReceiveAsync(new ArraySegment<byte>(data, size, data.Length - size), lifetime.Token);
                if (packet.MessageType == WebSocketMessageType.Close) throw new IOException("预览器已退出。");
                size += packet.Count;
            } while (!packet.EndOfMessage);
            if (size <= 40) continue;
            using (var stream = new MemoryStream(data, 40, size - 40))
            using (var frame = Image.FromStream(stream))
            {
                var old = BackgroundImage;
                BackgroundImage = new Bitmap(frame);
                if (old != null) old.Dispose();
                if (old == null) lifetime.CancelAfter(Timeout.Infinite);
            }
        }
    }

    void Send(string command, string args)
    {
        if (commands == null || !commands.IsConnected) return;
        byte[] bytes = Encoding.UTF8.GetBytes("{\"version\":\"1.0.0\",\"type\":\"action\",\"command\":\"" +
            command + "\",\"args\":{" + args + "}}\0");
        try { commands.Write(bytes, 0, bytes.Length); }
        catch (IOException) { lifetime.Cancel(); }
    }

    void Pointer(string action, MouseEventArgs e)
    {
        int x = Math.Max(0, Math.Min(FrameWidth - 1, e.X * FrameWidth / ClientSize.Width));
        int y = Math.Max(0, Math.Min(FrameHeight - 1, e.Y * FrameHeight / ClientSize.Height));
        Send(action, "\"x\":" + x + ",\"y\":" + y);
    }

    protected override void OnMouseDown(MouseEventArgs e)
    {
        if (e.Button != MouseButtons.Left || BackgroundImage == null) return;
        Capture = pressed = true;
        Pointer("MousePress", e);
    }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        if (pressed) Pointer("MouseMove", e);
    }

    protected override void OnMouseUp(MouseEventArgs e)
    {
        if (pressed) Pointer("MouseRelease", e);
        Capture = pressed = false;
    }

    protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
    {
        int code;
        switch (keyData)
        {
            case Keys.W: case Keys.Up: code = 2012; break;
            case Keys.S: case Keys.Down: code = 2013; break;
            case Keys.A: case Keys.Left: code = 2014; break;
            case Keys.D: case Keys.Right: code = 2015; break;
            default: return base.ProcessCmdKey(ref msg, keyData);
        }
        string args = "\"isInputMethod\":false,\"keyCode\":" + code + ",\"pressedCodes\":[" + code + "],\"keyAction\":";
        Send("KeyPress", args + "0");
        Send("KeyPress", args + "1");
        return true;
    }

    protected override void OnFormClosed(FormClosedEventArgs e)
    {
        Send("exit", "");
        lifetime.Cancel();
        socket.Dispose();
        if (commands != null) commands.Dispose();
        if (engine != null)
        {
            if (!engine.WaitForExit(2500))
            {
                try { engine.Kill(); }
                catch (InvalidOperationException) { /* Process has already exited. */ }
                engine.WaitForExit(1000);
            }
            engine.Dispose();
        }
        if (BackgroundImage != null) BackgroundImage.Dispose();
        string root = Path.GetFullPath(Path.Combine(storage, session));
        if (Path.GetDirectoryName(root) == storage && Directory.Exists(root))
        {
            try { Directory.Delete(root, true); }
            catch (IOException) { /* The SDK may still be releasing a file. */ }
        }
        base.OnFormClosed(e);
    }
}
