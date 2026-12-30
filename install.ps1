param([string]$Terminal, [string]$ClaudeDir = "$env:USERPROFILE\.claude", [string]$ImageDir = "$env:USERPROFILE\.config\windows-terminal", [switch]$SkipFont)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$utf8 = New-Object Text.UTF8Encoding($false)
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
function Read-Json($f) { [IO.File]::ReadAllText($f) | ConvertFrom-Json }
function Set-Prop($o, $n, $v) { $o | Add-Member -NotePropertyName $n -NotePropertyValue $v -Force }
function Save-Json($f, $o) {
    $t = $o | ConvertTo-Json -Depth 32
    $null = $t | ConvertFrom-Json
    if (Test-Path -LiteralPath $f) { Copy-Item -LiteralPath $f "$f.before-paper-book-$stamp" }
    [IO.File]::WriteAllText($f, $t, $utf8)
}
$cfg = Read-Json "$here\terminal.json"
Add-Type -AssemblyName System.Drawing
$fonts = (New-Object System.Drawing.Text.InstalledFontCollection).Families | ForEach-Object { $_.Name }

# 1. 글꼴: 없을 때만 이 사용자에게 설치
if (-not $SkipFont -and $fonts -notcontains 'Noto Serif KR') {
    $dir = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
    New-Item -ItemType Directory -Force $dir | Out-Null
    Copy-Item -LiteralPath "$here\NotoSerifKR-VF.ttf" $dir -Force
    $key = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    if (-not (Test-Path $key)) { New-Item $key -Force | Out-Null }
    New-ItemProperty $key -Name 'Noto Serif KR (TrueType)' -Value "$dir\NotoSerifKR-VF.ttf" -Force | Out-Null
    Write-Host '[글꼴] Noto Serif KR 설치함'
} else { Write-Host '[글꼴] 건너뜀 (이미 있음)' }
# 아이콘용 Meslo 글꼴이 없는 PC에서는 목록에서 뺌
if ($fonts -notcontains 'MesloLGM Nerd Font') { $cfg.defaults.font.face = 'Courier New, Noto Serif KR' }

# 2. Windows Terminal: 기존 설정은 두고 테마 부분만 바꿈
if (-not $Terminal) {
    $Terminal = @("$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json") | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
if ($Terminal) {
    $s = Read-Json $Terminal
    if (-not $s.profiles -or $s.profiles -is [array]) { throw 'Windows Terminal 설정 형식이 예상과 달라서 바꾸지 않았어요.' }
    New-Item -ItemType Directory -Force $ImageDir | Out-Null
    $img = Join-Path $ImageDir 'paper-book.jpg'
    Copy-Item -LiteralPath "$here\paper-book.jpg" $img -Force
    if (-not $s.profiles.defaults) { Set-Prop $s.profiles 'defaults' (New-Object PSObject) }
    foreach ($p in $cfg.defaults.PSObject.Properties) { Set-Prop $s.profiles.defaults $p.Name $p.Value }
    Set-Prop $s.profiles.defaults 'backgroundImage' $img
    Set-Prop $s 'schemes' @(@($s.schemes | Where-Object { $_ -and $_.name -ne 'Paper Book' }) + $cfg.scheme)
    Set-Prop $s 'themes' @(@($s.themes | Where-Object { $_ -and $_.name -ne 'Paper Book' }) + $cfg.theme)
    Set-Prop $s 'theme' 'Paper Book'
    Save-Json $Terminal $s
    Write-Host '[터미널] 적용함'
    $own = @($s.profiles.list | Where-Object { $_.colorScheme -or $_.font -or $_.backgroundImage } | ForEach-Object { $_.name })
    if ($own.Count) { Write-Host "[터미널] 자체 색/글꼴이 있어 다르게 보일 수 있는 프로필: $($own -join ', ')" }
} else { Write-Host '[터미널] Windows Terminal 설정이 없어 건너뜀. 터미널을 한 번 실행한 뒤 다시 설치하세요.' }

# 3. Claude Code
if (Test-Path -LiteralPath $ClaudeDir) {
    New-Item -ItemType Directory -Force "$ClaudeDir\themes" | Out-Null
    Copy-Item -LiteralPath "$here\paper-book.json" "$ClaudeDir\themes" -Force
    $f = "$ClaudeDir\settings.json"
    $c = if (Test-Path -LiteralPath $f) { Read-Json $f } else { New-Object PSObject }
    Set-Prop $c 'theme' 'custom:paper-book'
    Save-Json $f $c
    Write-Host '[Claude Code] 적용함'
} else { Write-Host '[Claude Code] 설치되어 있지 않아 건너뜀. 설치한 뒤 다시 실행하세요.' }
Write-Host '끝났어요. 터미널과 Claude Code를 닫았다가 다시 여세요.'
