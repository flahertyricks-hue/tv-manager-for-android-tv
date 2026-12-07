# TV 装机助手 v2
# 装 APK / 看设备信息 / 换壁纸（对接 CleanYourTV 桌面）/ 桌面与精简开关
# 依赖：Windows 自带 PowerShell + adb.exe

param(
    [switch]$Info,
    [string]$Wallpaper,
    [string]$WallpaperMode = 'single',
    [int]$RotateMinutes = 30,
    [string]$SetHome,
    [string]$StartTab
)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$script:BaseDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:CfgFile = Join-Path $script:BaseDir 'tvip.txt'
$script:Adb = $null

$script:HomePkg = 'com.gathin.tvhome'
$script:HomeAct = 'com.gathin.tvhome.MainActivity'
$script:StockPkg = 'com.jamdeo.tv.vod'
$script:StockAct = 'com.ju.main.launcher.LauncherActivity'
$script:BloatList = @(
    'com.jamdeo.tv.vod', 'com.hisense.service.ad', 'com.hisense.platformreport',
    'com.hisense.logupload', 'com.hisense.demonstrate', 'com.hisense.electronictutorial',
    'com.hisense.hotelmenu', 'com.meetingroom'
)

function Find-Adb {
    $cands = New-Object System.Collections.Generic.List[string]
    try {
        foreach ($root in @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, $env:ANDROID_SDK_HOME)) {
            if ($root -and $root.Trim()) { $cands.Add([System.IO.Path]::Combine($root, 'platform-tools\adb.exe')) }
        }
        if ($env:LOCALAPPDATA) { $cands.Add([System.IO.Path]::Combine($env:LOCALAPPDATA, 'Android\Sdk\platform-tools\adb.exe')) }
    } catch { }
    $cands.Add('D:\Android\Sdk\platform-tools\adb.exe')
    $cands.Add('C:\Android\Sdk\platform-tools\adb.exe')
    $cands.Add('D:\platform-tools\adb.exe')
    $cands.Add('C:\platform-tools\adb.exe')
    $cands.Add([System.IO.Path]::Combine($script:BaseDir, 'adb.exe'))
    foreach ($c in $cands) {
        try { if ($c -and (Test-Path -LiteralPath $c)) { return $c } } catch { }
    }
    $cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Get-LocalApkPkg([string]$apk) {
    if (-not $script:Aapt) { $script:Aapt = Find-Aapt }
    if (-not $script:Aapt -or -not $apk -or -not (Test-Path -LiteralPath $apk)) { return '' }
    try {
        $res = (& $script:Aapt dump badging $apk 2>&1 | Out-String)
        if ($res -match "package: name='([^']+)'") { return $matches[1] }
    } catch { }
    return ''
}

function Get-SavedIp {
    if (Test-Path -LiteralPath $script:CfgFile) {
        $s = (Get-Content -LiteralPath $script:CfgFile -Raw).Trim()
        if ($s) { return $s }
    }
    return ''
}

function Save-Ip($ip) {
    try { Set-Content -LiteralPath $script:CfgFile -Value $ip -Encoding utf8 } catch { }
}

function Adb {
    param([string[]]$a)
    return (& $script:Adb @a 2>&1 | Out-String)
}

function Connect-TV([string]$ip, [scriptblock]$log) {
    if (-not $script:Adb) { $script:Adb = Find-Adb }
    if (-not $script:Adb) { if ($log) { & $log '× 没找到 adb.exe，请把 adb.exe 放到本文件夹或安装 Android SDK' }; return $false }
    if (-not $ip) { if ($log) { & $log '× 请填写电视地址，例如 192.168.1.100:5555' }; return $false }

    $devs = Adb @('devices')
    if ($devs -match [regex]::Escape($ip) + '\s+device') { return $true }

    if ($log) { & $log "正在连接 $ip ..." }
    [void](Adb @('connect', $ip))
    Start-Sleep -Milliseconds 1200
    $devs = Adb @('devices')
    if ($devs -match [regex]::Escape($ip) + '\s+device') {
        Save-Ip $ip
        if ($log) { & $log "√ 已连接 $ip" }
        return $true
    }
    if ($devs -match [regex]::Escape($ip) + '\s+unauthorized') {
        if ($log) { & $log '! 电视还没授权：请看电视上的“允许 USB 调试”弹窗，勾上“一律允许”再点确定，然后重试。' }
        return $false
    }
    if ($log) { & $log "× 连不上 $ip：检查电视是否开机、是否同一 WiFi、电视的“电视调试”开关是否打开。" }
    return $false
}

function Get-DeviceInfo([string]$ip) {
    $r = [ordered]@{}
    $dump = Adb @('-s', $ip, 'shell', 'getprop')
    $props = @{}
    foreach ($line in ($dump -split "`r?`n")) {
        if ($line -match '^\[(.+?)\]: \[(.*)\]$') { $props[$matches[1]] = $matches[2] }
    }
    $r['电视地址'] = $ip
    $r['品牌'] = $props['ro.product.brand']
    $r['厂商'] = $props['ro.product.manufacturer']
    $r['型号'] = $props['ro.product.model']
    $r['设备代号'] = $props['ro.product.device']
    $r['主板'] = $props['ro.product.board']
    $r['系统版本'] = ($props['ro.build.version.release'] + ' (SDK ' + $props['ro.build.version.sdk'] + ')')
    $r['系统编译'] = $props['ro.build.display.id']
    $r['CPU 架构'] = $props['ro.product.cpu.abilist']
    $r['序列号'] = $props['ro.serialno']
    $r['产品机型'] = $props['ro.product.name']

    $wmSize = Adb @('-s', $ip, 'shell', 'wm', 'size')
    if ($wmSize -match '(\d+)x(\d+)') { $r['屏幕分辨率'] = ($matches[1] + ' × ' + $matches[2]) }
    $wmDpi = Adb @('-s', $ip, 'shell', 'wm', 'density')
    if ($wmDpi -match '(\d+)') { $r['屏幕密度'] = ($matches[1] + ' dpi') }

    $mem = Adb @('-s', $ip, 'shell', 'cat', '/proc/meminfo')
    if ($mem -match 'MemTotal:\s+(\d+)') { $r['内存总量'] = ('{0:N1} GB' -f ([double]$matches[1] / 1048576)) }
    if ($mem -match 'MemAvailable:\s+(\d+)') { $r['可用内存'] = ('{0:N0} MB' -f ([double]$matches[1] / 1024)) }

    $df = Adb @('-s', $ip, 'shell', 'df', '/data')
    foreach ($line in ($df -split "`r?`n")) {
        if ($line -match '^\S+\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)%') {
            $totalGb = [double]$matches[1] / 1048576
            $usedGb = [double]$matches[2] / 1048576
            $freeGb = [double]$matches[3] / 1048576
            $r['存储空间'] = ('{0:N1} GB 已用 / 共 {1:N1} GB（剩 {2:N1} GB）' -f $usedGb, $totalGb, $freeGb)
            break
        }
    }

    $pkgs = Adb @('-s', $ip, 'shell', 'pm', 'list', 'packages')
    $r['已装应用总数'] = (($pkgs -split "`r?`n" | Where-Object { $_ -like 'package:*' }).Count)
    $tp = Adb @('-s', $ip, 'shell', 'pm', 'list', 'packages', '-3')
    $r['第三方应用数'] = (($tp -split "`r?`n" | Where-Object { $_ -like 'package:*' }).Count)

    $homeComp = Adb @('-s', $ip, 'shell', 'cmd', 'package', 'resolve-activity', '--brief', '-a', 'android.intent.action.MAIN', '-c', 'android.intent.category.HOME')
    foreach ($line in ($homeComp -split "`r?`n")) {
        if ($line -match '(\S+/\S+)') { $r['当前桌面'] = $matches[1]; break }
    }
    $ipAddr = Adb @('-s', $ip, 'shell', 'ip', 'addr', 'show', 'wlan0')
    if ($ipAddr -match 'inet (\d+\.\d+\.\d+\.\d+)') { $r['电视内网 IP'] = $matches[1] }
    $r['系统指纹'] = (Adb @('-s', $ip, 'shell', 'getprop', 'ro.build.fingerprint')).Trim()
    return $r
}

function Make-WallpaperImage([string]$src, [string]$dst, [int]$w, [int]$h) {
    $img = [System.Drawing.Image]::FromFile($src)
    try {
        $bmp = New-Object System.Drawing.Bitmap $w, $h
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try {
            $g.Clear([System.Drawing.Color]::Black)
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $scale = [Math]::Max($w / $img.Width, $h / $img.Height)
            $nw = [int]($img.Width * $scale)
            $nh = [int]($img.Height * $scale)
            $x = [int](($w - $nw) / 2)
            $y = [int](($h - $nh) / 2)
            $g.DrawImage($img, $x, $y, $nw, $nh)
        } finally { $g.Dispose() }
        $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
        $ep = New-Object System.Drawing.Imaging.EncoderParameters 1
        $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 92
        $bmp.Save($dst, $codec, $ep)
        $bmp.Dispose()
    } finally { $img.Dispose() }
}

function Push-ToApp([string]$ip, [string]$local, [string]$relPath) {
    [void](Adb @('-s', $ip, 'push', $local, '/data/local/tmp/_cyt_push'))
    $out = Adb @('-s', $ip, 'shell', ('content write --uri content://com.gathin.tvhome.theme/' + $relPath + ' < /data/local/tmp/_cyt_push'))
    [void](Adb @('-s', $ip, 'shell', 'rm', '-f', '/data/local/tmp/_cyt_push'))
    return $out
}

function Restart-Launcher([string]$ip) {
    [void](Adb @('-s', $ip, 'shell', 'am', 'force-stop', $script:HomePkg))
    Start-Sleep -Milliseconds 600
    [void](Adb @('-s', $ip, 'shell', 'am', 'start', '-n', ($script:HomePkg + '/' + $script:HomeAct)))
}

function Set-TVWallpaper([string]$ip, [string]$imagePath, [string]$mode, [int]$rotateMin, [scriptblock]$log) {
    if (-not (Test-Path -LiteralPath $imagePath)) { if ($log) { & $log '× 图片不存在' }; return $false }

    $w = 1920; $h = 1080
    $wm = Adb @('-s', $ip, 'shell', 'wm', 'size')
    if ($wm -match '(\d+)x(\d+)') { $w = [int]$matches[1]; $h = [int]$matches[2] }

    $tmp = Join-Path $env:TEMP ('cyt_wp_' + [guid]::NewGuid().ToString('N') + '.jpg')
    if ($log) { & $log ("处理图片 → {0}×{1}" -f $w, $h) }
    Make-WallpaperImage $imagePath $tmp $w $h

    if ($mode -eq 'rotate') {
        $name = 'wp_' + (Get-Date).ToString('yyyyMMdd_HHmmss') + '.jpg'
        $out = Push-ToApp $ip $tmp ('wallpapers/' + $name)
        if ($log) { & $log ('写入轮播图 ' + $name + ' → ' + $out.Trim()) }
        $cfg = '{"wallpaper":true,"sky_intensity":0,"wallpaper_dim":0,"wallpaper_rotation_minutes":' + $rotateMin + '}'
    } else {
        $out = Push-ToApp $ip $tmp 'wallpaper.jpg'
        if ($log) { & $log ('写入 wallpaper.jpg → ' + $out.Trim()) }
        $cfg = '{"wallpaper":true,"sky_intensity":0,"wallpaper_dim":0}'
    }

    $cfgFile = Join-Path $env:TEMP ('cyt_cfg_' + [guid]::NewGuid().ToString('N') + '.json')
    Set-Content -LiteralPath $cfgFile -Value $cfg -Encoding utf8 -NoNewline
    [void](Push-ToApp $ip $cfgFile 'config.json')
    Remove-Item $cfgFile -Force -ErrorAction SilentlyContinue
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue

    Restart-Launcher $ip
    if ($log) { & $log '√ 已应用，桌面已刷新' }
    return $true
}

function Switch-Home([string]$ip, [string]$which, [scriptblock]$log) {
    if ($which -eq 'stock') {
        [void](Adb @('-s', $ip, 'shell', 'pm', 'enable', $script:StockPkg))
        [void](Adb @('-s', $ip, 'shell', 'cmd', 'package', 'set-home-activity', ($script:StockPkg + '/' + $script:StockAct)))
        [void](Adb @('-s', $ip, 'shell', 'am', 'start', '-n', ($script:StockPkg + '/' + $script:StockAct)))
        if ($log) { & $log '√ 已切回聚好看' }
        return $true
    }
    [void](Adb @('-s', $ip, 'shell', 'cmd', 'package', 'set-home-activity', ($script:HomePkg + '/' + $script:HomeAct)))
    Start-Sleep -Milliseconds 500
    $curHome = Adb @('-s', $ip, 'shell', 'cmd', 'package', 'resolve-activity', '--brief', '-a', 'android.intent.action.MAIN', '-c', 'android.intent.category.HOME')
    if ($curHome -notmatch [regex]::Escape($script:HomePkg)) {
        [void](Adb @('-s', $ip, 'shell', 'pm', 'disable-user', '--user', '0', $script:StockPkg))
        Start-Sleep -Milliseconds 500
        [void](Adb @('-s', $ip, 'shell', 'cmd', 'package', 'set-home-activity', ($script:HomePkg + '/' + $script:HomeAct)))
    }
    Restart-Launcher $ip
    if ($log) { & $log '√ 已切到新桌面' }
    return $true
}

# ---------------- 无界面模式 ----------------
if ($Info -or $Wallpaper -or $SetHome) {
    $ip = Get-SavedIp
    $conLog = { param($m) Write-Host $m }
    if (-not (Connect-TV $ip $conLog)) { exit 1 }
    if ($Info) {
        $d = Get-DeviceInfo $ip
        foreach ($k in $d.Keys) { '{0,-12}{1}' -f $k, $d[$k] }
        exit 0
    }
    if ($Wallpaper) {
        if (Set-TVWallpaper $ip $Wallpaper $WallpaperMode $RotateMinutes $conLog) { exit 0 } else { exit 1 }
    }
    if ($SetHome) { [void](Switch-Home $ip $SetHome $conLog); exit 0 }
    exit 0
}

# ---------------- 界面 ----------------
$form = New-Object System.Windows.Forms.Form
$form.Text = 'TV 装机助手'
$form.Size = New-Object System.Drawing.Size(880, 730)
$form.MinimumSize = New-Object System.Drawing.Size(840, 680)
$form.StartPosition = 'CenterScreen'
$form.BackColor = [System.Drawing.Color]::FromArgb(24, 26, 32)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10)

$font9 = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)
$fontMono = New-Object System.Drawing.Font('Consolas', 9)

$lblIp = New-Object System.Windows.Forms.Label
$lblIp.Text = '电视地址'
$lblIp.Location = New-Object System.Drawing.Point(16, 14)
$lblIp.AutoSize = $true
$form.Controls.Add($lblIp)

$txtIp = New-Object System.Windows.Forms.TextBox
$txtIp.Location = New-Object System.Drawing.Point(84, 10)
$txtIp.Size = New-Object System.Drawing.Size(170, 26)
$txtIp.Text = (Get-SavedIp)
$txtIp.BackColor = [System.Drawing.Color]::FromArgb(40, 44, 54)
$txtIp.ForeColor = [System.Drawing.Color]::White
$txtIp.BorderStyle = 'FixedSingle'
$form.Controls.Add($txtIp)

$btnConnect = New-Object System.Windows.Forms.Button
$btnConnect.Text = '连接电视'
$btnConnect.Location = New-Object System.Drawing.Point(262, 8)
$btnConnect.Size = New-Object System.Drawing.Size(96, 30)
$btnConnect.FlatStyle = 'Flat'
$btnConnect.BackColor = [System.Drawing.Color]::FromArgb(58, 110, 220)
$btnConnect.ForeColor = [System.Drawing.Color]::White
$btnConnect.FlatAppearance.BorderSize = 0
$form.Controls.Add($btnConnect)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = '未连接'
$lblStatus.Location = New-Object System.Drawing.Point(368, 14)
$lblStatus.AutoSize = $true
$lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(255, 170, 100)
$form.Controls.Add($lblStatus)

$tabs = New-Object System.Windows.Forms.TabControl
$tabs.Location = New-Object System.Drawing.Point(12, 46)
$tabs.Size = New-Object System.Drawing.Size(840, 430)
$tabs.Font = $font9
$form.Controls.Add($tabs)

$tabInstall = New-Object System.Windows.Forms.TabPage
$tabInstall.Text = '装应用'
$tabInstall.BackColor = [System.Drawing.Color]::FromArgb(30, 33, 40)
$tabInfo = New-Object System.Windows.Forms.TabPage
$tabInfo.Text = '电视信息'
$tabInfo.BackColor = [System.Drawing.Color]::FromArgb(30, 33, 40)
$tabWall = New-Object System.Windows.Forms.TabPage
$tabWall.Text = '换壁纸'
$tabWall.BackColor = [System.Drawing.Color]::FromArgb(30, 33, 40)
$tabHome = New-Object System.Windows.Forms.TabPage
$tabHome.Text = '桌面与精简'
$tabHome.BackColor = [System.Drawing.Color]::FromArgb(30, 33, 40)
$tabRemote = New-Object System.Windows.Forms.TabPage
$tabRemote.Text = '遥控与截屏'
$tabRemote.BackColor = [System.Drawing.Color]::FromArgb(30, 33, 40)
$tabManage = New-Object System.Windows.Forms.TabPage
$tabManage.Text = '卸载应用'
$tabManage.BackColor = [System.Drawing.Color]::FromArgb(30, 33, 40)
[void]$tabs.TabPages.Add($tabInstall)
[void]$tabs.TabPages.Add($tabInfo)
[void]$tabs.TabPages.Add($tabWall)
[void]$tabs.TabPages.Add($tabHome)
[void]$tabs.TabPages.Add($tabRemote)
[void]$tabs.TabPages.Add($tabManage)

# 页1 装应用
$lblList = New-Object System.Windows.Forms.Label
$lblList.Text = '要装的 APK（可以把 apk 文件直接拖进窗口）'
$lblList.Location = New-Object System.Drawing.Point(10, 10)
$lblList.AutoSize = $true
$lblList.ForeColor = [System.Drawing.Color]::FromArgb(170, 176, 190)
$tabInstall.Controls.Add($lblList)

$lstApk = New-Object System.Windows.Forms.ListBox
$lstApk.Location = New-Object System.Drawing.Point(10, 34)
$lstApk.Size = New-Object System.Drawing.Size(810, 200)
$lstApk.BackColor = [System.Drawing.Color]::FromArgb(36, 39, 48)
$lstApk.ForeColor = [System.Drawing.Color]::White
$lstApk.BorderStyle = 'FixedSingle'
$lstApk.AllowDrop = $true
$lstApk.HorizontalScrollbar = $true
$tabInstall.Controls.Add($lstApk)

function New-Btn($text, $x, $y, $w, $h) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Location = New-Object System.Drawing.Point($x, $y)
    $b.Size = New-Object System.Drawing.Size($w, $h)
    $b.FlatStyle = 'Flat'
    $b.BackColor = [System.Drawing.Color]::FromArgb(50, 54, 66)
    $b.ForeColor = [System.Drawing.Color]::White
    $b.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(90, 96, 112)
    $b.Font = $font9
    return $b
}

$btnAdd = New-Btn '添加 APK' 10 246 100 34
$tabInstall.Controls.Add($btnAdd)
$btnClear = New-Btn '清空列表' 120 246 90 34
$tabInstall.Controls.Add($btnClear)
$btnInstall = New-Btn '开始安装' 220 246 100 34
$btnInstall.BackColor = [System.Drawing.Color]::FromArgb(60, 150, 90)
$tabInstall.Controls.Add($btnInstall)
$btnListApps = New-Btn '管理已装应用' 330 246 130 34
$tabInstall.Controls.Add($btnListApps)
$btnUninstall = New-Btn '去卸载应用' 470 246 110 34
$tabInstall.Controls.Add($btnUninstall)

# 页2 电视信息
$btnRefreshInfo = New-Btn '刷新信息' 10 12 110 32
$tabInfo.Controls.Add($btnRefreshInfo)
$btnCopyInfo = New-Btn '复制全部' 130 12 100 32
$tabInfo.Controls.Add($btnCopyInfo)

$txtInfo = New-Object System.Windows.Forms.RichTextBox
$txtInfo.Location = New-Object System.Drawing.Point(10, 54)
$txtInfo.Size = New-Object System.Drawing.Size(810, 330)
$txtInfo.BackColor = [System.Drawing.Color]::FromArgb(20, 22, 28)
$txtInfo.ForeColor = [System.Drawing.Color]::FromArgb(215, 225, 235)
$txtInfo.BorderStyle = 'FixedSingle'
$txtInfo.Font = $fontMono
$txtInfo.ReadOnly = $true
$tabInfo.Controls.Add($txtInfo)

# 页3 换壁纸
$lblWall = New-Object System.Windows.Forms.Label
$lblWall.Text = '图片'
$lblWall.Location = New-Object System.Drawing.Point(10, 16)
$lblWall.AutoSize = $true
$lblWall.ForeColor = [System.Drawing.Color]::FromArgb(170, 176, 190)
$tabWall.Controls.Add($lblWall)

$txtWall = New-Object System.Windows.Forms.TextBox
$txtWall.Location = New-Object System.Drawing.Point(56, 12)
$txtWall.Size = New-Object System.Drawing.Size(540, 26)
$txtWall.BackColor = [System.Drawing.Color]::FromArgb(40, 44, 54)
$txtWall.ForeColor = [System.Drawing.Color]::White
$txtWall.BorderStyle = 'FixedSingle'
$tabWall.Controls.Add($txtWall)

$btnPick = New-Btn '选图片' 606 10 90 32
$tabWall.Controls.Add($btnPick)

$picPreview = New-Object System.Windows.Forms.PictureBox
$picPreview.Location = New-Object System.Drawing.Point(10, 52)
$picPreview.Size = New-Object System.Drawing.Size(480, 260)
$picPreview.BackColor = [System.Drawing.Color]::Black
$picPreview.BorderStyle = 'FixedSingle'
$picPreview.SizeMode = 'Zoom'
$tabWall.Controls.Add($picPreview)

$grpMode = New-Object System.Windows.Forms.GroupBox
$grpMode.Text = '应用方式'
$grpMode.Location = New-Object System.Drawing.Point(502, 52)
$grpMode.Size = New-Object System.Drawing.Size(318, 132)
$grpMode.ForeColor = [System.Drawing.Color]::White
$grpMode.Font = $font9
$tabWall.Controls.Add($grpMode)

$rbSingle = New-Object System.Windows.Forms.RadioButton
$rbSingle.Text = '设为壁纸（一张）'
$rbSingle.Location = New-Object System.Drawing.Point(14, 24)
$rbSingle.Size = New-Object System.Drawing.Size(280, 24)
$rbSingle.Checked = $true
$grpMode.Controls.Add($rbSingle)

$rbRotate = New-Object System.Windows.Forms.RadioButton
$rbRotate.Text = '加入轮播（可多张）'
$rbRotate.Location = New-Object System.Drawing.Point(14, 52)
$rbRotate.Size = New-Object System.Drawing.Size(280, 24)
$grpMode.Controls.Add($rbRotate)

$lblMin = New-Object System.Windows.Forms.Label
$lblMin.Text = '轮播间隔(分钟)'
$lblMin.Location = New-Object System.Drawing.Point(14, 86)
$lblMin.AutoSize = $true
$grpMode.Controls.Add($lblMin)

$numMin = New-Object System.Windows.Forms.NumericUpDown
$numMin.Location = New-Object System.Drawing.Point(150, 82)
$numMin.Size = New-Object System.Drawing.Size(80, 26)
$numMin.Minimum = 1
$numMin.Maximum = 1440
$numMin.Value = 30
$grpMode.Controls.Add($numMin)

$btnApplyWall = New-Btn '应用到电视' 502 196 150 42
$btnApplyWall.BackColor = [System.Drawing.Color]::FromArgb(60, 150, 90)
$tabWall.Controls.Add($btnApplyWall)

$btnOffWall = New-Btn '关闭壁纸' 662 196 158 42
$tabWall.Controls.Add($btnOffWall)

$lblWallTip = New-Object System.Windows.Forms.Label
$lblWallTip.Location = New-Object System.Drawing.Point(10, 320)
$lblWallTip.Size = New-Object System.Drawing.Size(480, 60)
$lblWallTip.ForeColor = [System.Drawing.Color]::FromArgb(150, 158, 172)
$lblWallTip.Font = $font9
$lblWallTip.Text = '图片会自动缩放/裁切到电视的真实分辨率（现在是 1920×1080）。单张走 wallpaper.jpg；轮播图放 wallpapers 目录。应用后桌面会立刻重启刷新。'
$tabWall.Controls.Add($lblWallTip)

# 页4 桌面与精简
$lblCurHome = New-Object System.Windows.Forms.Label
$lblCurHome.Location = New-Object System.Drawing.Point(10, 14)
$lblCurHome.AutoSize = $true
$lblCurHome.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 11)
$lblCurHome.Text = '当前桌面：读取中 ...'
$tabHome.Controls.Add($lblCurHome)

$btnHomeNew = New-Btn '用新桌面' 10 50 130 36
$btnHomeNew.BackColor = [System.Drawing.Color]::FromArgb(60, 150, 90)
$tabHome.Controls.Add($btnHomeNew)
$btnHomeStock = New-Btn '切回聚好看' 150 50 130 36
$tabHome.Controls.Add($btnHomeStock)

$grpBloat = New-Object System.Windows.Forms.GroupBox
$grpBloat.Text = '一键精简（停用广告 / 上报类预装应用）'
$grpBloat.Location = New-Object System.Drawing.Point(10, 100)
$grpBloat.Size = New-Object System.Drawing.Size(812, 276)
$grpBloat.ForeColor = [System.Drawing.Color]::White
$grpBloat.Font = $font9
$tabHome.Controls.Add($grpBloat)

$lstBloat = New-Object System.Windows.Forms.CheckedListBox
$lstBloat.Location = New-Object System.Drawing.Point(14, 26)
$lstBloat.Size = New-Object System.Drawing.Size(500, 220)
$lstBloat.BackColor = [System.Drawing.Color]::FromArgb(36, 39, 48)
$lstBloat.ForeColor = [System.Drawing.Color]::White
$lstBloat.BorderStyle = 'FixedSingle'
$lstBloat.CheckOnClick = $true
$grpBloat.Controls.Add($lstBloat)
foreach ($b in $script:BloatList) { [void]$lstBloat.Items.Add($b, $true) }

$btnBloatApply = New-Btn '停用勾选项' 530 26 262 36
$btnBloatApply.BackColor = [System.Drawing.Color]::FromArgb(170, 80, 80)
$grpBloat.Controls.Add($btnBloatApply)
$btnBloatRestore = New-Btn '恢复勾选项' 530 74 262 36
$grpBloat.Controls.Add($btnBloatRestore)

$lblBloatTip = New-Object System.Windows.Forms.Label
$lblBloatTip.Location = New-Object System.Drawing.Point(530, 122)
$lblBloatTip.Size = New-Object System.Drawing.Size(265, 110)
$lblBloatTip.Font = $font9
$lblBloatTip.ForeColor = [System.Drawing.Color]::FromArgb(150, 158, 172)
$lblBloatTip.Text = '停用只是隐藏，随时能恢复；恢复后重启电视才重新出现。聚好看（com.jamdeo.tv.vod）就是被停用的那个，恢复时不会动它——想回去请点“切回聚好看”。'
$grpBloat.Controls.Add($lblBloatTip)

# 页5 遥控与截屏
$grpNav = New-Object System.Windows.Forms.GroupBox
$grpNav.Text = '方向键（电视上光标不动时点这里）'
$grpNav.Location = New-Object System.Drawing.Point(10, 8)
$grpNav.Size = New-Object System.Drawing.Size(340, 210)
$grpNav.ForeColor = [System.Drawing.Color]::White
$grpNav.Font = $font9
$tabRemote.Controls.Add($grpNav)

$btnUp = New-Btn '▲' 115 24 90 42
$grpNav.Controls.Add($btnUp)
$btnLeft = New-Btn '◀' 15 74 90 42
$grpNav.Controls.Add($btnLeft)
$btnOk = New-Btn '确定' 115 74 90 42
$btnOk.BackColor = [System.Drawing.Color]::FromArgb(60, 150, 90)
$grpNav.Controls.Add($btnOk)
$btnRight = New-Btn '▶' 215 74 90 42
$grpNav.Controls.Add($btnRight)
$btnDown = New-Btn '▼' 115 124 90 42
$grpNav.Controls.Add($btnDown)

$grpKeys = New-Object System.Windows.Forms.GroupBox
$grpKeys.Text = '常用键'
$grpKeys.Location = New-Object System.Drawing.Point(360, 8)
$grpKeys.Size = New-Object System.Drawing.Size(462, 210)
$grpKeys.ForeColor = [System.Drawing.Color]::White
$grpKeys.Font = $font9
$tabRemote.Controls.Add($grpKeys)

$btnBack = New-Btn '返回' 14 26 100 38
$grpKeys.Controls.Add($btnBack)
$btnHomeKey = New-Btn '主页' 124 26 100 38
$grpKeys.Controls.Add($btnHomeKey)
$btnMenuKey = New-Btn '菜单' 234 26 100 38
$grpKeys.Controls.Add($btnMenuKey)
$btnRecentKey = New-Btn '后台任务' 344 26 100 38
$grpKeys.Controls.Add($btnRecentKey)
$btnVolDn = New-Btn '音量 -' 14 78 100 38
$grpKeys.Controls.Add($btnVolDn)
$btnVolUp = New-Btn '音量 +' 124 78 100 38
$grpKeys.Controls.Add($btnVolUp)
$btnMute = New-Btn '静音' 234 78 100 38
$grpKeys.Controls.Add($btnMute)
$btnPlay = New-Btn '播放/暂停' 344 78 100 38
$grpKeys.Controls.Add($btnPlay)
$btnRestartH = New-Btn '重启桌面' 14 130 160 38
$grpKeys.Controls.Add($btnRestartH)
$btnKeyTip = New-Object System.Windows.Forms.Label
$btnKeyTip.Location = New-Object System.Drawing.Point(184, 132)
$btnKeyTip.Size = New-Object System.Drawing.Size(266, 50)
$btnKeyTip.Font = $font9
$btnKeyTip.ForeColor = [System.Drawing.Color]::FromArgb(150, 158, 172)
$btnKeyTip.Text = '桌面卡住、图标不刷新时点“重启桌面”，不影响已装应用。'
$grpKeys.Controls.Add($btnKeyTip)

$grpShot = New-Object System.Windows.Forms.GroupBox
$grpShot.Text = '截图'
$grpShot.Location = New-Object System.Drawing.Point(10, 226)
$grpShot.Size = New-Object System.Drawing.Size(812, 140)
$grpShot.ForeColor = [System.Drawing.Color]::White
$grpShot.Font = $font9
$tabRemote.Controls.Add($grpShot)

$btnShot = New-Btn '截一张电视画面' 14 30 180 40
$btnShot.BackColor = [System.Drawing.Color]::FromArgb(60, 120, 190)
$grpShot.Controls.Add($btnShot)
$lblShotTip = New-Object System.Windows.Forms.Label
$lblShotTip.Location = New-Object System.Drawing.Point(206, 30)
$lblShotTip.Size = New-Object System.Drawing.Size(590, 80)
$lblShotTip.Font = $font9
$lblShotTip.ForeColor = [System.Drawing.Color]::FromArgb(150, 158, 172)
$lblShotTip.Text = '截图会存到桌面的“电视截图”文件夹里，点完自动打开图片。桌面上有视频在放时，画面可能是黑的（视频层截不出来），这是系统限制，不是哪里坏了。'
$grpShot.Controls.Add($lblShotTip)

# 页6 卸载应用
$script:AppNames = @{
    'com.hongguo.tv'                 = '红果TV'
    'com.pilipala.marcomovie'        = 'MarcoMovie'
    'com.xiaodianshi.tv.yst'         = '云视听小电视（B站）'
    'com.github.tvbox.osc.jun'       = 'TVBox'
    'com.github.tvbox.osc'           = 'TVBox'
    'com.newtv.cboxtv'               = '央视频 TV'
    'com.gathin.tvhome'              = '新桌面 CleanYourTV'
    'com.jamdeo.tv.vod'              = '聚好看（原厂桌面）'
    'com.jamdeo.tv.livetv'           = '聚好看直播'
    'com.jamdeo.tv.mediacenter'      = '聚好看媒体中心'
    'com.jamdeo.screensaver'         = '聚好看屏保'
    'com.jamdeo.updateservice'       = '聚好看更新服务'
    'com.jamdeo.calendar'            = '聚好看日历'
    'com.jamdeo.tv.fte'              = '聚好看开机引导'
    'com.jamdeo.tv.service'          = '聚好看服务'
    'com.vst.live'                   = '小微直播'
    'com.ju.miguvideoTV.cmcc'        = '咪咕视频 TV'
    'com.hisense.service.hproxy'     = '海信服务代理'
    'com.netease.cloudmusic.tv'      = '网易云音乐 TV'
    'tv.huan.xiaoyoucast'            = '小柚投屏'
    'net.xmhx3.helper'               = '小薇直播'
    'com.vision.aibook'              = 'AI 绘本（预装）'
    'com.hisense.tv.videochat'       = '视频通话（预装）'
    'com.android.vending'            = 'Google 应用商店'
}
$lblMngTip = New-Object System.Windows.Forms.Label
$lblMngTip.Location = New-Object System.Drawing.Point(10, 8)
$lblMngTip.AutoSize = $true
$lblMngTip.ForeColor = [System.Drawing.Color]::FromArgb(170, 176, 190)
$lblMngTip.Text = '电视上装过的应用（点“刷新列表”重新读一次，大小要等几秒）'
$tabManage.Controls.Add($lblMngTip)

$lvApps = New-Object System.Windows.Forms.ListView
$lvApps.Location = New-Object System.Drawing.Point(10, 32)
$lvApps.Size = New-Object System.Drawing.Size(810, 208)
$lvApps.View = 'Details'
$lvApps.FullRowSelect = $true
$lvApps.MultiSelect = $false
$lvApps.GridLines = $true
$lvApps.HideSelection = $false
$lvApps.BackColor = [System.Drawing.Color]::FromArgb(36, 39, 48)
$lvApps.ForeColor = [System.Drawing.Color]::White
$lvApps.BorderStyle = 'FixedSingle'
[void]$lvApps.Columns.Add('应用名称', 225)
[void]$lvApps.Columns.Add('包名', 275)
[void]$lvApps.Columns.Add('占用', 80)
[void]$lvApps.Columns.Add('安装时间', 105)
[void]$lvApps.Columns.Add('来源', 115)
$tabManage.Controls.Add($lvApps)

$chkOnlyTool = New-Object System.Windows.Forms.CheckBox
$chkOnlyTool.Text = '只看本工具装的'
$chkOnlyTool.Location = New-Object System.Drawing.Point(660, 5)
$chkOnlyTool.Size = New-Object System.Drawing.Size(160, 24)
$chkOnlyTool.ForeColor = [System.Drawing.Color]::White
$chkOnlyTool.Font = $font9
$tabManage.Controls.Add($chkOnlyTool)

$btnMngRefresh = New-Btn '刷新列表' 10 250 110 34
$tabManage.Controls.Add($btnMngRefresh)
$btnMngUninstall = New-Btn '卸载选中' 130 250 110 34
$btnMngUninstall.BackColor = [System.Drawing.Color]::FromArgb(170, 80, 80)
$tabManage.Controls.Add($btnMngUninstall)
$btnMngDisable = New-Btn '停用选中' 250 250 110 34
$tabManage.Controls.Add($btnMngDisable)
$btnMngOpenDir = New-Btn '打开 APK 文件夹' 370 250 140 34
$tabManage.Controls.Add($btnMngOpenDir)
$lblMngTip2 = New-Object System.Windows.Forms.Label
$lblMngTip2.Location = New-Object System.Drawing.Point(10, 292)
$lblMngTip2.Size = New-Object System.Drawing.Size(810, 60)
$lblMngTip2.Font = $font9
$lblMngTip2.ForeColor = [System.Drawing.Color]::FromArgb(150, 158, 172)
$lblMngTip2.Text = '卸载只影响这个应用本身，桌面壁纸和已装的其他应用都不动。清理自己下载的安装包：点“打开 APK 文件夹”，把不需要的 .apk 删掉即可。'
$tabManage.Controls.Add($lblMngTip2)

# 日志
$txtLog = New-Object System.Windows.Forms.RichTextBox
$txtLog.Location = New-Object System.Drawing.Point(12, 484)
$txtLog.Size = New-Object System.Drawing.Size(840, 190)
$txtLog.BackColor = [System.Drawing.Color]::FromArgb(16, 18, 22)
$txtLog.ForeColor = [System.Drawing.Color]::FromArgb(190, 230, 190)
$txtLog.BorderStyle = 'FixedSingle'
$txtLog.ReadOnly = $true
$txtLog.Font = $fontMono
$txtLog.Anchor = 'Top,Bottom,Left,Right'
$form.Controls.Add($txtLog)

function Log($msg) {
    $time = (Get-Date).ToString('HH:mm:ss')
    $txtLog.AppendText("[$time] $msg`r`n")
    $txtLog.SelectionStart = $txtLog.TextLength
    $txtLog.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
}

function Target { return $txtIp.Text.Trim() }

function SetStatus([string]$text, [string]$kind) {
    $lblStatus.Text = $text
    switch ($kind) {
        'ok' { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(120, 220, 140) }
        'warn' { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(255, 170, 100) }
        default { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(255, 120, 120) }
    }
    [System.Windows.Forms.Application]::DoEvents()
}

function Ensure {
    $ok = Connect-TV (Target) ${function:Log}
    if ($ok) { SetStatus ('已连接 ' + (Target)) 'ok' } else { SetStatus '未连接' 'bad' }
    return $ok
}

function Add-ApkFiles($paths) {
    $n = 0
    foreach ($p in $paths) {
        if ($p -and $p.ToLower().EndsWith('.apk') -and (Test-Path -LiteralPath $p)) {
            if (-not $lstApk.Items.Contains($p)) { [void]$lstApk.Items.Add($p); $n++ }
        }
    }
    if ($n -gt 0) { Log ("已加入 $n 个 APK") }
}

function Refresh-Info {
    if (-not (Ensure)) { return }
    $txtInfo.Text = '读取中 ...'
    [System.Windows.Forms.Application]::DoEvents()
    $d = Get-DeviceInfo (Target)
    $sb = New-Object System.Text.StringBuilder
    foreach ($k in $d.Keys) {
        $v = $d[$k]
        if ($v -is [string]) { $v = $v.Trim() }
        [void]$sb.AppendLine(('{0,-10}{1}' -f $k, $v))
    }
    $txtInfo.Text = $sb.ToString()
    $curHomeName = [string]$d['当前桌面']
    if ($curHomeName -match [regex]::Escape($script:HomePkg)) {
        $lblCurHome.Text = '当前桌面：新桌面 CleanYourTV  √'
        $lblCurHome.ForeColor = [System.Drawing.Color]::FromArgb(120, 220, 140)
    } elseif ($curHomeName) {
        $lblCurHome.Text = ('当前桌面：' + $curHomeName)
        $lblCurHome.ForeColor = [System.Drawing.Color]::FromArgb(255, 170, 100)
    }
    $disRaw = Adb @('-s', (Target), 'shell', 'pm', 'list', 'packages', '-d')
    $dis = @($disRaw -split "`r?`n" | Where-Object { $_ -like 'package:*' } | ForEach-Object { $_.Replace('package:', '').Trim() })
    for ($i = 0; $i -lt $lstBloat.Items.Count; $i++) {
        $p = [string]$lstBloat.Items[$i]
        $lstBloat.SetItemChecked($i, ($dis -contains $p))
    }
    Log '√ 电视信息已刷新'
}
$dragEnter = {
    param($s, $e)
    if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) {
        foreach ($f in $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)) {
            if ($f.ToLower().EndsWith('.apk')) { $e.Effect = 'Copy'; return }
        }
    }
    $e.Effect = 'None'
}
$dragDrop = {
    param($s, $e)
    Add-ApkFiles ($e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop))
}

$form.AllowDrop = $true
$form.Add_DragEnter($dragEnter)
$form.Add_DragDrop($dragDrop)
$lstApk.Add_DragEnter($dragEnter)
$lstApk.Add_DragDrop($dragDrop)

$btnConnect.Add_Click({ [void](Ensure); Refresh-Info })
$btnAdd.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'APK 安装包 (*.apk)|*.apk'
    $dlg.Multiselect = $true
    if ($dlg.ShowDialog() -eq 'OK') { Add-ApkFiles $dlg.FileNames }
})
$btnClear.Add_Click({ $lstApk.Items.Clear() })

$btnInstall.Add_Click({
    if ($lstApk.Items.Count -eq 0) { Log '列表是空的，先添加 APK'; return }
    if (-not (Ensure)) { return }
    $t = Target; $ok = 0; $bad = 0
    $before = @((Adb @('-s', $t, 'shell', 'pm', 'list', 'packages', '-3')) -split "`r?`n" | Where-Object { $_ -like 'package:*' } | ForEach-Object { $_.Replace('package:', '').Trim() })
    foreach ($apk in @($lstApk.Items)) {
        $name = Split-Path $apk -Leaf
        Log "→ 安装 $name ..."
        $out = (Adb @('-s', $t, 'install', '-r', $apk)).Trim()
        if ($out -match 'Success') {
            $ok++
            Log "√ $name 安装成功"
            $after = @((Adb @('-s', $t, 'shell', 'pm', 'list', 'packages', '-3')) -split "`r?`n" | Where-Object { $_ -like 'package:*' } | ForEach-Object { $_.Replace('package:', '').Trim() })
            $fresh = @($after | Where-Object { $before -notcontains $_ })
            if ($fresh.Count -eq 0) {
                $guess = Get-LocalApkPkg $apk
                if ($guess -and ($after -contains $guess)) { $fresh = @($guess) }
            }
            foreach ($np in $fresh) { Add-History $np $name ''; Log ("  已记入安装记录：" + $np) }
            $before = $after
        }
        else {
            $bad++
            Log "× $name 失败：$out"
            if ($out -match 'NO_MATCHING_ABIS') { Log '  这台电视是 32 位（armeabi-v7a），这个包是 64 位的' }
            if ($out -match 'signatures do not match|UPDATE_INCOMPATIBLE') { Log '  签名冲突，先用“查看已装应用”卸载旧版' }
            if ($out -match 'INSUFFICIENT_STORAGE') { Log '  电视存储不足' }
        }
        [System.Windows.Forms.Application]::DoEvents()
    }
    Log "完成：成功 $ok，失败 $bad"
    Refresh-Info
})

$btnListApps.Add_Click({
    $tabs.SelectedTab = $tabManage
    Refresh-Apps
})

$btnUninstall.Add_Click({
    $tabs.SelectedTab = $tabManage
    Log '在这个页里选中应用，就能卸载'
})

$btnRefreshInfo.Add_Click({ Refresh-Info })
$btnCopyInfo.Add_Click({
    if ($txtInfo.Text) {
        [System.Windows.Forms.Clipboard]::SetText($txtInfo.Text)
        Log '已复制到剪贴板'
    }
})

$btnPick.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = '图片 (*.jpg;*.jpeg;*.png;*.bmp;*.webp)|*.jpg;*.jpeg;*.png;*.bmp;*.webp|所有文件 (*.*)|*.*'
    if ($dlg.ShowDialog() -eq 'OK') {
        $txtWall.Text = $dlg.FileName
        try {
            $img = [System.Drawing.Image]::FromFile($dlg.FileName)
            $picPreview.Image = New-Object System.Drawing.Bitmap $img
            $img.Dispose()
        } catch { Log ('× 打不开这张图：' + $_.Exception.Message) }
    }
})

$btnApplyWall.Add_Click({
    if (-not $txtWall.Text) { Log '先选一张图片'; return }
    if (-not (Ensure)) { return }
    $mode = if ($rbRotate.Checked) { 'rotate' } else { 'single' }
    [void](Set-TVWallpaper (Target) $txtWall.Text $mode ([int]$numMin.Value) ${function:Log})
})

$btnOffWall.Add_Click({
    if (-not (Ensure)) { return }
    $cfgFile = Join-Path $env:TEMP ('cyt_cfg_' + [guid]::NewGuid().ToString('N') + '.json')
    Set-Content -LiteralPath $cfgFile -Value '{"wallpaper":false,"sky_intensity":6,"wallpaper_dim":0}' -Encoding utf8 -NoNewline
    [void](Push-ToApp (Target) $cfgFile 'config.json')
    Remove-Item $cfgFile -Force -ErrorAction SilentlyContinue
    Restart-Launcher (Target)
    Log '√ 已关闭壁纸，回到主题默认背景'
})

$btnHomeNew.Add_Click({
    if (-not (Ensure)) { return }
    [void](Switch-Home (Target) 'gathin' ${function:Log})
    Refresh-Info
})
$btnHomeStock.Add_Click({
    if (-not (Ensure)) { return }
    [void](Switch-Home (Target) 'stock' ${function:Log})
    Refresh-Info
})

$btnBloatApply.Add_Click({
    if (-not (Ensure)) { return }
    $sel = @()
    foreach ($i in 0..($lstBloat.Items.Count - 1)) {
        if ($lstBloat.GetItemChecked($i)) {
            $p = [string]$lstBloat.Items[$i]
            if ($p -ne $script:StockPkg) { $sel += $p }
        }
    }
    if ($sel.Count -eq 0) { Log '没勾选任何项'; return }
    Log ("停用 " + $sel.Count + " 个应用 ...")
    foreach ($p in $sel) {
        $out = (Adb @('-s', (Target), 'shell', 'pm', 'disable-user', '--user', '0', $p)).Trim()
        if ($out -match 'new state: disabled' -or -not $out) { Log ("  已停用 " + $p) } else { Log ("  " + $p + " -> " + $out) }
    }
    Log '完成'
})

$btnBloatRestore.Add_Click({
    if (-not (Ensure)) { return }
    foreach ($i in 0..($lstBloat.Items.Count - 1)) {
        if ($lstBloat.GetItemChecked($i)) {
            $p = [string]$lstBloat.Items[$i]
            if ($p -eq $script:StockPkg) { Log '  (跳过聚好看：要回去请点上一行的“切回聚好看”)'; continue }
            $out = (Adb @('-s', (Target), 'shell', 'pm', 'enable', $p)).Trim()
            Log ("恢复 " + $p + " -> " + ($out -replace "`r?`n", ' '))
        }
    }
    Log '完成，重启电视后生效'
})

# 遥控与截屏
function Send-Key([string]$code, [string]$label) {
    if (-not (Ensure)) { return }
    [void](Adb @('-s', (Target), 'shell', 'input', 'keyevent', $code))
    Log ('按键 ' + $label)
}
$btnUp.Add_Click({ Send-Key '19' '上' })
$btnDown.Add_Click({ Send-Key '20' '下' })
$btnLeft.Add_Click({ Send-Key '21' '左' })
$btnRight.Add_Click({ Send-Key '22' '右' })
$btnOk.Add_Click({ Send-Key '23' '确定' })
$btnBack.Add_Click({ Send-Key '4' '返回' })
$btnHomeKey.Add_Click({ Send-Key '3' '主页' })
$btnMenuKey.Add_Click({ Send-Key '82' '菜单' })
$btnRecentKey.Add_Click({ Send-Key '187' '后台任务' })
$btnVolDn.Add_Click({ Send-Key '25' '音量-' })
$btnVolUp.Add_Click({ Send-Key '24' '音量+' })
$btnMute.Add_Click({ Send-Key '164' '静音' })
$btnPlay.Add_Click({ Send-Key '85' '播放/暂停' })
$btnRestartH.Add_Click({
    if (-not (Ensure)) { return }
    Restart-Launcher (Target)
    Log '√ 桌面已重启'
})

$btnShot.Add_Click({
    if (-not (Ensure)) { return }
    $dir = Join-Path ([Environment]::GetFolderPath('Desktop')) '电视截图'
    if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    $local = Join-Path $dir ('电视_' + (Get-Date).ToString('yyyyMMdd_HHmmss') + '.png')
    $tmp = '/data/local/tmp/tv_shot.png'
    Log '截图中 ...'
    [void](Adb @('-s', (Target), 'shell', 'screencap', '-p', $tmp))
    $pull = (Adb @('-s', (Target), 'pull', $tmp, $local)).Trim()
    [void](Adb @('-s', (Target), 'shell', 'rm', '-f', $tmp))
    if (Test-Path -LiteralPath $local) {
        Log ('√ 已存到：' + $local)
        try { Start-Process $local } catch { }
    } else {
        Log ('× 截图失败：' + $pull)
    }
})

# 卸载应用页
$script:HistFile = Join-Path $script:BaseDir '安装记录.tsv'
$script:LabelFile = Join-Path $script:BaseDir '应用名称缓存.tsv'
$script:Aapt = $null
$script:AppRows = @()

function Find-Aapt {
    $cands = @()
    foreach ($root in @('D:\Android\Sdk\build-tools', (Join-Path $env:LOCALAPPDATA 'Android\Sdk\build-tools'))) {
        if (Test-Path -LiteralPath $root) {
            $cands += (Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | ForEach-Object {
                    $e = Join-Path $_.FullName 'aapt.exe'
                    if (Test-Path -LiteralPath $e) { $e }
                })
        }
    }
    if ($cands.Count -gt 0) { return $cands[0] }
    $cmd = Get-Command aapt -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Read-LabelCache {
    $h = @{}
    if (Test-Path -LiteralPath $script:LabelFile) {
        foreach ($l in (Get-Content -LiteralPath $script:LabelFile -Encoding utf8)) {
            $p = $l -split "`t"
            if ($p.Count -ge 2 -and $p[0]) { $h[$p[0]] = $p[1] }
        }
    }
    return $h
}

function Save-LabelCache($h) {
    $lines = $h.Keys | Sort-Object | ForEach-Object { ($_ + "`t" + $h[$_]) }
    [System.IO.File]::WriteAllLines($script:LabelFile, $lines, (New-Object System.Text.UTF8Encoding($true)))
}

function Read-History {
    $h = @{}
    if (Test-Path -LiteralPath $script:HistFile) {
        foreach ($l in (Get-Content -LiteralPath $script:HistFile -Encoding utf8)) {
            $p = $l -split "`t"
            if ($p.Count -ge 2 -and $p[1]) {
                $apkVal = ''
                if ($p.Count -ge 3) { $apkVal = $p[2] }
                $h[$p[1]] = [pscustomobject]@{ Time = $p[0]; Apk = $apkVal }
            }
        }
    }
    return $h
}

function Add-History([string]$pkg, [string]$apk, [string]$when) {
    if (-not $when) { $when = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') }
    $h = Read-History
    $h[$pkg] = [pscustomobject]@{ Time = $when; Apk = $apk }
    $lines = $h.Keys | Sort-Object | ForEach-Object { ($h[$_].Time + "`t" + $_ + "`t" + $h[$_].Apk) }
    [System.IO.File]::WriteAllLines($script:HistFile, $lines, (New-Object System.Text.UTF8Encoding($true)))
}

function Get-ApkLabel([string]$apkPath) {
    if (-not $script:Aapt) { $script:Aapt = Find-Aapt }
    if (-not $script:Aapt -or -not $apkPath) { return '' }
    $tmp = Join-Path $env:TEMP ('lbl_' + [guid]::NewGuid().ToString('N') + '.apk')
    $oldEnc = [Console]::OutputEncoding
    try {
        [void](Adb @('-s', (Target), 'pull', $apkPath, $tmp))
        if (-not (Test-Path -LiteralPath $tmp)) { return '' }
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $res = (& $script:Aapt dump badging $tmp 2>&1 | Out-String)
        if ($res -match "application-label:'([^']+)'") { return $matches[1] }
        if ($res -match "application-label-zh:'([^']+)'") { return $matches[1] }
    } catch { } finally {
        [Console]::OutputEncoding = $oldEnc
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
    return ''
}

function Render-Apps {
    $onlyTool = $chkOnlyTool.Checked
    $lm = Read-LabelCache
    $hist = Read-History
    $lvApps.BeginUpdate()
    $lvApps.Items.Clear()
    $n = 0
    foreach ($r in ($script:AppRows | Sort-Object Pkg)) {
        $isTool = $hist.ContainsKey($r.Pkg)
        if ($onlyTool -and -not $isTool) { continue }
        $nm = $script:AppNames[$r.Pkg]
        if (-not $nm) { $nm = $lm[$r.Pkg] }
        if (-not $nm) { $nm = $r.Pkg }
        if ($r.Pkg -eq $script:HomePkg) { $nm = $nm + '  ⚠当前桌面' }
        if ($r.Pkg -eq $script:StockPkg) { $nm = $nm + '  ⚠原厂桌面' }
        $kb = $r.SizeKb
        $sz = if (-not $kb) { '—' } elseif ($kb -lt 1024) { '{0:N0} KB' -f $kb } else { '{0:N1} MB' -f ($kb / 1024) }
        $t = $r.Time
        if (-not $t) { $t = '—' }
        elseif ($t -like '2009-01-01*') { $t = '出厂预装' }
        elseif ($t.Length -ge 16) { $t = $t.Substring(5, 11) }
        $src = if ($isTool) { '★ 本工具装的' } else { '其他/预装' }
        $it = New-Object System.Windows.Forms.ListViewItem($nm)
        [void]$it.SubItems.Add($r.Pkg)
        [void]$it.SubItems.Add($sz)
        [void]$it.SubItems.Add($t)
        [void]$it.SubItems.Add($src)
        $it.Tag = $r.Pkg
        if ($isTool) { $it.ForeColor = [System.Drawing.Color]::FromArgb(160, 230, 170) }
        [void]$lvApps.Items.Add($it)
        $n++
    }
    $lvApps.EndUpdate()
    return $n
}

function Refresh-Apps {
    if (-not (Ensure)) { return }
    Log '读取应用列表 ...'
    [System.Windows.Forms.Application]::DoEvents()
    $raw = Adb @('-s', (Target), 'shell', 'pm', 'list', 'packages', '-3', '-f')
    $rows = @()
    foreach ($line in ($raw -split "`r?`n")) {
        if ($line -match '^package:(\S+\.apk)=(\S+)\s*$') {
            $p = $matches[1]; $pkg = $matches[2]
            $dir = $p.Substring(0, $p.LastIndexOf('/'))
            $rows += [pscustomobject]@{ Dir = $dir; Pkg = $pkg; ApkPath = $p; SizeKb = $null; Time = '' }
        }
    }
    if ($rows.Count -eq 0) { Log '× 没读到应用列表，检查连接'; return }

    $sizes = @{}
    $duArgs = @('-s', (Target), 'shell', 'du', '-sk')
    foreach ($r in $rows) { $duArgs += $r.Dir }
    foreach ($line in ((Adb $duArgs) -split "`r?`n")) {
        if ($line -match '^(\d+)\s+(/\S+)\s*$') { $sizes[$matches[2]] = [double]$matches[1] }
    }

    Log '读取安装时间 ...'
    [System.Windows.Forms.Application]::DoEvents()
    $dumpRaw = Adb @('-s', (Target), 'shell', "dumpsys package | grep -E '^  Package \[|firstInstallTime'")
    $times = @{}
    $cur = ''
    foreach ($line in ($dumpRaw -split "`r?`n")) {
        if ($line -match '^\s*Package \[([^\]]+)\]') { $cur = $matches[1] }
        elseif ($cur -and $line -match 'firstInstallTime=(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})') { $times[$cur] = $matches[1] }
    }

    $lm = Read-LabelCache
    if (-not (Test-Path -LiteralPath $script:HistFile)) {
        $seed = [ordered]@{
            'com.hongguo.tv'           = 'hongguo-latest.apk'
            'com.pilipala.marcomovie'  = 'marco-tv-0.7.5.apk'
            'com.xiaodianshi.tv.yst'   = 'iBiliTV.apk'
            'com.github.tvbox.osc.jun' = 'tvbox-java32.apk'
            'com.newtv.cboxtv'         = 'yangshipin-tv.apk'
            'com.gathin.tvhome'        = '(CleanYourTV 桌面)'
        }
        foreach ($k in $seed.Keys) {
            if ($rows | Where-Object { $_.Pkg -eq $k }) { Add-History $k $seed[$k] $times[$k] }
        }
        Log '已建立安装记录（补填了之前装的那几个）'
    }
    $need = 0
    foreach ($r in $rows) {
        $r.SizeKb = $sizes[$r.Dir]
        if ($times.ContainsKey($r.Pkg)) { $r.Time = $times[$r.Pkg] }
        if (-not $script:AppNames[$r.Pkg] -and -not $lm[$r.Pkg]) { $need++ }
    }
    if ($need -gt 0 -and -not $script:Aapt) { $script:Aapt = Find-Aapt }
    if ($need -gt 0 -and $script:Aapt) {
        Log ("有 $need 个应用没收录名字，正在从安装包里读 ...")
        [System.Windows.Forms.Application]::DoEvents()
        foreach ($r in $rows) {
            if ($script:AppNames[$r.Pkg] -or $lm[$r.Pkg]) { continue }
            $lbl = Get-ApkLabel $r.ApkPath
            if ($lbl) { $lm[$r.Pkg] = $lbl; Log ('  识别到 ' + $r.Pkg + ' = ' + $lbl) }
            [System.Windows.Forms.Application]::DoEvents()
        }
        Save-LabelCache $lm
    }

    $script:AppRows = $rows
    $shown = Render-Apps
    Log ('共 ' + $rows.Count + ' 个应用，当前显示 ' + $shown + ' 个')
}

$btnMngRefresh.Add_Click({ Refresh-Apps })
$chkOnlyTool.Add_CheckedChanged({ if ($script:AppRows.Count -gt 0) { [void](Render-Apps) } })

$btnMngUninstall.Add_Click({
    if ($lvApps.SelectedItems.Count -eq 0) { Log '先在列表里选一个应用'; return }
    $item = $lvApps.SelectedItems[0]
    $pkg = [string]$item.Tag
    $nm = $item.Text
    if ($pkg -eq $script:HomePkg -or $pkg -eq $script:StockPkg) {
        Log '× 这是电视的桌面程序，卸载了电视会没有桌面。'
        Log '  想换回原厂桌面，请到“桌面与精简”页点“切回聚好看”。'
        [void][System.Windows.Forms.MessageBox]::Show('这是当前的桌面程序，不能在这里卸载。要换桌面请到“桌面与精简”页操作。', '已阻止', 'OK', 'Warning')
        return
    }
    $ans = [System.Windows.Forms.MessageBox]::Show(("确定卸载「" + $nm + "」？`r`n`r`n" + $pkg + "`r`n若想再用，需要重新装一遍。"), '卸载确认', 'YesNo', 'Question')
    if ($ans -ne 'Yes') { Log '已取消'; return }
    if (-not (Ensure)) { return }
    Log ('卸载 ' + $nm + ' ...')
    [System.Windows.Forms.Application]::DoEvents()
    $out = (Adb @('-s', (Target), 'uninstall', $pkg)).Trim()
    if ($out -match 'Success') {
        Log ('√ 已卸载 ' + $nm)
        $lvApps.Items.Remove($item)
    } else {
        Log ('× 失败：' + ($out -replace "`r?`n", ' '))
        if ($out -match 'DELETE_FAILED|not installed for 0') { Log '  这是系统自带应用，改成“停用选中”更稳妥' }
    }
})

$btnMngDisable.Add_Click({
    if ($lvApps.SelectedItems.Count -eq 0) { Log '先在列表里选一个应用'; return }
    $pkg = [string]$lvApps.SelectedItems[0].Tag
    if ($pkg -eq $script:HomePkg) { Log '× 当前桌面不能停用，否则电视没桌面'; return }
    if (-not (Ensure)) { return }
    $out = (Adb @('-s', (Target), 'shell', 'pm', 'disable-user', '--user', '0', $pkg)).Trim()
    Log ('停用 ' + $pkg + ' → ' + ($out -replace "`r?`n", ' '))
    Log '停用只是隐藏图标，随时能在“桌面与精简”页恢复'
})

$btnMngOpenDir.Add_Click({
    $apkDir = Join-Path (Split-Path -Parent $script:BaseDir) 'apks'
    if (-not (Test-Path -LiteralPath $apkDir)) { $apkDir = $script:BaseDir }
    try { Start-Process explorer.exe $apkDir; Log ('打开：' + $apkDir) }
    catch { Log ('打不开文件夹：' + $_.Exception.Message) }
})

$form.Add_Shown({
    $script:Adb = Find-Adb
    if ($script:Adb) { Log "adb: $script:Adb" } else { Log '× 没找到 adb.exe' }
    Log '使用提示：apk 直接拖进窗口；“电视信息”页能看到型号、品牌、分辨率等'
    [void](Ensure)
    Refresh-Info
    if ($StartTab) {
        foreach ($pg in $tabs.TabPages) { if ($pg.Text -like ('*' + $StartTab + '*')) { $tabs.SelectedTab = $pg; break } }
        if ($tabs.SelectedTab -eq $tabManage) { Refresh-Apps }
    }
    $form.Activate()
})

[void]$form.ShowDialog()
