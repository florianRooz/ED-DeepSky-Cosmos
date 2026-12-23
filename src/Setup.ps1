param(
    [ValidateSet('Install','Remove')][string]$Action = 'Install',
    [string]$GamePath = ''
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
$modName = 'EDDeepSkyCosmos'
$payload = Join-Path $PSScriptRoot $modName
$manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'payload-manifest.json') -Raw | ConvertFrom-Json
function Require([bool]$condition,[string]$message) {
    if (-not $condition) { throw $message }
}
function FileHash([string]$path) {
    (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
}
function ReadText([string]$path) {
    [IO.File]::ReadAllText($path)
}
function CheckClosed {
    $block = @('EliteDangerous64','EDLaunch','EDHM_UI','EDHM-UI','EDHM','EDAtmospheres','ed-up-launcher')
    $running = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $block -contains $_.ProcessName })
    Require ($running.Count -eq 0) ('Close Elite and mod helpers first: ' + (($running | Select-Object -ExpandProperty ProcessName -Unique) -join ', '))
    foreach ($name in @('Local\EDAtmospheresTerrainCollectorV1','Local\EDAtmospheresLauncherV1','Local\RCAtmoCompatLiveV1')) {
        $mutex = $null
        if ([Threading.Mutex]::TryOpenExisting($name,[ref]$mutex)) {
            $mutex.Dispose()
            throw 'Close your Atmospheres or compatibility session first.'
        }
    }
}
function FindGame {
    $candidates = New-Object 'System.Collections.Generic.List[string]'
    $steamRoots = New-Object 'System.Collections.Generic.List[string]'
    $pf86 = ${env:ProgramFiles(x86)}
    if ($pf86) { $steamRoots.Add((Join-Path $pf86 'Steam')) }
    $reg = Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue
    if ($reg -and $reg.PSObject.Properties['SteamPath']) { $steamRoots.Add([string]$reg.SteamPath) }
    foreach ($steam in @($steamRoots | Select-Object -Unique)) {
        $candidates.Add((Join-Path $steam 'steamapps\common\Elite Dangerous\Products\elite-dangerous-odyssey-64'))
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf -PathType Leaf) {
            foreach ($m in [regex]::Matches((ReadText $vdf),'(?im)^\s*"path"\s+"([^"]+)"')) {
                $library = $m.Groups[1].Value.Replace('\\','\')
                $candidates.Add((Join-Path $library 'steamapps\common\Elite Dangerous\Products\elite-dangerous-odyssey-64'))
            }
        }
    }
    if ($env:LOCALAPPDATA) {
        $candidates.Add((Join-Path $env:LOCALAPPDATA 'Frontier_Developments\Products\elite-dangerous-odyssey-64'))
    }
    foreach ($candidate in @($candidates | Select-Object -Unique)) {
        if (Test-Path -LiteralPath (Join-Path $candidate 'EliteDangerous64.exe') -PathType Leaf) { return $candidate }
    }
    if ($candidates.Count -gt 0) { return $candidates[0] }
    return ''
}
function GetActiveMods([string]$game) {
    $root = Join-Path $game 'd3dx.ini'
    Require (Test-Path -LiteralPath $root -PathType Leaf) 'No d3dx.ini. Install a compatible EDHM/3DMigoto hook first; Deep Sky does not install or replace DLLs.'
    $includeMatches = [regex]::Matches((ReadText $root),'(?im)^\s*include_recursive\s*=\s*((?:RCAtmoHUD|EDHM-ini)[/\\]3rdPartyMods)\s*(?:;[^\r\n]*)?$')
    Require ($includeMatches.Count -eq 1) 'Expected exactly one active EDHM-compatible 3rdPartyMods include. See README for manual installation.'
    $include = $includeMatches[0].Groups[1].Value.Replace('/','\')
    $parent = Join-Path $game $include
    Require (Test-Path -LiteralPath $parent -PathType Container) 'Active 3rdPartyMods directory not found. Configure EDHM first.'
    return $parent
}
function FindConfigs([string]$game) {
    $q = New-Object 'System.Collections.Generic.Queue[string]'
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $q.Enqueue((Join-Path $game 'd3dx.ini'))
    while ($q.Count -gt 0) {
        $f = [IO.Path]::GetFullPath($q.Dequeue())
        if (-not (Test-Path -LiteralPath $f -PathType Leaf) -or -not $seen.Add($f)) { continue }
        Require ($seen.Count -le 1800) 'Too many included configuration files. Stop for manual review.'
        $text = ReadText $f
        [PSCustomObject]@{Path=$f; Text=$text}
        foreach ($m in [regex]::Matches($text,'(?im)^\s*(include_recursive|include)\s*=\s*([^\r\n;]+)')) {
            $name = $m.Groups[2].Value.Trim().Trim('"').Replace('/','\')
            foreach ($dir in @(@($game,(Split-Path -Parent $f)) | Select-Object -Unique)) {
                if ([IO.Path]::IsPathRooted($name)) { $p = $name } else { $p = Join-Path $dir $name }
                if ($m.Groups[1].Value -eq 'include_recursive' -and (Test-Path -LiteralPath $p -PathType Container)) {
                    foreach ($child in @(Get-ChildItem -LiteralPath $p -Filter '*.ini' -File -Recurse -ErrorAction Stop)) {
                        $q.Enqueue($child.FullName)
                    }
                } elseif ($m.Groups[1].Value -eq 'include' -and (Test-Path -LiteralPath $p -PathType Leaf)) {
                    $q.Enqueue($p)
                }
            }
        }
    }
}
function CheckConflicts([string]$game,[string]$skipFolder = '') {
    foreach ($c in @(FindConfigs $game)) {
        if ($skipFolder) {
            $prefix = [IO.Path]::GetFullPath($skipFolder).TrimEnd('\') + '\'
            if ($c.Path.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) { continue }
        }
        Require (-not [regex]::IsMatch($c.Text,'(?im)^\s*hash\s*=\s*5c48a94ae73b9158\b')) ('Existing sky shader override in ' + $c.Path + '. Remove old Deep Sky or conflicting mods first.')
        foreach ($m in [regex]::Matches($c.Text,'(?im)^\s*(?:key|back)\s*=\s*([^\r\n;]+)')) {
            $keys = @($m.Groups[1].Value.Trim().ToUpperInvariant() -split '\s+')
            $numeric = @($keys | Where-Object { $_ -in @('4','5','6','7','VK_4','VK_5','VK_6','VK_7') }).Count -gt 0
            $excluded = @($keys | Where-Object { $_ -in @('NO_CTRL','ALT','SHIFT','NO_MODIFIERS','NO_RETURN','NO_VK_RETURN') }).Count -gt 0
            Require (-not ($numeric -and -not $excluded)) ('Potential Ctrl+Enter+4/5/6/7 conflict in ' + $c.Path + ': ' + $m.Value)
        }
    }
}
function CheckPayload([string]$folder) {
    Require (@($manifest.files.PSObject.Properties).Count -eq 16) 'Unexpected payload manifest.'
    foreach ($file in $manifest.files.PSObject.Properties) {
        Require ($file.Name -match '^[A-Za-z0-9_]+\.(ini|hlsl|dds)$') 'Invalid payload filename.'
        $p = Join-Path $folder $file.Name
        Require (Test-Path -LiteralPath $p -PathType Leaf) ('Missing file: ' + $file.Name)
        $item = Get-Item -LiteralPath $p -Force
        Require (-not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) ('Unexpected linked file: ' + $file.Name)
        Require ((FileHash $p) -eq $file.Value) ('File does not match packaged hash: ' + $file.Name)
    }
}
function CheckLegacy([string]$folder) {
    $oldMan = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'legacy-manifest.json') -Raw | ConvertFrom-Json
    $dir = Get-Item -LiteralPath $folder -Force
    Require (-not ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) 'Unexpected linked legacy folder.'
    $ini = Join-Path $folder 'DeepSkyCatalogue.ini'
    Require (Test-Path -LiteralPath $ini -PathType Leaf) 'Previous installation is incomplete. Use its own rollback tools.'
    $h = FileHash $ini
    if ($h -eq $oldMan.base.'DeepSkyCatalogue.ini') { $expected = $oldMan.base }
    elseif ($h -eq $oldMan.smudge.'DeepSkyCatalogue.ini') { $expected = $oldMan.smudge }
    else { throw 'Previous test config was modified. Use its own rollback tools.' }
    $entries = @(Get-ChildItem -LiteralPath $folder -Force)
    $keys = @($expected.PSObject.Properties | Select-Object -ExpandProperty Name)
    Require ($entries.Count -eq $keys.Count) 'Legacy test contains extra or missing files; use its own rollback tools.'
    foreach ($entry in $entries) {
        Require (-not $entry.PSIsContainer -and -not ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -and ($keys -contains $entry.Name)) ('Unexpected old file: ' + $entry.Name)
        Require ((FileHash $entry.FullName) -eq $expected.PSObject.Properties[$entry.Name].Value) ('Old file unexpectedly changed: ' + $entry.Name)
    }
}
function CheckShaders {
    # Use a directly owned Process object. Start-Process -PassThru can
    # fail to retain reliable exit-status information on Windows PowerShell.
    # Require both a successful exit and an explicit per-run success token.
    foreach ($name in @('bank_2_real.hlsl','bank_3_real.hlsl','bank_4_real.hlsl','smudge_real.hlsl')) {
        Write-Host "Checking $name ..."
        $token = [Guid]::NewGuid().ToString('N')
        $resultPath = Join-Path ([IO.Path]::GetTempPath()) ('EDDeepSky-compile-' + $token + '.ok')
        $info = New-Object System.Diagnostics.ProcessStartInfo
        $info.FileName = Join-Path $PSHOME 'powershell.exe'
        $info.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + (Join-Path $PSScriptRoot 'CheckShader.ps1') + '" -Shader "' + (Join-Path $payload $name) + '" -ResultPath "' + $resultPath + '" -Token "' + $token + '"'
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $false
        $proc = New-Object System.Diagnostics.Process
        $proc.StartInfo = $info
        try {
            Require ($proc.Start()) ("Unable to start compiler check for $name.")
            # Keep the native handle open until the exit status is read.
            $handle = $proc.Handle
            Require ($handle -ne [IntPtr]::Zero) ("Unable to retain compiler process handle for $name.")
            if (-not $proc.WaitForExit(90000)) {
                $proc.Kill()
                $proc.WaitForExit()
                throw "Shader check timed out for $name. No game files changed."
            }
            $proc.WaitForExit()
            $exitCode = $proc.ExitCode
            Write-Host ("Compiler exit code: " + $exitCode)
            Require ($exitCode -eq 0) ("Shader check failed for $name (exit " + $exitCode + "). No game files changed.")
            Require (Test-Path -LiteralPath $resultPath -PathType Leaf) ("Compiler did not report successful compilation for $name.")
            Require ((ReadText $resultPath) -ceq $token) ("Unexpected compilation result for $name.")
            Write-Host "Shader check passed." -ForegroundColor Green
        } finally {
            $proc.Dispose()
            if (Test-Path -LiteralPath $resultPath -PathType Leaf) {
                Remove-Item -LiteralPath $resultPath -Force
            }
        }
    }
}
try {
    Write-Host 'ED DEEP SKY COSMOS - 1.2.0 RC2' -ForegroundColor Cyan
    CheckClosed
    $default = FindGame
    if (-not $GamePath) {
        $answer = Read-Host "Odyssey game folder [$default]"
        $GamePath = if ($answer.Trim()) { $answer.Trim().Trim('"') } else { $default }
    }
    Require ([bool]$GamePath) 'Enter the folder containing EliteDangerous64.exe.'
    $game = (Resolve-Path -LiteralPath $GamePath).ProviderPath
    Require (Test-Path -LiteralPath (Join-Path $game 'EliteDangerous64.exe') -PathType Leaf) 'This is not the Odyssey game folder. Choose the folder containing EliteDangerous64.exe.'
    $parent = GetActiveMods $game
    $target = Join-Path $parent $modName
    if ($Action -eq 'Install') {
        if (Test-Path -LiteralPath $target) {
            Require (Test-Path -LiteralPath $target -PathType Container) 'Invalid target path.'
            Require (-not ((Get-Item -LiteralPath $target -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) 'Unexpected linked mod folder.'
            CheckPayload $target
            Write-Host 'This release is already installed. No files changed.'
            exit 0
        }
        $legacy = Join-Path $parent 'EDDeepSkyCosmosBankedV111'
        if (Test-Path -LiteralPath $legacy -PathType Container) {
            CheckLegacy $legacy
            Write-Host 'Verified your banked 1.1.1/1.1.2 test. It will be backed up outside the active include.'
        } else { $legacy = '' }
        foreach ($older in @('EDDeepSkyCosmosV11','EDDeepSkyHeavensV10','EDDeepSkySurveyV09','EDDeepSkyCatalogueV081','EDDeepSkyCatalogueV08','EDDeepSkyAtlasV07','EDDeepSkyAtlasV06','EDDeepSkyMarkerV04','EDDeepSkyCubeV05','EDDeepSky_PassProbe.ini','EDDeepSky_TargetedCapture.ini')) {
            Require (-not (Test-Path -LiteralPath (Join-Path $parent $older))) ('Previous Deep Sky test found: ' + $older + '. Restore smudge patch if applicable, then remove the prior release with its own scripts. No changes made.')
        }
        Require (-not [regex]::IsMatch((ReadText (Join-Path $game 'd3dx.ini')),'(?im)^\s*export_shaders\s*=\s*1\b')) 'Shader export is active. Restore the diagnostic setup first.'
        CheckConflicts $game $legacy
        CheckPayload $payload
        Write-Host ("Will install only: " + $target)
        Write-Host 'No game DLLs, root configuration or other mod files will be overwritten.'
        if ((Read-Host 'Type INSTALL to continue') -ne 'INSTALL') { Write-Host 'Cancelled.'; exit 0 }
        CheckShaders
        CheckClosed
        # Stage in game root (not the active recursive include), then commit.
        $stage = Join-Path $game ('.EDDeepSky-stage-' + [Guid]::NewGuid().ToString('N'))
        $backup = ''
        $oldMoved = $false
        try {
            New-Item -ItemType Directory -Path $stage | Out-Null
            foreach ($file in $manifest.files.PSObject.Properties) {
                Copy-Item -LiteralPath (Join-Path $payload $file.Name) -Destination (Join-Path $stage $file.Name)
            }
            CheckPayload $stage
            CheckClosed
            Require ((GetActiveMods $game) -eq $parent) 'Active include changed during setup.'
            Require (-not (Test-Path -LiteralPath $target)) 'Target appeared during setup. Stopped.'
            if ($legacy) {
                CheckLegacy $legacy
                $backup = Join-Path (Split-Path -Parent $game) ('EDDeepSky-Test-Backup-' + [Guid]::NewGuid().ToString('N'))
                Move-Item -LiteralPath $legacy -Destination $backup -ErrorAction Stop
                $oldMoved = $true
                Write-Host ('Previous test preserved at: ' + $backup)
            }
            CheckConflicts $game
            Move-Item -LiteralPath $stage -Destination $target -ErrorAction Stop
            CheckPayload $target
        } catch {
            if ($oldMoved -and -not (Test-Path -LiteralPath $target) -and -not (Test-Path -LiteralPath $legacy)) {
                Move-Item -LiteralPath $backup -Destination $legacy -ErrorAction Stop
                Write-Host 'Restored original test directory after failed installation.'
            } elseif ($oldMoved) {
                Write-Host ('Old test backup remains at: ' + $backup)
            }
            throw
        } finally {
            if (Test-Path -LiteralPath $stage -PathType Container) {
                Remove-Item -LiteralPath $stage -Recurse -Force
            }
        }
        Write-Host 'Installed. Launch Elite normally. Default: 512 compact galaxies.' -ForegroundColor Green
        Write-Host 'Ctrl+Enter+4 real size | 5 showcase | 6 cycle count | 7 off'
        Write-Host 'Preferences save on a normal game exit.'
    } else {
        Require (Test-Path -LiteralPath $target -PathType Container) 'Deep Sky is not installed in the active directory.'
        $folder = Get-Item -LiteralPath $target -Force
        Require (-not ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) 'Unexpected linked mod folder.'
        CheckPayload $target
        if ((Read-Host 'Type REMOVE to uninstall only Deep Sky') -ne 'REMOVE') { Write-Host 'Cancelled.'; exit 0 }
        CheckClosed
        # INI first: the mod can no longer be loaded if a later file deletion fails.
        $ini = Join-Path $target 'DeepSkyCatalogue.ini'
        Remove-Item -LiteralPath $ini -Force
        foreach ($file in $manifest.files.PSObject.Properties) {
            if ($file.Name -ne 'DeepSkyCatalogue.ini') { Remove-Item -LiteralPath (Join-Path $target $file.Name) -Force }
        }
        if (@(Get-ChildItem -LiteralPath $target -Force).Count -eq 0) { Remove-Item -LiteralPath $target }
        Write-Host 'Removed. All existing hook and other mod files preserved.' -ForegroundColor Green
        Write-Host 'Shared user configuration was not erased; your preferences may remain for a future reinstall.'
    }
    exit 0
} catch {
    Write-Host ("STOP: " + $_.Exception.Message) -ForegroundColor Red
    Write-Host 'If Windows denied access to Program Files, run the matching CMD as administrator. Do not retry a conflicting installation.'
    exit 1
}
