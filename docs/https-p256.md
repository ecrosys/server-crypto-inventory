# HTTPS check: P-256 CA keys

[Home](../README.md) · **English** | [Español](https-p256.es.md)

On **March 15, 2027**, Chrome and Edge plan to stop trusting public HTTPS chains that rely on a root or intermediate CA with an ECDSA P-256 public key. **A P-256 key on the website certificate alone is not the trigger.** [Chrome notice](https://groups.google.com/a/ccadb.org/g/public/c/E4M_IG6VT_o) · [Edge notice](https://blogs.windows.com/msedgedev/2026/12/04/post-quantum-certificate-changes-coming-to-microsoft-edge/)

## 1. From another computer (Internet or LAN)

**No installation:** Open the actual URL in Chrome or Edge. In the certificate viewer, check the **public key** of the intermediate CAs and root, not the signature algorithm. P-256 may appear as `secp256r1` or `prime256v1`. If the viewer does not show the curve, use a script or ask the CA.

**Linux** (Bash, OpenSSL 3.x and GNU `timeout`):

```bash
bash check-chain.sh www.example.com
bash check-chain.sh www.example.com www.example.com:8443
```

**Windows** (native PowerShell; no WSL or OpenSSL). Designed for Windows PowerShell 5.1 or later; see testing note below. If your execution policy blocks the script, use the browser or ask your administrator. Do not bypass the policy.

```powershell
.\check-chain.ps1 -DnsName www.example.com
.\check-chain.ps1 -DnsName www.example.com -Port 8443
```

Both scripts are in the repository root ([Bash](../check-chain.sh) · [PowerShell](../check-chain.ps1)). Run from that directory, on endpoints you are authorized to check. The scripts make a TLS connection, not an HTTP request. Linux lists what the server sent; PowerShell shows the path .NET built, which may differ from Chrome or Edge. **FLAG/REVIEW** means a P-256 CA was found; confirm the browser's path. **INCONCLUSIVE** or **UNKNOWN** is not a pass. Servers usually omit the root.

## 2. From the server

If the HTTPS port is reachable only locally, connect to the listening IP but keep the **real site name** so the server presents the right certificate. Replace these examples with your values:

```bash
bash check-chain.sh www.example.com 127.0.0.1:8443
```

```powershell
.\check-chain.ps1 -DnsName www.example.com -ConnectTo 127.0.0.1 -Port 8443
```

If you cannot connect to the port, inspect the active site's certificate configuration:

- **NGINX / Apache:** find `ssl_certificate` or `SSLCertificateFile` and the intermediate CA bundle, if configured.
- **IIS / HTTP.sys:** run `netsh http show sslcert` and match the binding's hash and store in `certlm.msc`.
- **Tomcat:** check `SSLHostConfig` in the active `server.xml`; identify the certificate files or the Java keystore and alias.
- **FortiGate:** use the browser or script from an authorized computer that can reach its HTTPS port. If only the CLI is available, `show full-configuration vpn ssl settings | grep servercert` (where supported) identifies the configured SSL-VPN certificate. For admin HTTPS use `show full-configuration system global | grep admin-server-cert`. These show names, not chains.

Local configuration is not proof of what visitors receive. If a CDN or load balancer terminates public HTTPS, check the public URL. If affected, ask the CA/provider for a replacement chain and retest after deployment.

**Tested:** Bash/OpenSSL 3.5.9 and PowerShell 7.6.8 on Linux: both detected a P-256 CA behind an RSA leaf, did not flag a P-256 leaf with a P-384 CA, and reported a closed port as unknown. Windows PowerShell 5.1 was not tested on Windows.
