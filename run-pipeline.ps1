$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$python = Join-Path $root '.venv/Scripts/python.exe'
$kubectl = (Get-Command kubectl.exe -ErrorAction Stop).Source
$evidence = Join-Path $root 'evidence'
New-Item -ItemType Directory -Force -Path $evidence | Out-Null

if (-not (Test-Path -LiteralPath $python)) {
    throw 'Python environment is missing. Run .\setup.ps1 first.'
}

$forward = $null
try {
    $forward = Start-Process -FilePath $kubectl -ArgumentList @('--context', 'practice3', '--namespace', 'kubeflow', 'port-forward', 'service/ml-pipeline-ui', '3000:80') -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $evidence 'port-forward.stdout.log') -RedirectStandardError (Join-Path $evidence 'port-forward.stderr.log')

    $connected = $false
    for ($i = 0; $i -lt 45; $i++) {
        if ($forward.HasExited) {
            throw 'kubectl port-forward exited; inspect evidence/port-forward.stderr.log.'
        }
        $tcp = [System.Net.Sockets.TcpClient]::new()
        try {
            $tcp.Connect('127.0.0.1', 3000)
            $connected = $true
            break
        } catch {
            Start-Sleep -Seconds 1
        } finally {
            $tcp.Dispose()
        }
    }
    if (-not $connected) {
        throw 'KFP port-forward did not become ready on port 3000.'
    }

    Push-Location (Join-Path $root 'mlops')
    try {
        & $python -W 'ignore:This client only works with Kubeflow Pipeline:FutureWarning' 'submit_pipeline.py' --endpoint 'http://127.0.0.1:3000' 2>&1 | Tee-Object -FilePath (Join-Path $evidence 'pipeline-run.log')
        if ($LASTEXITCODE -ne 0) {
            throw "Pipeline submission or execution failed with exit code $LASTEXITCODE."
        }
    } finally {
        Pop-Location
    }
} finally {
    if ($forward -and -not $forward.HasExited) {
        Stop-Process -Id $forward.Id -Force -ErrorAction SilentlyContinue
    }
}
