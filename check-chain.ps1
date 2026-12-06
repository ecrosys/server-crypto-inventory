# Inspect the certificate path built by .NET for one HTTPS endpoint.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string]$DnsName,

    [ValidateNotNullOrEmpty()]
    [string]$ConnectTo = $DnsName,

    [ValidateRange(1, 65535)]
    [int]$Port = 443
)

$ErrorActionPreference = 'Stop'
$result = @{ Seen = $false; Flag = $false; Lines = @(); Policy = $null }
$tcp = $null
$tls = $null

$inspect = [System.Net.Security.RemoteCertificateValidationCallback]{
    param($sender, $certificate, $chain, $policyErrors)

    $result.Policy = $policyErrors
    if ($null -ne $certificate -and $null -ne $chain) {
        foreach ($element in $chain.ChainElements) {
            $cert = $element.Certificate
            $label = 'Leaf'
            if ($result.Lines.Count -gt 0) {
                $label = 'Issuer in .NET path'
                $constraints = $cert.Extensions['2.5.29.19']
                if ($constraints -and $constraints.CertificateAuthority -and
                    $cert.PublicKey.Oid.Value -eq '1.2.840.10045.2.1') {
                    # DER encoding of the named-curve OID for prime256v1.
                    $parameters = [BitConverter]::ToString($cert.PublicKey.EncodedParameters.RawData)
                    if ($parameters -eq '06-08-2A-86-48-CE-3D-03-01-07') {
                        $label = 'P-256 CA'
                        $result.Flag = $true
                    }
                }
            }
            $result.Lines += '[{0}] {1}' -f $label, $cert.Subject
        }
        $result.Seen = $result.Lines.Count -gt 0
    }
    # Stop after inspection. Do not accept the certificate or send an HTTP request.
    return $false
}

try {
    $tcp = [System.Net.Sockets.TcpClient]::new()
    $connect = $tcp.ConnectAsync($ConnectTo, $Port)
    if (-not $connect.Wait(8000)) { throw 'TCP connection timed out.' }
    $stream = $tcp.GetStream()
    $stream.ReadTimeout = 8000
    $stream.WriteTimeout = 8000
    $tls = [System.Net.Security.SslStream]::new($stream, $false, $inspect)
    $tls.AuthenticateAsClient($DnsName)
} catch {
    if (-not $result.Seen) {
        [Console]::Error.WriteLine('UNKNOWN: {0}', $_.Exception.GetBaseException().Message)
        exit 2
    }
} finally {
    if ($null -ne $tls) { $tls.Dispose() }
    if ($null -ne $tcp) { $tcp.Dispose() }
}

$result.Lines
'Local trust check: {0}' -f $result.Policy
if ($result.Flag) {
    'REVIEW: P-256 CA in the .NET path. Confirm in Chrome or Edge.'
} else {
    'INCONCLUSIVE: no P-256 CA found in the .NET path. This is not a browser pass.'
}
