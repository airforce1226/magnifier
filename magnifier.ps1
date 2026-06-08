# magnifier.ps1 - 자유롭게 옮길 수 있는 직사각형 돋보기(루페)
# 기본: 박스를 드래그해 원하는 위치로 이동, 그 자리를 확대해서 보여줌
# 조작:
#   - 박스를 마우스로 드래그   → 위치 이동
#   - 마우스 휠               → 확대 배율 +/-
#   - Ctrl + 휠               → 박스 크기 조절
#   - 우클릭                  → 메뉴(배율 / 마우스 따라가기 / 부드럽게 / 종료)
#   - 더블클릭                → 마우스 따라가기 모드 켜기/끄기
# 실행: powershell -STA -ExecutionPolicy Bypass -File magnifier.ps1

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Native {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    // 캡처에서 자기 자신을 제외 → 무한 반복(피드백) 방지 (Win10 2004+/Win11)
    [DllImport("user32.dll")] public static extern bool SetWindowDisplayAffinity(IntPtr hWnd, uint dwAffinity);
    public const uint WDA_NONE = 0x0;
    public const uint WDA_EXCLUDEFROMCAPTURE = 0x11;
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr hWnd, int nIndex);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);
    public const int GWL_EXSTYLE      = -20;
    public const int WS_EX_TOOLWINDOW = 0x80;
}
"@
[Native]::SetProcessDPIAware() | Out-Null

# ---- 상태값 ----
$script:zoom        = 2.0     # 배율
$script:boxW        = 460     # 박스 가로
$script:boxH        = 320     # 박스 세로
$script:smooth      = $false  # 부드럽게(보간) / 픽셀 선명
$script:followMouse = $false  # 마우스 따라가기 모드
$script:dragging    = $false
$script:dragOff     = New-Object System.Drawing.Point 0,0

# ---- 박스 창 ----
$form = New-Object System.Windows.Forms.Form
$form.FormBorderStyle = 'None'
$form.TopMost         = $true
$form.ShowInTaskbar   = $false
$form.StartPosition   = 'Manual'
$form.Width           = $script:boxW
$form.Height          = $script:boxH
$form.BackColor       = 'Black'
$form.Location        = New-Object System.Drawing.Point 400, 300

$pb = New-Object System.Windows.Forms.PictureBox
$pb.Dock     = 'Fill'
$pb.SizeMode = 'Normal'
$pb.Cursor   = [System.Windows.Forms.Cursors]::SizeAll
$form.Controls.Add($pb)

$form.Add_HandleCreated({
    # 작업표시줄에 안 뜨게 + 캡처 제외 적용
    $ex = [Native]::GetWindowLong($form.Handle, [Native]::GWL_EXSTYLE)
    [Native]::SetWindowLong($form.Handle, [Native]::GWL_EXSTYLE, ($ex -bor [Native]::WS_EX_TOOLWINDOW)) | Out-Null
    [Native]::SetWindowDisplayAffinity($form.Handle, [Native]::WDA_EXCLUDEFROMCAPTURE) | Out-Null
})

# ---- 드래그 이동 ----
$pb.Add_MouseDown({
    if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left -and -not $script:followMouse) {
        $script:dragging = $true
        $script:dragOff  = New-Object System.Drawing.Point $_.X, $_.Y
    }
})
$pb.Add_MouseMove({
    if ($script:dragging) {
        $form.Left += ($_.X - $script:dragOff.X)
        $form.Top  += ($_.Y - $script:dragOff.Y)
    }
})
$pb.Add_MouseUp({ $script:dragging = $false })
$pb.Add_DoubleClick({ $script:followMouse = -not $script:followMouse })

# ---- 휠: 배율 / Ctrl+휠: 크기 ----
$pb.Add_MouseWheel({
    $ctrl = ([System.Windows.Forms.Control]::ModifierKeys -band [System.Windows.Forms.Keys]::Control) -ne 0
    if ($ctrl) {
        $step = [int]([Math]::Sign($_.Delta) * 40)
        $script:boxW = [Math]::Max(160, [Math]::Min(1200, $script:boxW + $step))
        $script:boxH = [int]($script:boxW * 0.7)
        $form.Size   = New-Object System.Drawing.Size $script:boxW, $script:boxH
    } else {
        if ($_.Delta -gt 0) { $script:zoom = [Math]::Min(8.0, $script:zoom + 0.5) }
        else                { $script:zoom = [Math]::Max(1.5, $script:zoom - 0.5) }
    }
})

# ---- 트레이 아이콘 + 우클릭 메뉴 ----
$tray = New-Object System.Windows.Forms.NotifyIcon
$tray.Icon = [System.Drawing.SystemIcons]::Application
$tray.Text = "돋보기 (Magnifier)"
$tray.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip

$zoomItem = New-Object System.Windows.Forms.ToolStripMenuItem("배율")
foreach ($z in @(1.5, 2.0, 3.0, 4.0, 6.0)) {
    $mi = New-Object System.Windows.Forms.ToolStripMenuItem("${z}x")
    $mi.Tag = $z
    $mi.Add_Click({ $script:zoom = [double]$this.Tag })
    $zoomItem.DropDownItems.Add($mi) | Out-Null
}

$followItem = New-Object System.Windows.Forms.ToolStripMenuItem("마우스 따라가기")
$followItem.CheckOnClick = $true
$followItem.Add_Click({ $script:followMouse = $this.Checked })

$smoothItem = New-Object System.Windows.Forms.ToolStripMenuItem("부드럽게 보기")
$smoothItem.CheckOnClick = $true
$smoothItem.Add_Click({ $script:smooth = $this.Checked })

$exitItem = New-Object System.Windows.Forms.ToolStripMenuItem("종료")
$exitItem.Add_Click({
    $script:timer.Stop()
    $tray.Visible = $false
    $form.Close()
    [System.Windows.Forms.Application]::Exit()
})

$menu.Items.Add($zoomItem)   | Out-Null
$menu.Items.Add($followItem) | Out-Null
$menu.Items.Add($smoothItem) | Out-Null
$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$menu.Items.Add($exitItem)   | Out-Null
$form.ContextMenuStrip = $menu
$pb.ContextMenuStrip   = $menu
$tray.ContextMenuStrip = $menu

# ---- 갱신 타이머 ----
$script:timer = New-Object System.Windows.Forms.Timer
$script:timer.Interval = 30

$script:timer.Add_Tick({
    try {
        $z  = $script:zoom
        $w  = $form.ClientSize.Width
        $h  = $form.ClientSize.Height
        if ($w -lt 2 -or $h -lt 2) { return }

        # 마우스 따라가기면 박스 중심을 커서로 이동
        if ($script:followMouse) {
            $cur = [System.Windows.Forms.Cursor]::Position
            $scr = [System.Windows.Forms.Screen]::FromPoint($cur).Bounds
            $lx = [Math]::Max($scr.Left,  [Math]::Min($scr.Right  - $w, $cur.X - [int]($w/2)))
            $ly = [Math]::Max($scr.Top,   [Math]::Min($scr.Bottom - $h, $cur.Y - [int]($h/2)))
            $form.Location = New-Object System.Drawing.Point $lx, $ly
        }

        # 박스 중심 기준 원본 영역 (박스는 캡처에서 제외되므로 뒤 내용이 잡힘)
        $srcW = [Math]::Max(1, [int]($w / $z))
        $srcH = [Math]::Max(1, [int]($h / $z))
        $cx   = $form.Left + [int]($w / 2)
        $cy   = $form.Top  + [int]($h / 2)
        $srcX = $cx - [int]($srcW / 2)
        $srcY = $cy - [int]($srcH / 2)

        $bmp = New-Object System.Drawing.Bitmap $srcW, $srcH
        $g   = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($srcX, $srcY, 0, 0, (New-Object System.Drawing.Size $srcW, $srcH))
        $g.Dispose()

        $out = New-Object System.Drawing.Bitmap $w, $h
        $og  = [System.Drawing.Graphics]::FromImage($out)
        $og.InterpolationMode = if ($script:smooth) { 'HighQualityBicubic' } else { 'NearestNeighbor' }
        $og.PixelOffsetMode   = 'Half'
        $og.DrawImage($bmp, 0, 0, $w, $h)

        # 중앙 십자선 + 테두리 + 배율 표시
        $penC = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(150, 255, 50, 50)), 1
        $og.DrawLine($penC, ($w/2), ($h/2 - 9), ($w/2), ($h/2 + 9))
        $og.DrawLine($penC, ($w/2 - 9), ($h/2), ($w/2 + 9), ($h/2))
        $col = if ($script:followMouse) { [System.Drawing.Color]::FromArgb(230,255,170,0) } else { [System.Drawing.Color]::FromArgb(230,0,200,255) }
        $penB = New-Object System.Drawing.Pen $col, 3
        $og.DrawRectangle($penB, 1, 1, ($w - 3), ($h - 3))
        $fnt = New-Object System.Drawing.Font "Segoe UI", 9, ([System.Drawing.FontStyle]::Bold)
        $bgRect = New-Object System.Drawing.Rectangle 6, 6, 92, 20
        $og.FillRectangle((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150,0,0,0))), $bgRect)
        $lbl = ("{0:0.0}x" -f $z) + $(if ($script:followMouse) { "  follow" } else { "" })
        $og.DrawString($lbl, $fnt, [System.Drawing.Brushes]::White, 9, 8)
        $fnt.Dispose(); $penC.Dispose(); $penB.Dispose(); $og.Dispose(); $bmp.Dispose()

        if ($pb.Image) { $pb.Image.Dispose() }
        $pb.Image = $out
    } catch { }
})

$form.Add_Shown({ $script:timer.Start(); $pb.Focus() | Out-Null })
$form.Add_FormClosed({ $tray.Visible = $false; $script:timer.Stop() })

[System.Windows.Forms.Application]::EnableVisualStyles()
$form.Show()
[System.Windows.Forms.Application]::Run()
