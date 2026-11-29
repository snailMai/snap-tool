using System;
using System.Globalization;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace SnapTool;

internal static class OcrPackageCheck
{
    // Run the packaged engine without starting the tray application or touching the clipboard.
    internal static int Run()
    {
        try
        {
            var visual = new DrawingVisual();
            using (var dc = visual.RenderOpen())
            {
                dc.DrawRectangle(Brushes.White, null, new Rect(0, 0, 540, 140));
                int top = 12;
                foreach (var line in new[] { "截图文字识别", "Hello OCR 12345" })
                {
                    var text = new FormattedText(line, CultureInfo.GetCultureInfo("zh-CN"),
                        FlowDirection.LeftToRight, new Typeface("Microsoft YaHei"), 32, Brushes.Black, 1);
                    dc.DrawText(text, new Point(24, top));
                    top += 60;
                }
            }
            var image = new RenderTargetBitmap(540, 140, 96, 96, PixelFormats.Pbgra32);
            image.Render(visual);
            image.Freeze();
            using var service = new OcrService();
            string result = Task.Run(() => service.Recognize(image, default)).GetAwaiter().GetResult();
            return result.Replace("\r", "") == "截图文字识别\nHello OCR 12345" ? 0 : 1;
        }
        catch (OcrDependencyException) { return 2; }
        catch (Exception) { return 3; }
    }
}
