using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
// cspell:ignore CLIENTONLY RENDERFULLCONTENT Argb

// Captures are opt-in and restricted to the client area of our private game.
// Never fall back to the desktop, the foreground window or screen coordinates.
static partial class IsaacTestHost {
  [StructLayout(LayoutKind.Sequential)]
  struct ClientRect { public int left, top, right, bottom; }

  [DllImport("user32.dll")]
  static extern bool GetClientRect(IntPtr window, out ClientRect bounds);
  [DllImport("user32.dll")]
  static extern bool PrintWindow(IntPtr window, IntPtr destination, uint flags);
  [DllImport("user32.dll")]
  static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);

  static bool ReadFrame(Bitmap image, IntPtr window) {
    using (var graphics = Graphics.FromImage(image)) {
      IntPtr dc = graphics.GetHdc();
      try {
        // PW_CLIENTONLY | PW_RENDERFULLCONTENT
        return PrintWindow(window, dc, 3);
      } finally { graphics.ReleaseHdc(dc); }
    }
  }

  static bool HasColors(Bitmap image) {
    var colors = new System.Collections.Generic.HashSet<int>();
    for (int y = 0; y < image.Height; y += 5)
      for (int x = 0; x < image.Width; x += 5)
        if (colors.Add(image.GetPixel(x, y).ToArgb()) && colors.Count >= 12)
          return true;
    return false;
  }

  static void Capture(string name, bool allowFade = false) {
    string dir = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "screenshots");
    if (!Directory.Exists(dir) || !Regex.IsMatch(name, "^[a-z]{2}-[a-z]+$"))
      throw new InvalidOperationException("Unexpected screenshot request");
    string file = Path.Combine(dir, name + ".png");
    // PrintWindow renders physical pixels. Request physical client bounds only
    // on this worker thread so a scaled desktop cannot crop the resulting PNG.
    var previous = SetThreadDpiAwarenessContext(new IntPtr(-4));
    if (previous == IntPtr.Zero) throw new InvalidOperationException("DPI context unavailable");
    try {
      var window = Verify(Desktop, DesktopName, Child, Game);
      ClientRect rect;
      if (!Offline() || window == IntPtr.Zero || !GetClientRect(window, out rect) ||
          rect.right < 320 || rect.bottom < 180 || rect.right > 4096 || rect.bottom > 4096)
        throw new InvalidOperationException("No verified private game window");
      using (var image = new Bitmap(rect.right, rect.bottom, PixelFormat.Format24bppRgb)) {
        if (!ReadFrame(image, window) || (!allowFade && !HasColors(image)))
          throw new InvalidOperationException("Private game window returned no rendered image");
        if (allowFade) {
          int peak = 0;
          for (int y = 0; y < image.Height; y += 7)
            for (int x = 0; x < image.Width; x += 7) {
              var pixel = image.GetPixel(x, y);
              peak = Math.Max(peak, Math.Max(pixel.R, Math.Max(pixel.G, pixel.B)));
            }
          Console.WriteLine("FADE " + name + " " + peak);
        }
        if (window != Verify(Desktop, DesktopName, Child, Game))
          throw new InvalidOperationException("Window changed during capture");
        using (var stream = File.Open(file, FileMode.CreateNew, FileAccess.Write))
          image.Save(stream, ImageFormat.Png);
        Console.WriteLine("PNG " + name + " " + image.Width + "x" + image.Height);
      }
    } finally {
      SetThreadDpiAwarenessContext(previous);
    }
  }
}
