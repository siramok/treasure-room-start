using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Diagnostics;
using System.Threading;
using System.Text;
using System.Text.RegularExpressions;

// cspell:ignore gamestate
// A private, non-input desktop. No activation, desktop switching or global input.
// The runner only accepts fixed commands from the test mod in this process's log.

static partial class IsaacTestHost {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  struct StartupInfo {
    public int cb;
    public string reserved, desktop, title;
    public int x, y, sizeX, sizeY, countX, countY, fill, flags;
    public short show, reserved2;
    public IntPtr data,stdin,stdout,stderr;
  }
  [StructLayout(LayoutKind.Sequential)]
  struct Info {public IntPtr proc, thread;public int pid, tid;}
  [DllImport("user32.dll", CharSet=CharSet.Unicode,SetLastError=true)] static extern IntPtr CreateDesktop(string name,IntPtr device,IntPtr options,int flags,uint access,IntPtr security);
  [DllImport("user32.dll",SetLastError=true)] static extern bool SetThreadDesktop(IntPtr desktop);
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode,SetLastError=true)] static extern bool CreateProcess(string file, string cmd,IntPtr proc,IntPtr thread,bool inherit,int flags,IntPtr env,string dir,ref StartupInfo startup,out Info info);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);

  [DllImport("user32.dll",SetLastError=true)]static extern IntPtr OpenInputDesktop(uint flags, bool inherit, uint access);
  [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool GetUserObjectInformation(IntPtr obj,int index,System.Text.StringBuilder result,int size,out uint needed);
  [DllImport("user32.dll")] static extern bool CloseDesktop(IntPtr desktop);
  delegate bool EachWindow(IntPtr hwnd,IntPtr param);
  [DllImport("user32.dll")] static extern bool EnumDesktopWindows(IntPtr desktop,EachWindow f,IntPtr param);
  [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr hwnd,out int process);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr hwnd,System.Text.StringBuilder title,int length);
  [DllImport("user32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool PostMessage(IntPtr hwnd,uint message,IntPtr w,IntPtr l);
  static string DeskName(IntPtr d) {
    var b=new System.Text.StringBuilder(256);uint n;
    if(d==IntPtr.Zero || !GetUserObjectInformation(d,2,b,512,out n))return "";
    return b.ToString();
  }
  static IntPtr Verify(IntPtr desk,string expected,Process p,string path) {
    if(!expected.StartsWith("TRS_test_") || DeskName(desk)!=expected || p.HasExited || !String.Equals(path,p.MainModule.FileName,StringComparison.OrdinalIgnoreCase))return IntPtr.Zero;
    var current=OpenInputDesktop(0,false,1);
    var active=DeskName(current);
    if(current!=IntPtr.Zero)CloseDesktop(current);
    if(active=="" || active==expected)return IntPtr.Zero;
    var found=IntPtr.Zero;
    EnumDesktopWindows(desk,delegate(IntPtr h,IntPtr unused) {
      int pid;GetWindowThreadProcessId(h,out pid);
      if(pid!=p.Id)return true;
      var title=new System.Text.StringBuilder(180);
      GetWindowText(h,title,180);
      if(!title.ToString().StartsWith(ExpectedTitle, StringComparison.Ordinal))return true;
      found=h;
      return false;
    },IntPtr.Zero);
    return found;
  }
  static bool Deliver(IntPtr desk,string expected,Process p,string path,string msg) {
    foreach(char k in msg) {
      if(k=='.'){Thread.Sleep(250);continue;}
      int key,scan;
      switch(k) {
        case 'E':key=13;scan=28;break;
        case 'B':key=27;scan=1;break;
        case 'U':key=38;scan=0x148;break;
        case 'D':key=40;scan=0x150;break;
        case 'r':case 'R':case 'H':key=82;scan=19;break;
        default:return false;
      }
      var h=Verify(desk,expected,p,path);
      if(h==IntPtr.Zero || !PostMessage(h,0x100,(IntPtr)key,(IntPtr)(1|(scan<<16))))return false;
      if (k == 'H') {
        var timer = Stopwatch.StartNew();
        int[] times = { 50, 150, 325, 650, 900, 1100, 1250, 1400 };
        for (int i = 0; i < times.Length; i++) {
          Thread.Sleep(Math.Max(0, times[i] - (int)timer.ElapsedMilliseconds));
          Capture("en-hold" + (char)('a' + i), true);
        }
      } else Thread.Sleep(k == 'R' ? 2600 : 145);
      if(h!=Verify(desk,expected,p,path) || !PostMessage(h,0x101,(IntPtr)key,(IntPtr)unchecked((int)(0xC0000001u|(uint)(scan<<16)))))return false;
      if (k == 'H') {
        var timer = Stopwatch.StartNew();
        int[] times = { 100, 300, 600, 1000, 1500, 2000, 3000 };
        for (int i = 0; i < times.Length; i++) {
          Thread.Sleep(Math.Max(0, times[i] - (int)timer.ElapsedMilliseconds));
          Capture("en-release" + (char)('a' + i), true);
        }
      } else Thread.Sleep(315);
    }
    return true;
  }


  static string Profile, ExpectedTitle;
  static bool Legacy;
  static string Token;
  static string DesktopName;
  static IntPtr Desktop;
  static string Game;
  static Process Child;
  static bool Offline() {
    string marker = Path.Combine(Profile, ".trs-integration");
    var mods = Profile + " Mods";
    var modMarker = Path.Combine(mods, ".trs-integration");
    return (!Legacy || (File.Exists(modMarker) && File.ReadAllText(modMarker) == Token)) &&
      File.Exists(marker) && File.ReadAllText(marker).Trim() == Token &&
      Regex.IsMatch(File.ReadAllText(Path.Combine(Profile, "options.ini")), @"(?m)^SteamCloud=0\r?$");
  }

  static void Send(string sequence) {
    if (!Offline() || !Deliver(Desktop, DesktopName, Child, Game, sequence))
      throw new InvalidOperationException("Refused input outside verified private game");
  }

  static void Launch(string mode) {
    if (Process.GetProcessesByName("isaac-ng").Length != 0 || !Offline())
      throw new InvalidOperationException("Expected an offline test profile and no running Isaac");
    DesktopName = "TRS_test_" + Guid.NewGuid().ToString("N");
    Desktop = CreateDesktop(DesktopName, IntPtr.Zero, IntPtr.Zero, 0, 0x00cf, IntPtr.Zero);
    if (Desktop == IntPtr.Zero || !SetThreadDesktop(Desktop))
      throw new System.ComponentModel.Win32Exception();
    var start = new StartupInfo();
    start.cb = Marshal.SizeOf(start);
    start.desktop = DesktopName;
    start.flags = 1;
    start.show = 0;
    string flags = mode == "stage" ? " --set-stage=1 --set-stage-type=0" : "";
    Info pi;
    if (!CreateProcess(Game, "\"" + Game + "\"" + flags, IntPtr.Zero, IntPtr.Zero,
        false, 0, IntPtr.Zero, Path.GetDirectoryName(Game), ref start, out pi))
      throw new System.ComponentModel.Win32Exception();
    CloseHandle(pi.thread);
    CloseHandle(pi.proc);
    Child = Process.GetProcessById(pi.pid);
    Console.WriteLine("PID " + pi.pid);
  }

  static void Run(string mode) {
    string log = Path.Combine(Profile, "log.txt");
    if (File.Exists(log)) throw new IOException("Stale game log");
    Launch(mode);
    var timer = Stopwatch.StartNew();
    bool started = mode == "stage";
    string next = null;
    long confirmAt = 0;
    long exitAt = 0;
    int confirms = 0;
    long offset = 0;
    string partial = "";
    while (!Child.WaitForExit(120) && timer.Elapsed.TotalSeconds < 240) {
      if (File.Exists(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "stop")))
        throw new Exception("Test interrupted");
      if (!File.Exists(log)) continue;
      using (var file = new FileStream(log, FileMode.Open, FileAccess.Read,
                                       FileShare.ReadWrite | FileShare.Delete)) {
        if (file.Length < offset) throw new IOException("Unexpected game log reset");
        file.Position = offset;
        using (var reader = new StreamReader(file)) {
          partial += reader.ReadToEnd();
          offset = file.Position;
        }
      }
      var lines = partial.Split('\n');
      partial = lines[lines.Length - 1];
      for (int i=0; i < lines.Length - 1; i++) {
        string line = lines[i].TrimEnd();
        if (line.Contains("Lua Error") || line.Contains("stack traceback") ||
            line.Contains("Checksum invalid!"))
          throw new Exception("Game error in log: " + line);
        if (!started && line.Contains("playing cutscene 1 (Intro)")) {
          started = true;
          Thread.Sleep(1200);
          Send(mode == "fresh" ? "E.....E.....E.....E.....E.....E" : "E.....E.....E.....E");
          confirmAt = timer.ElapsedMilliseconds + 9000;
        }
        int at = line.IndexOf("[TRS-IT] ", StringComparison.Ordinal);
        if (at < 0) continue;
        string message = line.Substring(at + "[TRS-IT] ".Length);
        Console.WriteLine(message);
        if (message.StartsWith("CAPTURE ")) Capture(message.Substring(8));
        if (message.StartsWith("START ")) confirmAt = 0;
        if (message.StartsWith("FAIL ")) throw new Exception(message);
        if (message == "PASS") return;
        if (message == "CANCEL") Send("U..U");
        if (mode == "fresh" && message == "CANCEL RESTART") Send("U");
        if (mode == "fresh" && message == "TAP RESTART") Send("r");
        if (mode == "fresh" && message == "CHECK RESTART HOLD") Send("H");
        if (mode == "fresh" && message == "CHECK RESTART REVEAL") {
          for (int frame = 0; frame < 9; frame++) {
            Capture("en-reveal" + (char)('a' + frame), true);
            Thread.Sleep(105);
          }
        }
        if (mode == "fresh" && message == "HOLD RESTART") Send("R");
        if (message == "SAVE" || message == "RETRY" || message == "CONTINUE") {
          if (next != null) throw new Exception("Overlapping exit requests");
          next = message;
          if (ExpectedTitle.EndsWith("Repentance+", StringComparison.Ordinal)) Send("B..U..E");
          else {
            Thread.Sleep(1500);
            Send("B....D....E....");
          }
          exitAt = timer.ElapsedMilliseconds + 16000;
        }
        if (message == "SAVED") {
          exitAt = 0;
          if (next == null) throw new Exception("Unexpected save");
          Thread.Sleep(2200);
          if (new FileInfo(Path.Combine(Profile, "gamestate1.dat")).Length < 100)
            throw new Exception("Missing saved run");
          if (next == "SAVE") return;
          Send(next == "CONTINUE" ? "E" : "U..E....E....E");
          confirms = 0;
          confirmAt = timer.ElapsedMilliseconds + 9000;
          next = null;
        }
      }
      if (exitAt != 0 && timer.ElapsedMilliseconds > exitAt)
        throw new Exception("No native save callback after exit request");
      // A transition can swallow Confirm on a slow machine. Only retry while
      // waiting for MC_POST_GAME_STARTED, never while a search is running.
      if (confirmAt != 0 && timer.ElapsedMilliseconds >= confirmAt) {
        if (++confirms > 3) throw new Exception("No game-start callback after menu input");
        Send("E");
        confirmAt = timer.ElapsedMilliseconds + 6000;
      }
    }
    throw new Exception(Child.HasExited ? "Unexpected game exit" : "Test timed out");
  }

  static int Main(string[] args) {
    if (args.Length != 3 || !Regex.IsMatch(args[0], "^(fresh|resume|stage)$") ||
        !Regex.IsMatch(args[1], "^[a-f0-9]{32}$")) return 2;
    if (args[2] != "plus" && args[2] != "rep" && args[2] != "abp") return 2;
    Legacy = args[2] == "abp";
    var edition = Legacy ? "Afterbirth+" : args[2] == "rep" ? "Repentance" : "Repentance+";
    ExpectedTitle = "Binding of Isaac: " + (Legacy ? "Afterbirth" : edition);
    Profile = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments),
                           @"My Games\Binding of Isaac " + edition);
    Token = args[1];
    string root = Path.Combine(Environment.GetFolderPath(
      Environment.SpecialFolder.LocalApplicationData), "TRS-Integration", Token);
    Game = Path.Combine(root, "game", "isaac-ng.exe");
    if (!String.Equals(Path.GetFullPath(AppDomain.CurrentDomain.BaseDirectory).TrimEnd('\\'),
                       root, StringComparison.OrdinalIgnoreCase)) return 3;
    int status = 0;
    try { Run(args[0]); }
    catch (Exception e) { Console.Error.WriteLine(e.Message); status = 1; }
    finally {
      if (Child != null && !Child.HasExited) {
        var h = Verify(Desktop, DesktopName, Child, Game);
        if (h == IntPtr.Zero || !PostMessage(h,0x0010,IntPtr.Zero,IntPtr.Zero) ||
            !Child.WaitForExit(15000)) {
          Console.Error.WriteLine("Could not close private game PID " + Child.Id);
          status = 4;
        }
      }
    }
    return status;
  }
}
