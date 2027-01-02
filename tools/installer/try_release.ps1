# try_release.ps1 -Version 0.7.5 -Part old|play-old|update|play-new|server|uninstall, in this order: tries build\release on a throwaway Windows machine (GitHub's), NOT on your own PC:
# it installs, updates and uninstalls the game and writes into its save folder.
param([string]$Version, [string]$Part)
$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'Only for the build machine: this touches the installed game and its saves.' }

$app = "$env:LOCALAPPDATA\Programs\Star Wars Wild Space"
$game = "$app\StarWarsWildSpace.exe"
$data = "$env:APPDATA\Godot\app_userdata"
$script:n = 0

function Check([bool]$ok, [string]$what) {
    if (-not $ok) { throw "FAILED: $what" }
    Write-Host "ok: $what"
}

# Starts a program with its own output files: one that hangs must not hold on to the output of the whole build step
function Launch([string]$exe, [string]$arguments) {
    $script:n++
    Write-Host "$(Get-Date -Format HH:mm:ss) starting: $(Split-Path $exe -Leaf) $arguments"
    $p = Start-Process $exe $arguments -PassThru -RedirectStandardOutput "out$n.txt" -RedirectStandardError "err$n.txt"
    $null = $p.Handle  # without it ExitCode stays empty
    $p.PriorityClass = 'BelowNormal'  # leaves the machine able to report
    return $p
}

function Run([string]$exe, [string]$arguments, [int]$seconds) {
    $p = Launch $exe $arguments
    $end = (Get-Date).AddSeconds($seconds)
    for ($i = 0; (Get-Date) -lt $end; $i++) {
        if ($p.WaitForExit(500)) { return $p.ExitCode }
        $p.Refresh()
        $mb = [int]($p.PrivateMemorySize64 / 1MB)
        if ($i % 10 -eq 0) { Write-Host "  $(Get-Date -Format HH:mm:ss) $mb MB, $([int]$p.CPU) s of CPU, $((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1KB -as [int]) MB free" }
        # A machine without memory freezes, and the log with it
        if ($mb -gt 6000) { Write-Host "  stopped at $mb MB"; break }
    }
    Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -eq $p.Id -or $_.ParentProcessId -eq $p.Id } | Format-List Name, CommandLine | Out-Host
    taskkill /PID $p.Id /T /F | Out-Host
    Get-Content "out$n.txt", "err$n.txt" | Select-Object -Last 60 | Out-Host
    throw "FAILED: $exe $arguments did not end by itself within $seconds s and 6000 MB"
}

function Log([string]$file, [string]$what) {
    $text = Get-Content $file -Raw
    if ($text -match 'SCRIPT ERROR|Parse Error') { Write-Host $text; throw "FAILED: script errors in $what" }
    return $text
}

function Save { return Get-ChildItem $data -Recurse -Filter offline_save.json }

function Hero { return [regex]::Match((Get-Content (Save).FullName -Raw), '"hero_id"\s*:\s*"([^"]+)"').Groups[1].Value }

# The last release is installed and played first, so that this is an update with a real save
switch ($Part) {
    'old' {
        gh release download v0.6.1-alpha --pattern '*Setup.exe' --dir build\old
        Check ((Run (Get-Item build\old\*.exe).FullName '/VERYSILENT /SUPPRESSMSGBOXES /CURRENTUSER' 180) -eq 0) 'v0.6.1 installs'
        Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Star Wars*" -Recurse | Format-Table Length, FullName | Out-Host
    }
    'play-old' {
        $null = Run $game "--headless --quit-after 300 --log-file `"$PWD\old.log`" -- --quickplay" 180
        Check (@(Save).Count -eq 1) 'v0.6.1 wrote a save'
        Check ((Hero) -ne '') "the save has a hero ($(Hero))"
        Hero | Set-Content hero.txt
    }
    'update' {
        $setup = (Resolve-Path "build\release\Star-Wars-Wild-Space-v$Version-Setup.exe").Path
        Check ((Run $setup '/VERYSILENT /SUPPRESSMSGBOXES /CURRENTUSER' 240) -eq 0) "v$Version installs over it"
        Check ((Get-Item $game).VersionInfo.FileVersion -like "$Version*") "the installed game is v$Version"
        Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Star Wars Wild Space" | Format-Table Length, Name | Out-Host
        Check (Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Star Wars Wild Space\Star Wars Wild Space.lnk") 'it is in the start menu'
    }
    'play-new' {
        $null = Run $game "--headless --quit-after 1500 --log-file `"$PWD\new.log`" -- --quickplay" 240
        $null = Log new.log 'the game'
        Check (@(Save).Count -eq 1) 'the update uses the same save folder'
        Check ((Hero) -eq (Get-Content hero.txt)) 'the hero from v0.6.1 is still there'
    }
    'server' {
        # No --headless: the server is a window, as for players
        $server = Launch (Resolve-Path "build\release\Star-Wars-Wild-Space-v$Version-Server.exe").Path "--log-file `"$PWD\server.log`""
        Start-Sleep 15
        Check (-not $server.HasExited) 'the server program runs'
        Check ($null -ne (Get-NetUDPEndpoint -LocalPort 7777 -ErrorAction SilentlyContinue)) 'the server listens on port 7777'
        $code = Run $game "--headless --log-file `"$PWD\client.log`" -- --join 127.0.0.1 --smoke-test" 60
        Get-Content client.log
        Check ($code -eq 0 -and (Log client.log 'the client').Contains('smoke_test_complete')) 'the installed game signs in and opens a room'
        Stop-Process -Id $server.Id
        Start-Sleep 2
        Get-Content server.log
        $null = Log server.log 'the server'
    }
    'uninstall' {
        Check ((Run "$app\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES' 120) -eq 0) 'it uninstalls'
        Start-Sleep 5
        Check (-not (Test-Path $game)) 'the game is gone'
        Check (@(Save).Count -eq 1) 'the save stays'
    }
    default { throw "unknown part: $Part" }
}
