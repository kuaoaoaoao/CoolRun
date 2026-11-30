using Avalonia.Controls;
using Avalonia.Interactivity;

namespace CoolRun.Controls;

/// <summary>一个只有输入框的小对话框，用来起分组名。</summary>
public partial class GroupNameDialog : Window
{
    public GroupNameDialog()
    {
        InitializeComponent();
        Opened += (_, _) => NameBox.Focus();
    }

    private void OnConfirmClicked(object? sender, RoutedEventArgs e) => Close(NameBox.Text);

    private void OnCancelClicked(object? sender, RoutedEventArgs e) => Close(null);
}
