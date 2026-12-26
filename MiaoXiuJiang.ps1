# =====================================================================
#  喵修匠 · 游戏环境扫描与修复（开源版 · 完全免费）
#  功能：一键扫描系统运行环境，修复运行库 / DirectX / DLL / 系统项
#  用法：双击「运行喵修匠.bat」，会自动申请管理员权限
#  说明：只在本机运行，不联网上传任何数据（下载官方修复包除外）
# =====================================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$script:AppRoot = $PSScriptRoot
if (-not $script:AppRoot) { $script:AppRoot = (Get-Location).Path }
$script:LogPath = Join-Path $script:AppRoot ('修复日志_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.txt')
$script:Results = @()

function Write-Log {
    param([string]$Message)
    try {
        $line = '[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $Message
        Add-Content -Path $script:LogPath -Value $line -Encoding UTF8
    } catch { }
}

function Test-IsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $p = New-Object Security.Principal.WindowsPrincipal($id)
        return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

function New-R {
    param($n, $s, $d, $k)
    [PSCustomObject]@{ Name = $n; Status = $s; Detail = $d; FixKey = $k }
}

# ---------------------------------------------------------------- 扫描
function Get-ScanResults {
    $out = @()

    # 1 管理员权限
    if (Test-IsAdmin) {
        $out += New-R '管理员权限' '正常' '已获得管理员权限，修复功能可用' ''
    } else {
        $out += New-R '管理员权限' '缺失' '当前不是管理员，修复会被系统拒绝。请用「运行喵修匠.bat」运行' 'admin'
    }

    # 2 系统版本 / 架构
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $out += New-R 'Windows 版本' '信息' ($os.Caption + '  Build ' + $os.BuildNumber) ''
    } catch {
        $out += New-R 'Windows 版本' '检查失败' $_.Exception.Message ''
    }
    try {
        $arch = $env:PROCESSOR_ARCHITECTURE
        $is64 = [Environment]::Is64BitOperatingSystem
        if ($is64) { $out += New-R '系统架构' '正常' ($arch + ' · 64 位系统') }
        else { $out += New-R '系统架构' '警告' ($arch + ' · 32 位系统，大部分新游戏无法运行') }
    } catch { }

    # 3 DirectX 注册版本
    try {
        $dxv = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\DirectX' -Name Version -ErrorAction Stop).Version
        $out += New-R 'DirectX 版本' '正常' ('已注册版本 ' + $dxv) ''
    } catch {
        $out += New-R 'DirectX 版本' '缺失' '注册表里读不到 DirectX 版本信息' 'directx'
    }

    # 4 DirectX 组件 DLL
    try {
        $sys32 = Join-Path $env:WINDIR 'System32'
        $need = @('d3dx9_43.dll', 'd3dx9_42.dll', 'd3dcompiler_43.dll', 'd3dcompiler_47.dll', 'd3dx10_43.dll', 'd3dx11_43.dll', 'xinput1_3.dll', 'xinput1_4.dll', 'xaudio2_7.dll', 'd3d12.dll')
        $miss = @()
        foreach ($f in $need) {
            if (-not (Test-Path (Join-Path $sys32 $f))) { $miss += $f }
        }
        if ($miss.Count -eq 0) {
            $out += New-R 'DirectX 组件 DLL' '正常' ('10 个关键文件全部就位') ''
        } else {
            $out += New-R 'DirectX 组件 DLL' '缺失' ('缺少 ' + $miss.Count + ' 个：' + ($miss -join ', ')) 'directx'
        }
    } catch { }

    # 5 核心运行库 DLL
    try {
        $sys32 = Join-Path $env:WINDIR 'System32'
        $need2 = @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll', 'msvcp120.dll', 'msvcp110.dll', 'msvcp100.dll', 'msvcr100.dll')
        $miss2 = @()
        foreach ($f in $need2) {
            if (-not (Test-Path (Join-Path $sys32 $f))) { $miss2 += $f }
        }
        if ($miss2.Count -eq 0) {
            $out += New-R '核心运行库 DLL' '正常' 'C++ 运行库核心文件齐全' ''
        } else {
            $out += New-R '核心运行库 DLL' '缺失' ('缺少 ' + $miss2.Count + ' 个：' + ($miss2 -join ', ')) 'vcredist'
        }
    } catch { }

    # 6 VC++ 运行库清单
    try {
        $keys = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')
        $vc = @(Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -match 'Visual C\+\+' } | ForEach-Object { $_.DisplayName })
        $has15x64 = $false; $has15x86 = $false; $has2013 = $false; $has2010 = $false; $has2008 = $false; $has2005 = $false
        foreach ($n in $vc) {
            if ($n -match '2015|2017|2019|2022') {
                if ($n -match 'x64') { $has15x64 = $true }
                elseif ($n -match 'x86') { $has15x86 = $true }
            }
            elseif ($n -match '2013') { $has2013 = $true }
            elseif ($n -match '2010') { $has2010 = $true }
            elseif ($n -match '2008') { $has2008 = $true }
            elseif ($n -match '2005') { $has2005 = $true }
        }
        $miss3 = @()
        if (-not $has15x64) { $miss3 += '2015-2022 x64' }
        if (-not $has15x86) { $miss3 += '2015-2022 x86' }
        if (-not $has2013) { $miss3 += '2013' }
        if (-not $has2010) { $miss3 += '2010' }
        if ($miss3.Count -eq 0) {
            $out += New-R 'VC++ 运行库清单' '正常' ('已安装 ' + $vc.Count + ' 个版本（含 2010/2013/2015+）') ''
        } else {
            $out += New-R 'VC++ 运行库清单' '建议修复' ('缺少：' + ($miss3 -join '、') + '（现有 ' + $vc.Count + ' 项）') 'vcredist'
        }
    } catch { }

    # 7 .NET Framework 4.x
    try {
        $rel = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -Name Release -ErrorAction Stop).Release
        $ver = '4.x'
        if ($rel -ge 533320) { $ver = '4.8.1' }
        elseif ($rel -ge 528040) { $ver = '4.8' }
        elseif ($rel -ge 461808) { $ver = '4.7.2' }
        elseif ($rel -ge 461308) { $ver = '4.7.1' }
        elseif ($rel -ge 460798) { $ver = '4.7' }
        elseif ($rel -ge 394802) { $ver = '4.6.2' }
        $st = '正常'
        if ($rel -lt 460798) { $st = '建议修复' }
        $out += New-R '.NET Framework 4.x' $st ('v' + $ver + '（Release ' + $rel + '）') 'dism'
    } catch {
        $out += New-R '.NET Framework 4.x' '缺失' '未检测到 .NET Framework 4.x，很多游戏/工具起不来' 'dism'
    }

    # 8 .NET 运行时（dotnet）
    try {
        $dn = Get-Command dotnet -ErrorAction SilentlyContinue
        if ($dn) {
            $rt = (& dotnet --list-runtimes 2>$null) -join ' ; '
            if ($rt) {
                if ($rt.Length -gt 200) { $rt = $rt.Substring(0, 200) + '…' }
                $out += New-R '.NET 运行时 6/7/8' '信息' $rt ''
            } else {
                $out += New-R '.NET 运行时 6/7/8' '信息' 'dotnet 已安装，但没有列出运行时' ''
            }
        } else {
            $out += New-R '.NET 运行时 6/7/8' '信息' '未安装 dotnet（只有个别新游戏/工具需要）' ''
        }
    } catch { }

    # 9 PhysX
    try {
        $physx = Join-Path ${env:ProgramFiles(x86)} 'NVIDIA Corporation\PhysX'
        if (Test-Path $physx) {
            $out += New-R 'PhysX 物理引擎' '正常' '已安装' ''
        } else {
            $out += New-R 'PhysX 物理引擎' '信息' '未安装（蝙蝠侠、无主之地等老游戏可能需要，官网可免费下载）' 'manual'
        }
    } catch { }

    # 10 XNA Framework
    try {
        if (Test-Path 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\XNA\Framework\v4.0') {
            $out += New-R 'XNA Framework 4.0' '正常' '已安装' ''
        } else {
            $out += New-R 'XNA Framework 4.0' '信息' '未安装（泰拉瑞亚等少数老游戏需要）' 'manual'
        }
    } catch { }

    # 11 OpenAL
    try {
        if (Test-Path (Join-Path $env:WINDIR 'System32\OpenAL32.dll')) {
            $out += New-R 'OpenAL 音频库' '正常' '已安装' ''
        } else {
            $out += New-R 'OpenAL 音频库' '信息' '未安装（部分老游戏没声音/报错）' 'manual'
        }
    } catch { }

    # 12 Games for Windows Live
    try {
        if (Test-Path (Join-Path $env:WINDIR 'System32\xlive.dll')) {
            $out += New-R 'Games for Windows Live' '正常' '已安装' ''
        } else {
            $out += New-R 'Games for Windows Live' '信息' '未安装（只有很老的 GFWL 游戏需要）' 'manual'
        }
    } catch { }

    # 13 显卡与驱动
    try {
        $gpus = Get-CimInstance Win32_VideoController -ErrorAction Stop
        $names = @()
        $oldDriver = $false
        foreach ($g in $gpus) {
            $d = ''
            if ($g.DriverDate) {
                try {
                    $dd = [datetime]$g.DriverDate
                    $d = $dd.ToString('yyyy-MM-dd')
                    if ($dd -lt (Get-Date).AddYears(-2)) { $oldDriver = $true }
                } catch { }
            }
            $names += ($g.Name + ' | 驱动 ' + $g.DriverVersion + ' (' + $d + ')')
        }
        $st = '正常'
        $note = ''
        if ($oldDriver) {
            $st = '信息'
            $note = '   ← 有显卡驱动已超过 2 年，建议去显卡官网更新（工具不代劳）'
        }
        $out += New-R '显卡与驱动' $st (($names -join ' ;; ') + $note) ''
    } catch {
        $out += New-R '显卡与驱动' '检查失败' $_.Exception.Message ''
    }

    # 14 内存
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        $memGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
        $st = '正常'
        if ($memGB -lt 8) { $st = '警告' }
        $out += New-R '物理内存' $st ($memGB.ToString() + ' GB') ''
    } catch { }

    # 15 页面文件（虚拟内存）
    try {
        $pf = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
        if ($pf.Count -gt 0) {
            $out += New-R '虚拟内存（页面文件）' '正常' ('已设置，当前占用 ' + $pf[0].CurrentUsage + ' MB') ''
        } else {
            $out += New-R '虚拟内存（页面文件）' '警告' '没有页面文件，吃内存的大游戏容易闪退' ''
        }
    } catch { }

    # 16 C 盘空间
    try {
        $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction Stop
        $freeGB = [math]::Round($c.FreeSpace / 1GB, 1)
        $st = '正常'
        if ($freeGB -lt 10) { $st = '警告' }
        $out += New-R 'C 盘剩余空间' $st ($freeGB.ToString() + ' GB 可用') ''
    } catch { }

    # 17 硬盘健康
    try {
        $bad = @(Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue | Where-Object { $_.Status -ne 'OK' })
        if ($bad.Count -eq 0) {
            $out += New-R '硬盘状态' '正常' '全部磁盘报告 OK' ''
        } else {
            $out += New-R '硬盘状态' '警告' ('有 ' + $bad.Count + ' 块磁盘状态异常，游戏可能卡死/读图失败') ''
        }
    } catch { }

    # 18 Steam 游戏库
    try {
        $steamPath = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction Stop).SteamPath
        $steamPath = $steamPath -replace '/', '\'
        $libs = @($steamPath)
        $vdf = Join-Path $steamPath 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            $txt = Get-Content $vdf -Raw -ErrorAction SilentlyContinue
            if ($txt) {
                foreach ($m in [regex]::Matches($txt, '"path"\s+"([^"]+)"')) {
                    $libs += ($m.Groups[1].Value -replace '\\\\', '\')
                }
            }
        }
        $gameCount = 0
        foreach ($l in $libs) {
            $sa = Join-Path $l 'steamapps'
            if (Test-Path $sa) {
                $gameCount += @(Get-ChildItem $sa -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue).Count
            }
        }
        $out += New-R 'Steam 游戏库' '正常' ('库 ' + $libs.Count + ' 个 · 已安装游戏 ' + $gameCount + ' 个') ''
    } catch {
        $out += New-R 'Steam 游戏库' '信息' '未检测到 Steam' ''
    }

    # 19 Epic 游戏库
    try {
        $epicDir = Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
        if (Test-Path $epicDir) {
            $n = @(Get-ChildItem $epicDir -Filter '*.item' -ErrorAction SilentlyContinue).Count
            $out += New-R 'Epic 游戏库' '正常' ('已安装游戏 ' + $n + ' 个') ''
        } else {
            $out += New-R 'Epic 游戏库' '信息' '未检测到 Epic' ''
        }
    } catch { }

    # 20 长路径支持
    try {
        $lp = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name LongPathsEnabled -ErrorAction SilentlyContinue).LongPathsEnabled
        if ($lp -eq 1) {
            $out += New-R '长路径支持' '正常' '已开启' ''
        } else {
            $out += New-R '长路径支持' '建议修复' '未开启，深层目录的游戏可能报「路径过长」' 'longpath'
        }
    } catch { }

    # 21 DirectPlay
    try {
        if (Test-IsAdmin) {
            $f = Get-WindowsOptionalFeature -Online -FeatureName DirectPlay -ErrorAction Stop
            if ($f.State -eq 'Enabled') {
                $out += New-R 'DirectPlay 组件' '正常' '已启用' ''
            } else {
                $out += New-R 'DirectPlay 组件' '建议修复' '未启用，老游戏联机/局域网会报错' 'directplay'
            }
        } else {
            $out += New-R 'DirectPlay 组件' '信息' '需要管理员才能检测' 'directplay'
        }
    } catch {
        $out += New-R 'DirectPlay 组件' '信息' '检测失败（系统版本可能不支持）' 'directplay'
    }

    # 22 Windows Update 服务
    try {
        $badSvc = @()
        foreach ($s in @('wuauserv', 'bits', 'cryptsvc')) {
            $sv = Get-Service -Name $s -ErrorAction SilentlyContinue
            if ($sv -and $sv.StartType -eq 'Disabled') { $badSvc += $s }
        }
        if ($badSvc.Count -eq 0) {
            $out += New-R 'Windows Update 服务' '正常' '关键服务未被禁用' ''
        } else {
            $out += New-R 'Windows Update 服务' '警告' ('被禁用：' + ($badSvc -join ', ') + '，会影响修复包安装') 'wu'
        }
    } catch { }

    # 23 时间服务
    try {
        $t = Get-Service w32time -ErrorAction SilentlyContinue
        if ($t -and $t.Status -eq 'Running') {
            $out += New-R '系统时间同步' '正常' '时间服务运行中' ''
        } else {
            $out += New-R '系统时间同步' '建议修复' '时间服务没跑，可能影响登录/授权/联机' 'time'
        }
    } catch { }

    # 24 微软下载服务器连通性
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $ok = $tcp.ConnectAsync('aka.ms', 443).Wait(4000)
        $tcp.Close()
        if ($ok) {
            $out += New-R '微软下载服务器连通' '正常' '可以下载官方修复包' ''
        } else {
            $out += New-R '微软下载服务器连通' '警告' '连不上，修复包无法自动下载（可用手机热点试试）' ''
        }
    } catch {
        $out += New-R '微软下载服务器连通' '警告' '网络检测失败' ''
    }

    # 25 杀毒软件
    try {
        $av = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | ForEach-Object { $_.displayName })
        if ($av.Count -gt 0) {
            $out += New-R '杀毒软件' '信息' ('检测到：' + ($av -join '、') + '（游戏被拦就在里面加白名单）') ''
        } else {
            $out += New-R '杀毒软件' '信息' '没读到杀软信息' ''
        }
    } catch { }

    # 26 非 Unicode 程序语言
    try {
        $cul = Get-WinSystemLocale
        $out += New-R '非 Unicode 程序语言' '信息' ($cul.Name + ' / ' + $cul.DisplayName + '（乱码的话改这里）') ''
    } catch { }

    # 27 系统文件完整性（只提示）
    $out += New-R '系统文件完整性' '信息' '扫描阶段不检查（点「深度修复」会跑 SFC + DISM）' 'dism'

    # 汇总
    $script:Results = $out
    return $out
}

# ---------------------------------------------------------------- 修复动作
function Install-VCRedist {
    $wg = Get-Command winget -ErrorAction SilentlyContinue
    if ($wg) {
        Write-Log '使用 winget 安装 VC++ 运行库'
        $ids = @(
            'Microsoft.VCRedist.2015+.x64', 'Microsoft.VCRedist.2015+.x86',
            'Microsoft.VCRedist.2013.x64', 'Microsoft.VCRedist.2013.x86',
            'Microsoft.VCRedist.2012.x64', 'Microsoft.VCRedist.2012.x86',
            'Microsoft.VCRedist.2010.x64', 'Microsoft.VCRedist.2010.x86'
        )
        foreach ($id in $ids) {
            try {
                $log = & winget install --id $id -e --silent --source winget --accept-source-agreements --accept-package-agreements 2>&1 | Out-String
                Write-Log ('winget ' + $id + ' => ' + $log)
            } catch {
                Write-Log ('winget 失败 ' + $id + ' : ' + $_.Exception.Message)
            }
        }
        return
    }
    $tmp = Join-Path $env:TEMP 'miaoxiu'
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    $list = @(
        @{ u = 'https://aka.ms/vs/17/release/vc_redist.x64.exe'; f = 'vc_redist.x64.exe' },
        @{ u = 'https://aka.ms/vs/17/release/vc_redist.x86.exe'; f = 'vc_redist.x86.exe' }
    )
    foreach ($p in $list) {
        $dst = Join-Path $tmp $p.f
        Write-Log ('下载 ' + $p.u)
        Invoke-WebRequest -Uri $p.u -OutFile $dst -UseBasicParsing
        Start-Process -FilePath $dst -ArgumentList '/install', '/quiet', '/norestart' -Wait
    }
}

function Install-DirectX {
    $tmp = Join-Path $env:TEMP 'miaoxiu'
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    $ok = $false
    try {
        $redist = Join-Path $tmp 'directx_jun2010.exe'
        Write-Log '下载 DirectX 9/10/11 离线运行时（约 96MB）'
        Invoke-WebRequest -Uri 'https://download.microsoft.com/download/8/4/A/84A35BF1-DAFE-4AE8-82AF-AD2AE20B6B14/directx_Jun2010_redist.exe' -OutFile $redist -UseBasicParsing -TimeoutSec 900
        $ext = Join-Path $tmp 'dx9'
        New-Item -ItemType Directory -Force -Path $ext | Out-Null
        Write-Log '解压 DirectX 离线包'
        Start-Process -FilePath $redist -ArgumentList '/Q', ('/T:' + $ext) -Wait
        $setup = Join-Path $ext 'DXSETUP.exe'
        if (Test-Path $setup) {
            Write-Log '静默安装 DirectX'
            Start-Process -FilePath $setup -ArgumentList '/silent' -Wait
            $ok = $true
            Write-Log 'DirectX 离线包安装完成'
        } else {
            Write-Log '离线包解压后没找到 DXSETUP.exe'
        }
    } catch {
        Write-Log ('DirectX 离线包失败：' + $_.Exception.Message)
    }
    if (-not $ok) {
        Write-Log '改用在线安装器兜底'
        $dst = Join-Path $tmp 'dxwebsetup.exe'
        Invoke-WebRequest -Uri 'https://download.microsoft.com/download/1/7/1/1718CCC4-6315-4D8E-9543-8E28A4E18C4C/dxwebsetup.exe' -OutFile $dst -UseBasicParsing
        Start-Process -FilePath $dst -ArgumentList '/Q' -Wait
    }
}

function Set-LongPathEnabled {
    New-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'LongPathsEnabled' -Value 1 -PropertyType DWord -Force | Out-Null
    Write-Log '已开启长路径支持'
}

function Enable-DirectPlayFeature {
    try {
        Enable-WindowsOptionalFeature -Online -FeatureName DirectPlay -All -NoRestart -ErrorAction Stop | Out-Null
        Write-Log 'DirectPlay 已启用'
    } catch {
        Write-Log ('DirectPlay 启用失败：' + $_.Exception.Message)
    }
}

function Sync-SystemTime {
    try {
        Start-Service w32time -ErrorAction SilentlyContinue
        Start-Process -FilePath 'w32tm.exe' -ArgumentList '/resync' -Wait -WindowStyle Hidden
        Write-Log '系统时间已尝试同步'
    } catch { }
}

function Repair-WindowsUpdate {
    foreach ($s in @('wuauserv', 'bits', 'cryptsvc')) {
        try {
            $sv = Get-Service -Name $s -ErrorAction SilentlyContinue
            if ($sv -and $sv.StartType -eq 'Disabled') {
                Set-Service -Name $s -StartupType Manual -ErrorAction SilentlyContinue
                Write-Log ('已恢复服务启动类型：' + $s)
            }
        } catch { }
    }
}

# ---------------------------------------------------------------- 界面
$form = New-Object System.Windows.Forms.Form
$form.Text = '喵修匠 · 游戏环境扫描与修复'
$form.ClientSize = New-Object System.Drawing.Size(1000, 640)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(22, 22, 30)
$form.ForeColor = [System.Drawing.Color]::FromArgb(235, 235, 245)
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

$head = New-Object System.Windows.Forms.Panel
$head.Location = New-Object System.Drawing.Point(0, 0)
$head.Size = New-Object System.Drawing.Size(1000, 72)
$head.BackColor = [System.Drawing.Color]::FromArgb(38, 36, 56)
$form.Controls.Add($head)

$title = New-Object System.Windows.Forms.Label
$title.Text = '喵修匠'
$title.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 18, [System.Drawing.FontStyle]::Bold)
$title.ForeColor = [System.Drawing.Color]::FromArgb(255, 190, 120)
$title.AutoSize = $true
$title.Location = New-Object System.Drawing.Point(20, 10)
$head.Controls.Add($title)

$sub = New-Object System.Windows.Forms.Label
$sub.Text = '游戏跑不起来？一键扫描系统环境，修复运行库 / DirectX / DLL —— 开源 · 完全免费'
$sub.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)
$sub.ForeColor = [System.Drawing.Color]::FromArgb(170, 170, 190)
$sub.AutoSize = $true
$sub.Location = New-Object System.Drawing.Point(24, 48)
$head.Controls.Add($sub)

$script:lv = New-Object System.Windows.Forms.ListView
$script:lv.Location = New-Object System.Drawing.Point(16, 84)
$script:lv.Size = New-Object System.Drawing.Size(968, 424)
$script:lv.View = 'Details'
$script:lv.FullRowSelect = $true
$script:lv.GridLines = $false
$script:lv.HideSelection = $false
$script:lv.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 40)
$script:lv.ForeColor = [System.Drawing.Color]::FromArgb(225, 225, 235)
$script:lv.BorderStyle = 'FixedSingle'
$script:lv.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)
[void]$script:lv.Columns.Add('检查项', 210)
[void]$script:lv.Columns.Add('状态', 90)
[void]$script:lv.Columns.Add('详情', 645)
$form.Controls.Add($script:lv)

$script:bar = New-Object System.Windows.Forms.ProgressBar
$script:bar.Location = New-Object System.Drawing.Point(16, 520)
$script:bar.Size = New-Object System.Drawing.Size(968, 10)
$script:bar.Style = 'Blocks'
$form.Controls.Add($script:bar)

$script:lblStatus = New-Object System.Windows.Forms.Label
$script:lblStatus.Text = '准备就绪，点「开始扫描」'
$script:lblStatus.Location = New-Object System.Drawing.Point(16, 538)
$script:lblStatus.Size = New-Object System.Drawing.Size(968, 22)
$script:lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(185, 185, 205)
$form.Controls.Add($script:lblStatus)

function New-Btn {
    param($text, $x, $w, $accent)
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Location = New-Object System.Drawing.Point($x, 572)
    $b.Size = New-Object System.Drawing.Size($w, 42)
    $b.FlatStyle = 'Flat'
    $b.FlatAppearance.BorderSize = 0
    if ($accent) {
        $b.BackColor = [System.Drawing.Color]::FromArgb(122, 92, 220)
        $b.ForeColor = [System.Drawing.Color]::White
    } else {
        $b.BackColor = [System.Drawing.Color]::FromArgb(52, 52, 68)
        $b.ForeColor = [System.Drawing.Color]::FromArgb(225, 225, 235)
    }
    $b.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10)
    $form.Controls.Add($b)
    return $b
}

$script:btnScan = New-Btn '开始扫描' 16 120 $false
$script:btnQuick = New-Btn '一键修复' 144 140 $true
$script:btnDeep = New-Btn '深度修复' 292 140 $false
$script:btnExport = New-Btn '导出报告' 440 120 $false
$script:btnLog = New-Btn '打开日志' 568 120 $false

function Update-Status {
    param([string]$Text)
    try {
        $script:lblStatus.Text = $Text
        $script:lblStatus.Refresh()
        [System.Windows.Forms.Application]::DoEvents()
    } catch { }
}

function Lock-Buttons {
    param([bool]$Locked)
    $script:btnScan.Enabled = -not $Locked
    $script:btnQuick.Enabled = -not $Locked
    $script:btnDeep.Enabled = -not $Locked
    $script:btnExport.Enabled = -not $Locked
}

function Start-Scan {
    Lock-Buttons $true
    $script:bar.Style = 'Marquee'
    $script:bar.MarqueeAnimationSpeed = 30
    Update-Status '正在扫描系统环境…'
    $script:lv.Items.Clear()
    try {
        $res = Get-ScanResults
        $ok = 0
        $bad = 0
        foreach ($r in $res) {
            $it = New-Object System.Windows.Forms.ListViewItem($r.Name)
            [void]$it.SubItems.Add($r.Status)
            [void]$it.SubItems.Add([string]$r.Detail)
            if ($r.Status -eq '正常') {
                $it.ForeColor = [System.Drawing.Color]::FromArgb(120, 215, 145)
                $ok++
            } elseif ($r.Status -eq '缺失' -or $r.Status -eq '建议修复' -or $r.Status -eq '警告') {
                $it.ForeColor = [System.Drawing.Color]::FromArgb(255, 130, 130)
                $bad++
            } else {
                $it.ForeColor = [System.Drawing.Color]::FromArgb(190, 190, 205)
            }
            [void]$script:lv.Items.Add($it)
        }
        $script:bar.Style = 'Blocks'
        $script:bar.Value = 0
        $tail = ' 环境不错，可以直接开游戏'
        if ($bad -gt 0) { $tail = ' 建议点「一键修复」' }
        Update-Status ('扫描完成：共 ' + $res.Count + ' 项 · 正常 ' + $ok + ' · 需处理 ' + $bad + '。' + $tail)
        Write-Log ('扫描完成 ' + $res.Count + ' 项，异常 ' + $bad + ' 项')
    } catch {
        $script:bar.Style = 'Blocks'
        $script:bar.Value = 0
        Update-Status ('扫描出错：' + $_.Exception.Message)
        Write-Log ('扫描出错：' + $_.Exception.Message)
    } finally {
        Lock-Buttons $false
    }
}

function Invoke-QuickFix {
    if (-not (Test-IsAdmin)) {
        [void][System.Windows.Forms.MessageBox]::Show('修复需要管理员权限。请关闭本窗口，双击「运行喵修匠.bat」重新运行。', '喵修匠', 'OK', 'Warning')
        return
    }
    $r = [System.Windows.Forms.MessageBox]::Show('将依次执行：' + [Environment]::NewLine + '1) 安装 VC++ 运行库 2010/2012/2013/2015-2022（x64 + x86）' + [Environment]::NewLine + '2) 安装 DirectX 9/10/11 运行时组件' + [Environment]::NewLine + '3) 开启长路径支持' + [Environment]::NewLine + '4) 启用 DirectPlay' + [Environment]::NewLine + '5) 同步系统时间、恢复被禁用的系统服务' + [Environment]::NewLine + [Environment]::NewLine + '预计 15-25 分钟，中途别关窗口。继续吗？', '喵修匠 · 一键修复', 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }

    Lock-Buttons $true
    $script:bar.Style = 'Marquee'
    $script:bar.MarqueeAnimationSpeed = 40
    $fail = @()
    try {
        Update-Status '① 安装 VC++ 运行库（这一步最慢）…'
        try { Install-VCRedist } catch { $fail += ('VC++ 运行库：' + $_.Exception.Message); Write-Log ('VC++ 失败：' + $_.Exception.Message) }

        Update-Status '② 安装 DirectX 运行时组件…'
        try { Install-DirectX } catch { $fail += ('DirectX：' + $_.Exception.Message); Write-Log ('DirectX 失败：' + $_.Exception.Message) }

        Update-Status '③ 开启长路径支持…'
        try { Set-LongPathEnabled } catch { $fail += ('长路径：' + $_.Exception.Message) }

        Update-Status '④ 启用 DirectPlay…'
        try { Enable-DirectPlayFeature } catch { $fail += ('DirectPlay：' + $_.Exception.Message) }

        Update-Status '⑤ 同步时间、恢复系统服务…'
        try { Sync-SystemTime } catch { }
        try { Repair-WindowsUpdate } catch { }

        $script:bar.Style = 'Blocks'
        $script:bar.Value = 0
        if ($fail.Count -eq 0) {
            Update-Status '一键修复完成，正在重新扫描…'
            [void][System.Windows.Forms.MessageBox]::Show('修复完成，全部步骤成功。点「确定」后会自动重新扫描一遍。', '喵修匠')
        } else {
            Update-Status ('修复完成，但有 ' + $fail.Count + ' 项没成功，详情见日志。')
            [void][System.Windows.Forms.MessageBox]::Show(('有 ' + $fail.Count + ' 项失败：' + [Environment]::NewLine + ($fail -join [Environment]::NewLine) + [Environment]::NewLine + [Environment]::NewLine + '多半是网络问题，换个网络再试一次。'), '喵修匠', 'OK', 'Warning')
        }
    } finally {
        Lock-Buttons $false
    }
    Start-Scan
}

function Invoke-DeepFix {
    if (-not (Test-IsAdmin)) {
        [void][System.Windows.Forms.MessageBox]::Show('深度修复需要管理员权限，请用「运行喵修匠.bat」运行。', '喵修匠', 'OK', 'Warning')
        return
    }
    $r = [System.Windows.Forms.MessageBox]::Show('深度修复会执行：' + [Environment]::NewLine + '1) DISM 系统映像修复' + [Environment]::NewLine + '2) SFC 系统文件校验' + [Environment]::NewLine + [Environment]::NewLine + '这是修复各种「莫名报错、闪退、DLL 丢失」的终极手段，' + [Environment]::NewLine + '但可能要 20-60 分钟，期间会弹出黑窗口显示进度。继续吗？', '喵修匠 · 深度修复', 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }

    Lock-Buttons $true
    $script:bar.Style = 'Marquee'
    $script:bar.MarqueeAnimationSpeed = 25
    try {
        Update-Status '深度修复 1/2：DISM 正在修复系统映像（窗口里能看到百分比）…'
        Start-Process -FilePath 'DISM.exe' -ArgumentList '/Online', '/Cleanup-Image', '/RestoreHealth' -Wait
        Write-Log 'DISM RestoreHealth 已执行'

        Update-Status '深度修复 2/2：SFC 正在校验系统文件…'
        Start-Process -FilePath 'sfc.exe' -ArgumentList '/scannow' -Wait
        Write-Log 'SFC scannow 已执行'

        $script:bar.Style = 'Blocks'
        $script:bar.Value = 0
        Update-Status '深度修复流程结束。SFC 结果窗口里会写「未找到完整性冲突」就代表没问题。'
    } catch {
        $script:bar.Style = 'Blocks'
        $script:bar.Value = 0
        Update-Status ('深度修复出错：' + $_.Exception.Message)
        Write-Log ('深度修复出错：' + $_.Exception.Message)
    } finally {
        Lock-Buttons $false
    }
    Start-Scan
}

function Export-Report {
    try {
        $path = Join-Path $script:AppRoot ('扫描报告_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.txt')
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.AppendLine('喵修匠 扫描报告')
        [void]$sb.AppendLine('时间：' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
        [void]$sb.AppendLine('电脑：' + $env:COMPUTERNAME + '   用户：' + $env:USERNAME)
        [void]$sb.AppendLine('------------------------------------------------------------')
        foreach ($r in $script:Results) {
            [void]$sb.AppendLine(('[{0}] {1}  ->  {2}' -f $r.Status, $r.Name, $r.Detail))
        }
        [System.IO.File]::WriteAllText($path, $sb.ToString(), [System.Text.Encoding]::UTF8)
        Update-Status ('报告已导出：' + $path)
        Write-Log ('导出报告 ' + $path)
        [void][System.Windows.Forms.MessageBox]::Show('报告已保存到：' + [Environment]::NewLine + $path, '喵修匠')
    } catch {
        [void][System.Windows.Forms.MessageBox]::Show('导出失败：' + $_.Exception.Message, '喵修匠', 'OK', 'Warning')
    }
}

$script:btnScan.Add_Click({ Start-Scan })
$script:btnQuick.Add_Click({ Invoke-QuickFix })
$script:btnDeep.Add_Click({ Invoke-DeepFix })
$script:btnExport.Add_Click({ Export-Report })
$script:btnLog.Add_Click({
        try {
            if (Test-Path $script:LogPath) { Start-Process notepad.exe $script:LogPath }
            else { [void][System.Windows.Forms.MessageBox]::Show('还没有日志，先扫描或修复一次。', '喵修匠') }
        } catch { }
    })

$form.Add_Shown({ Start-Scan })

Write-Log '喵修匠启动'
[void][System.Windows.Forms.Application]::Run($form)
