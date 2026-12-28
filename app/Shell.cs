using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shell;
using System.Windows.Threading;
using Microsoft.Win32;
using RVFriends.Look;
using RVFriends.Work;

namespace RVFriends;

sealed class Screen
{
    public string Title;
    public Func<UIElement> Body;
    public Func<Scene> Scene;
    public Action Refresh;
    public bool AsksForSomething;
    public TaskbarItemProgressState Taskbar = TaskbarItemProgressState.None;
}

enum Page { Home, Mods, News, Help, Settings, Hosting, World, Graphics }

sealed class Shell : Window
{
    static readonly (Page Page, string Name, string Icon)[] RailItems =
    {
        (Page.Home, "_Home", "M3 11l9-7 9 7v9h-6v-6H9v6H3z"),
        (Page.Mods, "RVF _mods", "M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z"),
        (Page.News, "What's _new", "M5 3h14v18H5zM9 8h6M9 12h6M9 16h3"),
        (Page.Graphics, "_Graphics", "M3 5h18v12H3zM8 21h8M12 17v4M6 14l4-4 3 3 2-2 3 3"),
        (Page.Help, "Get he_lp", "M12 3l10 18H2zM12 10v5M12 18v.2"),
        (Page.Settings, "_Settings", "M4 7h9M17 7h3M4 17h3M11 17h9M15 4v6M9 14v6"),
        (Page.Hosting, "H_osting", "M4 5h16v6H4zM4 13h16v6H4zM8 8h.2M8 16h.2"),
        (Page.World, "Your worl_d", "M4 12a8 8 0 1 0 2.4-5.7L4 8.7M4 4v4.7h4.7M12 8v4.4l3 1.8"),
    };

    readonly Dictionary<Page, RadioButton> rail = new();
    readonly Grid root = new();
    readonly ScrollViewer view = new() { VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = false };
    readonly TextBlock version = Ui.Soft("", 13);
    Screen home;
    public Scene Scene { get; private set; }
    bool switchingByCode;

    public readonly Flow Flow;
    public readonly Pages Pages;
    public readonly Hosting Hosting;
    public readonly WorldPage World;
    public Page Page { get; private set; } = Page.Home;
    public bool ClosesForGood;

    public Shell()
    {
        Title = "RV Friends";
        Icon = BitmapFrame.Create(new Uri("pack://application:,,,/rvfriends.ico"));
        TaskbarItemInfo = new TaskbarItemInfo();
        UseLayoutRounding = true;
        TextOptions.SetTextFormattingMode(this, TextFormattingMode.Ideal);
        SetResourceReference(FontFamilyProperty, "Overpass");
        this.Coloured(BackgroundProperty, "Back").Coloured(ForegroundProperty, "Ink");
        WindowStartupLocation = WindowStartupLocation.CenterScreen;

        Flow = new Flow(this);
        Pages = new Pages(this);
        Hosting = new Hosting(this);
        World = new WorldPage(this);
        BuildFrame();
        ApplyZoom();
        PreviewKeyDown += OnKey;
        Closing += OnClosing;
        ContentRendered += (_, _) =>
        {
            ShowInFront();
            if (view.Content is DependencyObject words) FocusFirst(words, Page);
        };
        SystemEvents.UserPreferenceChanged += OnWindowsLookChanged;
        Closed += (_, _) => SystemEvents.UserPreferenceChanged -= OnWindowsLookChanged;
    }

    void BuildFrame()
    {
        root.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(172) });
        root.ColumnDefinitions.Add(new ColumnDefinition());
        var items = new StackPanel();
        foreach (var (page, name, icon) in RailItems)
        {
            var item = new RadioButton { Content = name, Tag = Geometry.Parse(icon), GroupName = "pages" };
            item.SetResourceReference(StyleProperty, "Rail");
            item.Checked += (_, _) => { if (!switchingByCode) GoTo(page); };
            rail[page] = item;
            items.Children.Add(item);
        }
        version.Margin = new Thickness(12, 0, 0, 4);
        DockPanel.SetDock(version, Dock.Bottom);
        var side = new Border { Padding = new Thickness(10, 14, 10, 10), Child = new DockPanel { LastChildFill = false, Children = { version, items } } }.Coloured(Border.BackgroundProperty, "RailBack");
        DockPanel.SetDock(items, Dock.Top);
        Grid.SetColumn(view, 1);
        root.Children.Add(side);
        root.Children.Add(view);
        Content = root;
        ShowVersion();
    }

    public void ShowVersion() => version.Text = Demo.On ? Demo.Version : Versions.Local is { Length: > 0 } local ? local : "Not set up yet";

    public void Show(Screen screen)
    {
        home = screen;
        TaskbarItemInfo.ProgressState = screen.Taskbar;
        ShowVersion();
        if (Page == Page.Home || screen.AsksForSomething) Open(Page.Home);
    }

    public void Refresh(double percent)
    {
        if (Page == Page.Home) home?.Refresh?.Invoke();
        TaskbarItemInfo.ProgressState = TaskbarItemProgressState.Normal;
        TaskbarItemInfo.ProgressValue = percent / 100;
    }

    public void GoTo(Page page)
    {
        if (page == Page.Hosting) Flow.LookAtHosting();
        if (page == Page.World) Flow.LookAtWorld();
        if (page == Page.Graphics) Pages.Graphics.Look();
        Open(page);
    }

    public void Open(Page page)
    {
        var body = page == Page.Home ? home?.Body() : Pages.Build(page);
        if (body == null) return;
        Page = page;
        rail[Page.Hosting].Visibility = rail[Page.World].Visibility = Flow.IsHost ? Visibility.Visible : Visibility.Collapsed;
        switchingByCode = true;
        rail[page].IsChecked = true;
        switchingByCode = false;
        var words = new Border { Padding = new Thickness(26, 22, 26, 24), Child = body };
        Scene = page == Page.Home ? home.Scene?.Invoke() : Pages.SceneFor(page);
        view.Content = Scene != null ? new SceneAndWords(Scene, words, view) : words;
        view.ScrollToTop();
        var title = page == Page.Home ? home.Title : Pages.TitleOf(page);
        Title = "RV Friends - " + title;
        FocusFirst(words, page);
    }

    public void ShowAlone(UIElement picture) => view.Content = new Border { Padding = new Thickness(40), Child = picture };

    public void ScrollDown() => view.ScrollToEnd();

    void FocusFirst(DependencyObject words, Page page)
    {
        if (!IsLoaded || page != Page.Home) return;
        Dispatcher.BeginInvoke(DispatcherPriority.Input, new Action(() =>
        {
            var button = Descendants(words).OfType<Button>().FirstOrDefault(b => b.IsEnabled && b.IsVisible);
            if (button != null) button.Focus();
            else rail[Page.Home].Focus();
        }));
    }

    public static IEnumerable<DependencyObject> Descendants(DependencyObject from)
    {
        for (var i = 0; i < VisualTreeHelper.GetChildrenCount(from); i++)
        {
            var child = VisualTreeHelper.GetChild(from, i);
            yield return child;
            foreach (var deeper in Descendants(child)) yield return deeper;
        }
    }

    public void Zoom(double by)
    {
        Settings.Zoom = by == 0 ? 1 : Math.Min(1.6, Math.Max(0.9, Math.Round(Settings.Zoom + by, 2)));
        ApplyZoom();
    }

    void ApplyZoom()
    {
        var windowsTextSize = Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Accessibility", "TextScaleFactor", 100) as int? ?? 100;
        var scale = Settings.Zoom * Math.Min(225, Math.Max(100, windowsTextSize)) / 100;
        root.LayoutTransform = new ScaleTransform(scale, scale);
        var screen = SystemParameters.WorkArea;
        MinWidth = Math.Min(720 * scale, screen.Width);
        MinHeight = Math.Min(520 * scale, screen.Height);
        if (IsLoaded) return;
        Width = Math.Min(1010 * scale, screen.Width * 0.96);
        Height = Math.Min(716 * scale, screen.Height * 0.96);
    }

    void OnKey(object sender, KeyEventArgs e)
    {
        if (e.IsRepeat && e.Key == Key.Enter) { e.Handled = true; return; }
        if (e.Key == Key.F5 && Page == Page.Home) { Flow.Check(); e.Handled = true; }
        else if (e.Key == Key.Escape && Page != Page.Home) { Open(Page.Home); e.Handled = true; }
        else if (Keyboard.Modifiers == ModifierKeys.Control)
        {
            if (e.Key is Key.OemPlus or Key.Add) Zoom(0.1);
            else if (e.Key is Key.OemMinus or Key.Subtract) Zoom(-0.1);
            else if (e.Key is Key.D0 or Key.NumPad0) Zoom(0);
            else return;
            e.Handled = true;
        }
    }

    void OnWindowsLookChanged(object sender, UserPreferenceChangedEventArgs e)
    {
        if (e.Category is not (UserPreferenceCategory.General or UserPreferenceCategory.Color or UserPreferenceCategory.Accessibility)) return;
        Dispatcher.BeginInvoke(new Action(() => { Palette.Apply(Application.Current.Resources); ApplyZoom(); Open(Page); }));
    }

    void OnClosing(object sender, System.ComponentModel.CancelEventArgs e)
    {
        if (ClosesForGood || Demo.On || !(Flow.IsWorking || Flow.FollowsGame)) return;
        e.Cancel = true;
        Hide();
        if (Flow.IsWorking) Flow.WorkOnUnseen();
    }

    public void ShowInFront()
    {
        if (!IsVisible) Show();
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        if (Activate()) return;
        Topmost = true;
        Topmost = false;
    }

    public void CloseForGood()
    {
        ClosesForGood = true;
        Close();
    }
}

// The scene takes the room the words leave, between its own smallest and largest height.
sealed class SceneAndWords : DockPanel
{
    readonly Scene scene;
    readonly ScrollViewer view;

    public SceneAndWords(Scene scene, UIElement words, ScrollViewer view)
    {
        (this.scene, this.view) = (scene, view);
        SetDock(scene, Dock.Top);
        Children.Add(scene);
        Children.Add(words);
        view.SizeChanged += OnViewSized;
        Unloaded += (_, _) => view.SizeChanged -= OnViewSized;
    }

    void OnViewSized(object sender, SizeChangedEventArgs e) => InvalidateMeasure();

    protected override Size MeasureOverride(Size available)
    {
        var words = Children[1];
        words.Measure(new Size(available.Width, double.PositiveInfinity));
        scene.Height = Math.Min(scene.MaxHeight, Math.Max(scene.MinHeight, view.ActualHeight - words.DesiredSize.Height));
        return base.MeasureOverride(available);
    }
}
