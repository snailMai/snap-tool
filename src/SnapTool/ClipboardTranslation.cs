using System;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;

namespace SnapTool;

internal sealed class ClipboardTranslation(Func<string> read, Action<string> show, Action<string> report,
    Func<uint>? sequence = null)
{
    private bool reading;

    internal async Task Run(CancellationToken token, Func<CancellationToken, Task<uint?>>? copySelection = null)
    {
        if (reading || token.IsCancellationRequested) return;
        reading = true;
        try
        {
            uint? expected = copySelection == null ? null : await copySelection(token);
            if (copySelection != null && expected == null)
            {
                if (!token.IsCancellationRequested) report("未复制到选中文字，请保持原窗口不变，或关闭自动复制后手动复制。");
                return;
            }
            string text;
            for (int attempt = 0; ; attempt++)
            {
                token.ThrowIfCancellationRequested();
                if (Changed(expected)) return;
                try { text = read(); break; }
                catch (ExternalException) when (attempt < 3) { await Task.Delay(80, token); }
            }
            token.ThrowIfCancellationRequested();
            if (Changed(expected)) return;
            if (string.IsNullOrWhiteSpace(text)) { report("请先复制需要翻译的文字；图片和文件不能直接翻译。"); return; }
            if (text.EnumerateRunes().Count() > 5000) { report("原文超过 5000 字符，请分段复制后翻译。"); return; }
            show(text);
        }
        catch (OperationCanceledException) when (token.IsCancellationRequested) { }
        catch (ExternalException) { if (!token.IsCancellationRequested) report("剪贴板暂时无法读取，请稍后重新触发翻译。"); }
        finally { reading = false; }
    }

    private bool Changed(uint? expected)
    {
        if (expected == null || (sequence ?? Native.GetClipboardSequenceNumber)() == expected) return false;
        report("剪贴板内容已变化，请重新选中文字并触发翻译。");
        return true;
    }
}
