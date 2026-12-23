using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace RVFriends;

static class Pictures
{
    const int Sharpness = 2;

    public static void SaveAll(Shell shell, string folder, string theme)
    {
        foreach (var name in Demo.Names)
        {
            shell.Flow.ShowDemo(name);
            Save(shell, Path.Combine(folder, $"{theme}-{name}.png"));
        }
    }

    public static void Save(Shell shell, string file)
    {
        for (var i = 0; i < 2; i++)
        {
            shell.UpdateLayout();
            shell.Dispatcher.Invoke(() => { }, DispatcherPriority.ApplicationIdle);
        }
        Directory.CreateDirectory(Path.GetDirectoryName(file));
        var picture = (FrameworkElement)VisualTreeHelper.GetChild(shell, 0);
        var bitmap = new RenderTargetBitmap((int)(picture.ActualWidth * Sharpness), (int)(picture.ActualHeight * Sharpness), 96 * Sharpness, 96 * Sharpness, PixelFormats.Pbgra32);
        bitmap.Render(picture);
        var png = new PngBitmapEncoder { Frames = { BitmapFrame.Create(bitmap) } };
        using var stream = File.Create(file);
        png.Save(stream);
    }
}
