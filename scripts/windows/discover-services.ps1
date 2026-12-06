# Local snapshot only: no connections or configuration changes.
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
foreach ($command in 'Get-NetTCPConnection', 'Get-NetUDPEndpoint', 'Get-CimInstance') {
    if (-not (Get-Command -Name $command -ErrorAction SilentlyContinue)) {
        throw "Required Windows command not found: $command"
    }
}

$serviceByPid = @{}
try {
    foreach ($service in Get-CimInstance -ClassName Win32_Service -Filter "State='Running'") {
        $ownerId = [int]$service.ProcessId
        if ($ownerId -gt 0) {
            $serviceByPid[$ownerId] = @($serviceByPid[$ownerId] | Where-Object { $_ }) + $service.Name
        }
    }
} catch {
    Write-Warning 'Service mapping unavailable; process names may still be shown.'
}

function New-LocalEndpoint {
    param($Endpoint, [string]$Protocol)

    $ownerId = [int]$Endpoint.OwningProcess
    $process = Get-Process -Id $ownerId -ErrorAction SilentlyContinue
    $processName = 'Unidentified'
    if ($process) { $processName = $process.ProcessName }
    $serviceName = 'Unidentified'
    if ($serviceByPid.ContainsKey($ownerId)) {
        $serviceName = $serviceByPid[$ownerId] -join ', '
    }
    [PSCustomObject]@{
        Computer = $env:COMPUTERNAME
        Protocol = $Protocol
        Address  = $Endpoint.LocalAddress
        Port     = $Endpoint.LocalPort
        PID      = $ownerId
        Process  = $processName
        Services = $serviceName
    }
}

$rows = @(
    Get-NetTCPConnection | Where-Object { $_.State -eq 'Listen' } |
        ForEach-Object { New-LocalEndpoint -Endpoint $_ -Protocol 'TCP' }
    Get-NetUDPEndpoint |
        ForEach-Object { New-LocalEndpoint -Endpoint $_ -Protocol 'UDP' }
)
$rows | Sort-Object Protocol, Port, Address
