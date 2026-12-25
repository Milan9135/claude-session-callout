# The settings window. -Screenshot saves a picture of it and closes, for the README.
param([Parameter(Mandatory)][string]$DataDir, [string]$Screenshot)

$ErrorActionPreference = 'Stop'
$env:CLAUDE_PLUGIN_DATA = $DataDir
. (Join-Path $PSScriptRoot 'voice.ps1')
Add-Type -AssemblyName PresentationFramework, System.Windows.Forms, System.Speech

$window = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Session Callout settings" Width="460" SizeToContent="Height" ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI" FontSize="14" Background="#FAFAF8" Foreground="#222222" UseLayoutRounding="True">
  <Window.Resources>
    <Style TargetType="Button"><Setter Property="Padding" Value="12,6"/></Style>
    <Style TargetType="CheckBox"><Setter Property="Margin" Value="0,6"/><Setter Property="VerticalContentAlignment" Value="Center"/></Style>
    <Style x:Key="H" TargetType="TextBlock"><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Margin" Value="0,18,0,6"/></Style>
  </Window.Resources>
  <StackPanel Margin="24,18,24,22">
    <CheckBox x:Name="Speak" Content="Speak when a session needs me"/>
    <CheckBox x:Name="Done" Content="Also tell me when work is finished" Margin="22,6,0,6"/>
    <TextBlock Style="{StaticResource H}" Text="Voice"/>
    <ComboBox x:Name="Voice" Padding="8,6" MaxDropDownHeight="380" AutomationProperties.Name="Voice"/>
    <TextBlock x:Name="VoiceNote" TextWrapping="Wrap" Margin="0,6,0,0" FontSize="12.5" Foreground="#555555"/>
    <WrapPanel Margin="0,8,0,0">
      <Button x:Name="Sample" Content="Play sample" Margin="0,0,8,0"/>
      <Button x:Name="Add" Content="Add your own model..." Margin="0,0,8,0"/>
      <Button x:Name="Install" Content="Download natural voices (157 MB)" Margin="0,8,0,0"/>
    </WrapPanel>
    <DockPanel Margin="0,16,0,0"><TextBlock x:Name="SpeedText" Width="110"/><Slider x:Name="Speed" Minimum="0.5" Maximum="2" TickFrequency="0.1" IsSnapToTickEnabled="True" AutomationProperties.Name="Speed"/></DockPanel>
    <DockPanel Margin="0,10,0,0"><TextBlock x:Name="VolumeText" Width="110"/><Slider x:Name="Volume" Minimum="0" Maximum="100" TickFrequency="5" IsSnapToTickEnabled="True" AutomationProperties.Name="Volume"/></DockPanel>
    <TextBlock Style="{StaticResource H}" Text="Behavior"/>
    <CheckBox x:Name="Ai" Content="Summarize with Claude Haiku (uses a little of your plan)"/>
    <CheckBox x:Name="Quiet" Content="Stay quiet when I'm already on that session"/>
    <DockPanel Margin="22,4,0,0"><TextBlock x:Name="AwayText" Width="210"/><Slider x:Name="Away" Minimum="1" Maximum="30" TickFrequency="1" IsSnapToTickEnabled="True" AutomationProperties.Name="Minutes before it assumes you left"/></DockPanel>
    <DockPanel Margin="0,22,0,0" LastChildFill="False">
      <Button x:Name="Save" Content="Save" DockPanel.Dock="Right" IsDefault="True" MinWidth="90"/>
      <Button x:Name="Cancel" Content="Cancel" DockPanel.Dock="Right" IsCancel="True" Margin="0,0,8,0" MinWidth="90"/>
    </DockPanel>
    <TextBlock x:Name="Status" TextWrapping="Wrap" Margin="0,12,0,0" Foreground="#555555" AutomationProperties.LiveSetting="Polite"/>
  </StackPanel>
</Window>
'@)
$ui = @{}
foreach ($n in 'Speak', 'Done', 'Voice', 'VoiceNote', 'Sample', 'Add', 'Install', 'Speed', 'SpeedText', 'Volume', 'VolumeText', 'Ai', 'Quiet', 'Away', 'AwayText', 'Save', 'Cancel', 'Status') { $ui[$n] = $window.FindName($n) }

$config = Get-Config
$models = New-Object Collections.ArrayList
foreach ($m in @($config.customModels)) { if ($m) { [void]$models.Add([string]$m) } }

function Add-Choice([string]$Label, [string]$Id) {
    $item = New-Object Windows.Controls.ComboBoxItem
    $item.Content = $Label
    $item.Tag = $Id
    if (-not $Id) { $item.IsEnabled = $false; $item.FontWeight = 'SemiBold' }   # a group heading
    [void]$ui.Voice.Items.Add($item)
}

function Update-Voices([string]$Selected) {
    $installed = Test-Path -LiteralPath $engineExe
    $ui.Voice.Items.Clear()
    if ($installed) {
        Add-Choice 'Natural voices'
        foreach ($v in $kokoroVoices.GetEnumerator()) {
            $accent = if ($v.Value -ge 20) { 'British' } else { 'American' }
            Add-Choice ("$($v.Key.Substring(0, 1).ToUpper())$($v.Key.Substring(1)) ($accent)") "kokoro:$($v.Key)"
        }
        if ($models.Count) { Add-Choice 'Your models' }
        foreach ($m in $models) { Add-Choice (Split-Path $m -Leaf) "model:$m" }
    }
    Add-Choice 'Windows voices'
    foreach ($v in (New-Object Speech.Synthesis.SpeechSynthesizer).GetInstalledVoices()) {
        Add-Choice ($v.VoiceInfo.Name -replace '^Microsoft | Desktop$') "windows:$($v.VoiceInfo.Name)"
    }
    $choices = @($ui.Voice.Items | Where-Object { $_.Tag })
    $match = @($choices | Where-Object { $_.Tag -eq $Selected }) + @($choices | Where-Object { $_.Tag -like '*Zira*' }) + $choices
    $ui.Voice.SelectedItem = $match[0]
    $ui.Install.Visibility = if ($installed) { 'Collapsed' } else { 'Visible' }
    $ui.Add.IsEnabled = $installed
    $ui.Add.ToolTip = if ($installed) { 'A folder with a Piper or Kokoro voice in sherpa-onnx format' } else { 'Download the natural voices first' }
}

function Read-Form {
    $new = Get-Config
    $values = @{
        muted = -not $ui.Speak.IsChecked; announceDone = [bool]$ui.Done.IsChecked; customModels = [string[]]@($models); speed = [Math]::Round($ui.Speed.Value, 1)
        volume = [int]$ui.Volume.Value; aiSummary = [bool]$ui.Ai.IsChecked; quietWhenViewing = [bool]$ui.Quiet.IsChecked
        awayMinutes = [int]$ui.Away.Value; voice = $ui.Voice.SelectedItem.Tag
    }
    foreach ($k in $values.Keys) { $new | Add-Member -Force -NotePropertyName $k -NotePropertyValue $values[$k] }
    $new
}

function Start-Helper([string]$Script, [string]$Arguments, [string]$Busy, [scriptblock]$Done) {
    # Runs a script in its own process, so the window never freezes.
    $psi = New-Object Diagnostics.ProcessStartInfo 'powershell.exe', "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\$Script`" $Arguments"
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $script:helper = [Diagnostics.Process]::Start($psi)
    $script:helperDone = $Done
    $ui.Sample.IsEnabled = $ui.Install.IsEnabled = $false
    $ui.Status.Text = $Busy
    $timer.Start()
}
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(300)
$timer.Add_Tick({
    if (-not $helper.HasExited) { return }
    $timer.Stop()
    $ui.Sample.IsEnabled = $ui.Install.IsEnabled = $true
    & $helperDone $helper.ExitCode
})

$showValues = {
    $ui.VoiceNote.Text = if ("$($ui.Voice.SelectedItem.Tag)" -like 'windows:*') { 'Speaks right away, but sounds more robotic. Natural voices take several seconds longer.' }
        else { 'Sounds more natural, but takes several seconds longer to start speaking.' }
    $ui.SpeedText.Text = 'Speed: {0:0.0}x' -f $ui.Speed.Value
    $ui.VolumeText.Text = 'Volume: {0:0}%' -f $ui.Volume.Value
    $ui.AwayText.Text = 'Unless I''ve been away {0:0} min' -f $ui.Away.Value
    $ui.Away.IsEnabled = [bool]$ui.Quiet.IsChecked
    $ui.Done.IsEnabled = [bool]$ui.Speak.IsChecked
}
foreach ($s in 'Speed', 'Volume', 'Away') { $ui[$s].Add_ValueChanged($showValues) }
$ui.Quiet.Add_Click($showValues)
$ui.Speak.Add_Click($showValues)
$ui.Voice.Add_SelectionChanged($showValues)

$ui.Sample.Add_Click({
    $path = Join-Path $dataDir 'sample.json'
    Save-Config (Read-Form) $path
    Start-Helper 'speak.ps1' "-Sample `"$path`"" 'Preparing the sample...' { $ui.Status.Text = '' }
})
$ui.Install.Add_Click({
    Start-Helper 'install-kokoro.ps1' "-DataDir `"$dataDir`"" 'Downloading natural voices. This can take a few minutes.' {
        param($code)
        if ($code) { $ui.Status.Text = 'The download failed. Check your connection and try again.'; return }
        Update-Voices 'kokoro:george'
        $ui.Status.Text = 'Natural voices are ready.'
    }
})
$ui.Add.Add_Click({
    $dialog = New-Object Windows.Forms.FolderBrowserDialog
    $dialog.Description = 'Choose the folder that holds your voice model (.onnx and tokens.txt)'
    if ($dialog.ShowDialog() -ne 'OK') { return }
    try { [void](Get-ModelArguments $dialog.SelectedPath) } catch { $ui.Status.Text = "$_"; return }
    if ($models -notcontains $dialog.SelectedPath) { [void]$models.Add($dialog.SelectedPath) }
    Update-Voices "model:$($dialog.SelectedPath)"
    $ui.Status.Text = 'Model added. Play a sample to check it.'
})
$ui.Save.Add_Click({ Save-Config (Read-Form); $window.Close() })
$ui.Cancel.Add_Click({ $window.Close() })

$ui.Speak.IsChecked = -not $config.muted
$ui.Done.IsChecked = $config.announceDone
$ui.Speed.Value = $config.speed
$ui.Volume.Value = $config.volume
$ui.Ai.IsChecked = $config.aiSummary
$ui.Quiet.IsChecked = $config.quietWhenViewing
$ui.Away.Value = $config.awayMinutes
Update-Voices $config.voice
& $showValues

$window.Add_ContentRendered({
    if ($Screenshot) {
        $root = $window.Content
        $w = [int]$window.ActualWidth; $h = [int]($root.ActualHeight + $root.Margin.Top + $root.Margin.Bottom)
        $visual = New-Object Windows.Media.DrawingVisual
        $dc = $visual.RenderOpen()
        $dc.DrawRectangle($window.Background, $null, (New-Object Windows.Rect 0, 0, $w, $h))
        $dc.DrawRectangle((New-Object Windows.Media.VisualBrush $root), $null, (New-Object Windows.Rect $root.Margin.Left, $root.Margin.Top, $root.ActualWidth, $root.ActualHeight))
        $dc.Close()
        $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap (2 * $w), (2 * $h), 192, 192, ([Windows.Media.PixelFormats]::Pbgra32)
        $bitmap.Render($visual)
        $png = New-Object Windows.Media.Imaging.PngBitmapEncoder
        $png.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
        $fs = [IO.File]::Create($Screenshot)
        $png.Save($fs); $fs.Close()
        $window.Close()
        return
    }
    # Opened from the background, so ask Windows to bring it forward.
    $window.Topmost = $true; [void]$window.Activate(); $window.Topmost = $false
})
[void]$window.ShowDialog()
