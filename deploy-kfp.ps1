$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$evidence = Join-Path $root 'evidence'
$log = Join-Path $evidence 'kfp-deploy.log'
$repo = Join-Path $root 'work/kfp-2.18.3'
New-Item -ItemType Directory -Force -Path $evidence | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $root 'work') | Out-Null
Set-Content -LiteralPath $log -Value ('KFP deployment started: ' + (Get-Date -Format o)) -Encoding UTF8

function Invoke-Kubectl {
    param([string[]]$Arguments)
    & kubectl @Arguments 2>&1 | Tee-Object -FilePath $log -Append
    if ($LASTEXITCODE -ne 0) {
        throw ('kubectl failed: ' + ($Arguments -join ' '))
    }
}

$clusterStatus = minikube status -p practice3 2>&1 | Out-String
if ($LASTEXITCODE -ne 0 -or $clusterStatus -notmatch 'Running') {
    minikube start -p practice3 --driver=docker --memory=6144 --cpus=8 --disk-size=80g --kubernetes-version=v1.36.0 2>&1 | Tee-Object -FilePath $log -Append
    if ($LASTEXITCODE -ne 0) { throw 'Could not start the practice3 Minikube profile.' }
}

if (-not (Test-Path -LiteralPath (Join-Path $repo 'manifests/kustomize/env/dev/kustomization.yaml'))) {
    git clone --depth 1 --branch 2.18.3 https://github.com/kubeflow/pipelines.git $repo 2>&1 | Tee-Object -FilePath $log -Append
    if ($LASTEXITCODE -ne 0) { throw 'Could not fetch the official KFP 2.18.3 manifests.' }
}

$devManifest = Join-Path $repo 'manifests/kustomize/env/dev/kustomization.yaml'
$content = Get-Content -LiteralPath $devManifest -Raw -Encoding UTF8
$content = [regex]::Replace($content, '(?m)^- \.\./gcp/inverse-proxy\r?\n', '')
$content = [regex]::Replace($content, '(?m)^\s*newTag:\s*master\s*$', '  newTag: 2.18.3')
Set-Content -LiteralPath $devManifest -Value $content -Encoding UTF8

$apiServerPatch = Join-Path $repo 'manifests/kustomize/env/dev/api-server-patch.yaml'
$apiContent = Get-Content -LiteralPath $apiServerPatch -Raw -Encoding UTF8
$apiContent = [regex]::Replace($apiContent, '(?m)^(\s*value:\s*ghcr\.io/kubeflow/kfp-(?:driver|launcher):)master\s*$', '${1}2.18.3')
Set-Content -LiteralPath $apiServerPatch -Value $apiContent -Encoding UTF8

Invoke-Kubectl @('--context', 'practice3', 'apply', '-k', (Join-Path $repo 'manifests/kustomize/cluster-scoped-resources'))
Invoke-Kubectl @('--context', 'practice3', 'wait', '--for=condition=established', '--timeout=180s', 'crd/applications.app.k8s.io')
Invoke-Kubectl @('--context', 'practice3', 'apply', '-k', (Join-Path $repo 'manifests/kustomize/env/dev'))

# Keep the local KFP namespace under the cluster's normal Pod Security policy.
# The public inverse proxy is optional; local access uses kubectl port-forward.
Invoke-Kubectl @('--context', 'practice3', '-n', 'kubeflow', 'delete', 'deployment/proxy-agent', 'role/proxy-agent-runner', 'rolebinding/proxy-agent-runner', 'serviceaccount/proxy-agent-runner', 'configmap/inverse-proxy-config', '--ignore-not-found')
Invoke-Kubectl @('--context', 'practice3', 'wait', '--for=condition=Available', '--all', 'deployments', '-n', 'kubeflow', '--timeout=1200s')
Invoke-Kubectl @('--context', 'practice3', '-n', 'kubeflow', 'get', 'pods', '-o', 'wide')
Write-Output 'Kubeflow Pipelines 2.18.3 is ready in context practice3.'
