# Icarus demo workspace setup (Windows 10/11, PowerShell)
# Run from the icarus_demo folder:  powershell -ExecutionPolicy Bypass -File setup\setup_windows.ps1
# Installs: Webots (simulator), FFmpeg (video), Python 3.12, Git, and the Python packages used by the scripts.

$ErrorActionPreference = "Continue"

function Install-IfMissing($cmd, $wingetId) {
    if (Get-Command $cmd -ErrorAction SilentlyContinue) {
        Write-Host "[ok] $cmd already installed"
    } else {
        Write-Host "[install] $wingetId"
        winget install --id $wingetId -e --accept-source-agreements --accept-package-agreements
    }
}

Install-IfMissing "python" "Python.Python.3.12"
Install-IfMissing "ffmpeg" "Gyan.FFmpeg"
Install-IfMissing "git"    "Git.Git"

# Webots has no CLI on PATH by default, so check the install folder.
if ((Test-Path "C:\Program Files\Webots") -or (Test-Path "$env:LOCALAPPDATA\Programs\Webots")) {
    Write-Host "[ok] Webots already installed"
} else {
    Write-Host "[install] Cyberbotics.Webots"
    winget install --id Cyberbotics.Webots -e --accept-source-agreements --accept-package-agreements
}

# Pull the team code into code\Drone inside this workspace (skipped if already there)
$repoDir = Join-Path (Get-Location) "code\Drone"
if (Test-Path (Join-Path $repoDir ".git")) {
    Write-Host "[ok] repo already cloned; pulling latest"
    git -C $repoDir pull
} else {
    New-Item -ItemType Directory -Force -Path (Join-Path (Get-Location) "code") | Out-Null
    git clone https://github.com/tcoleman36-btye/Drone $repoDir
}

Write-Host "[pip] installing Python packages"
python -m pip install --upgrade pip
python -m pip install numpy pandas matplotlib opencv-contrib-python pillow

Write-Host ""
Write-Host "Done. Close and reopen PowerShell so PATH updates apply, then:"
Write-Host "  1. Copy your Webots project (worlds, controllers incl. drone_test2, which is not in the GitHub repo) into this folder"
Write-Host "  2. Read docs\goals_checklist.md"
Write-Host "  3. After running trials:  python scripts\analyze_trials.py logs\trials.csv"
