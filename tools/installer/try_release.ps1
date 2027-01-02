# try_release.ps1 -Version 0.7.5: tries build\release on a throwaway Windows machine (GitHub's), NOT on your own PC:
# it installs, updates and uninstalls the game and writes into its save folder.
param([string]$Version)
$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'Only for the build machine: this touches the installed game and its saves.' }

$app = "$env:LOCALAPPDATA\Programs\Star Wars Wild Space"
$game = "$app\StarWarsWildSpace.exe"
$data = "$env:APPDATA\Godot\app_userdata"

function Check([bool]$ok, [string]$what) {
    if (-not $ok) { throw "FAILED: $what" }
    Write-Host "ok: $what"
}

function Run([string]$exe, [string]$arguments, [int]$seconds) {
    $p = Start-Process $exe $arguments -PassThru
    $null = $p.Handle  # without it ExitCode stays empty
    if (-not $p.WaitForExit($seconds * 1000)) { $p.Kill(); throw "FAILED: $exe $arguments still runs after $seconds s" }
    return $p.ExitCode
}

function Log([string]$file, [string]$what) {
    $text = Get-Content $file -Raw
    if ($text -match 'SCRIPT ERROR|Parse Error') { Write-Host $text; throw "FAILED: script errors in $what" }
    return $text
}

# The last release is installed and played first, so that this is an update with a real save
gh release download v0.6.1-alpha --pattern '*Setup.exe' --dir build\old
Check ((Run (Get-Item build\old\*.exe).FullName '/VERYSILENT /SUPPRESSMSGBOXES /CURRENTUSER' 300) -eq 0) 'v0.6.1 installs'
$null = Run $game '--headless --quit-after 300 --log-file old.log -- --quickplay' 300
$save = Get-ChildItem $data -Recurse -Filter offline_save.json
Check (@($save).Count -eq 1) "v0.6.1 wrote a save"
$hero = [regex]::Match((Get-Content $save.FullName -Raw), '"hero_id"\s*:\s*"([^"]+)"').Groups[1].Value
Check ($hero -ne '') "the save has a hero ($hero)"

$setup = (Resolve-Path "build\release\Star-Wars-Wild-Space-v$Version-Setup.exe").Path
Check ((Run $setup '/VERYSILENT /SUPPRESSMSGBOXES /CURRENTUSER' 600) -eq 0) "v$Version installs over it"
Check ((Get-Item $game).VersionInfo.FileVersion -like "$Version*") "the installed game is v$Version"
Check (Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Star Wars Wild Space\Star Wars*.lnk") 'it is in the start menu'

$null = Run $game "--headless --quit-after 1500 --log-file `"$PWD\new.log`" -- --quickplay" 600
$null = Log new.log 'the game'
Check (@(Get-ChildItem $data -Recurse -Filter offline_save.json).Count -eq 1) 'the update uses the same save folder'
Check ((Get-Content $save.FullName -Raw).Contains($hero)) 'the hero from v0.6.1 is still there'

# No --headless: the server is a window, as for players
$server = Start-Process "build\release\Star-Wars-Wild-Space-v$Version-Server.exe" "--log-file `"$PWD\server.log`"" -PassThru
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

Check ((Run "$app\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES' 300) -eq 0) 'it uninstalls'
Start-Sleep 5
Check (-not (Test-Path $game)) 'the game is gone'
Check (Test-Path $save.FullName) 'the save stays'
