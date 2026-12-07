$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$evidence = Join-Path $root 'evidence'
$log = Join-Path $evidence 'cluster-verification.log'
New-Item -ItemType Directory -Force -Path $evidence | Out-Null

$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add('Kubeflow Pipelines local verification')
$lines.Add('Timestamp: ' + (Get-Date -Format o))
$lines.Add('Context: practice3')
$lines.Add('')

foreach ($section in @(
    @{ Title = 'All pods in all namespaces'; Args = @('get', 'pods', '-A', '-o', 'wide') },
    @{ Title = 'Running pods'; Args = @('get', 'pods', '-A', '--field-selector=status.phase=Running', '-o', 'wide') },
    @{ Title = 'Container names, images, and readiness'; Args = @('get', 'pods', '-A', '-o', 'custom-columns=NAMESPACE:.metadata.namespace,POD:.metadata.name,PHASE:.status.phase,CONTAINERS:.spec.containers[*].name,IMAGES:.spec.containers[*].image,READY:.status.containerStatuses[*].ready') },
    @{ Title = 'Kubeflow deployments'; Args = @('--namespace', 'kubeflow', 'get', 'deployments', '-o', 'wide') }
)) {
    $lines.Add('=== ' + $section.Title + ' ===')
    $output = & kubectl --context practice3 @($section.Args) 2>&1
    if ($LASTEXITCODE -ne 0) { throw ('kubectl failed while collecting: ' + $section.Title) }
    foreach ($line in $output) { $lines.Add([string]$line) }
    $lines.Add('')
}

$lines.Add('=== Running containers ===')
$pods = kubectl --context practice3 get pods -A -o json | ConvertFrom-Json
foreach ($pod in $pods.items) {
    foreach ($container in $pod.status.containerStatuses) {
        if ($container.state.running) {
            $lines.Add(('{0}/{1} container={2} image={3} startedAt={4}' -f $pod.metadata.namespace, $pod.metadata.name, $container.name, $container.image, $container.state.running.startedAt))
        }
    }
    foreach ($container in $pod.status.initContainerStatuses) {
        if ($container.state.running) {
            $lines.Add(('{0}/{1} initContainer={2} image={3} startedAt={4}' -f $pod.metadata.namespace, $pod.metadata.name, $container.name, $container.image, $container.state.running.startedAt))
        }
    }
}
$lines.Add('')

Set-Content -LiteralPath $log -Value $lines -Encoding UTF8
Write-Output ('Saved kubectl verification: ' + $log)
