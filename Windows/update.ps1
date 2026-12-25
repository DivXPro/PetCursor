$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.Windows.Forms
$manual = $env:PET_MANUAL -eq '1'
function Localize($zh, $en) {
    if ((Get-UICulture).TwoLetterISOLanguageName -eq 'zh') { return $zh }
    return $en
}
function Notify([string]$text) {
    [void][Windows.Forms.MessageBox]::Show($text,'PetCursor')
}
try {
    $api = 'https://api.github.com/repos/DivXPro/PetCursor/releases/latest'
    try {
        $release = Invoke-RestMethod -Uri $api -UserAgent 'PetCursor' -TimeoutSec 30
    } catch {
        $release = Invoke-RestMethod -Uri 'https://github.com/DivXPro/PetCursor/releases/latest/download/update.json' -UserAgent 'PetCursor' -TimeoutSec 30
    }
    $tag = $release.tag_name
    if ($tag -notmatch '^v[0-9]+\.[0-9]+\.[0-9]+$') {throw (Localize '无法识别版本' "Unknown version")}
    if ([version]$tag.Substring(1) -le [version]$env:PET_VERSION) {
        if ($manual) { Notify (Localize "当前已是最新版本 v$env:PET_VERSION" "You are up to date. Version $env:PET_VERSION") }
        exit
    }
    if ($manual -and [Windows.Forms.MessageBox]::Show((Localize "发现新版本 $tag，是否安装并重启？" "Install $tag and restart?"),'PetCursor','YesNo') -ne 'Yes') {exit}
    $name = 'PetCursor-Windows-x64.zip'
    $asset = $release.assets | Where-Object name -eq $name
    if ($asset.digest -notmatch '^sha256:[a-f0-9]{64}$') {throw (Localize '缺少下载校验信息' "Missing checksum")}
    $app = Get-Process -Id $env:PET_PID
    $root = Split-Path -Parent $app.Path
    $stage = Join-Path $root ('.update-' + [guid]::NewGuid())
    [void][IO.Directory]::CreateDirectory($stage)
    $zip = Join-Path $stage $name
    Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/DivXPro/PetCursor/releases/download/$tag/$name" -OutFile $zip -TimeoutSec 300
    $stream = [IO.File]::OpenRead($zip)
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $digest = [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '')
    } finally {
        $stream.Dispose()
        $sha.Dispose()
    }
    if (("sha256:" + $digest) -ne $asset.digest) {throw (Localize '下载校验失败' "Checksum mismatch")}
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $stage)
    $files = 'PetCursor.exe','PetCursor.dat'
    foreach ($file in $files) {
        if (!(Test-Path -LiteralPath "$stage\PetCursor\$file" -PathType Leaf)) {throw (Localize '安装包不完整' "Incomplete package")}
    }
    if ($app.HasExited) {exit}
    if (!$manual -and !(Get-ItemPropertyValue HKCU:\Software\PetCursor AutoUpdate)) {exit}
    [void][IO.File]::WriteAllText($env:PET_READY,'ready')
    if (!$app.WaitForExit(15000)) {throw (Localize '程序未退出' "PetCursor did not exit")}
    try {
        foreach ($file in $files) {
            [IO.File]::Move("$root\$file","$stage\$file.old")
            [IO.File]::Move("$stage\PetCursor\$file","$root\$file")
        }
        Start-Process -FilePath "$root\PetCursor.exe"
    } catch {
        foreach ($file in $files) {
            if (Test-Path -LiteralPath "$stage\$file.old") {
                Move-Item -LiteralPath "$stage\$file.old" -Destination "$root\$file" -Force
            }
        }
        Start-Process -FilePath "$root\PetCursor.exe"
        throw
    }
    Remove-Item -LiteralPath $stage -Recurse -Force
} catch {
    if ($env:PET_TEST_LOG) { [IO.File]::WriteAllText($env:PET_TEST_LOG, $_.Exception.Message + $_.ScriptStackTrace) }
    if ($manual) {Notify ((Localize "更新失败，" "Update failed. ") + $_.Exception.Message)}
}
