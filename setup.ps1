$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$pythonExe = Join-Path $root '.venv/Scripts/python.exe'

if (-not (Test-Path -LiteralPath $pythonExe)) {
    $candidates = @()
    if ($env:USERPROFILE) {
        $candidates += Join-Path $env:USERPROFILE '.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe'
    }
    $pythonCommand = Get-Command python.exe -ErrorAction SilentlyContinue
    if ($pythonCommand -and $pythonCommand.Source -notlike '*WindowsApps*') {
        $candidates += $pythonCommand.Source
    }

    $created = $false
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) {
            & $candidate -m venv (Join-Path $root '.venv')
            if ($LASTEXITCODE -eq 0) {
                $created = $true
                break
            }
        }
    }
    if (-not $created) {
        $pyLauncher = Get-Command py.exe -ErrorAction SilentlyContinue
        if ($pyLauncher) {
            & $pyLauncher.Source -3 -m venv (Join-Path $root '.venv')
            $created = ($LASTEXITCODE -eq 0)
        }
    }
    if (-not $created) {
        throw 'Python 3.12 or later was not found. Install Python 3.12+ and rerun this script.'
    }
}

& $pythonExe -m pip install --upgrade pip
if ($LASTEXITCODE -ne 0) { throw 'Could not upgrade pip.' }
& $pythonExe -m pip install -r (Join-Path $root 'mlops/requirements.txt')
if ($LASTEXITCODE -ne 0) { throw 'Could not install KFP SDK requirements.' }
& $pythonExe (Join-Path $root 'mlops/pipeline.py') --compile (Join-Path $root 'mlops/iris-pipeline.yaml')
if ($LASTEXITCODE -ne 0) { throw 'Could not compile pipeline YAML.' }
