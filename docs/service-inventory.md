# Server cryptography inventory by service

[Home](../README.md) · **English** | [Español](service-inventory.es.md)

Use this checklist on **one authorized system at a time**. It does not scan subnets or change services. The [CSV template](inventory-template.csv) is optional.

## 1. Discover services locally

Run from the repository root on the corresponding operating system.

**Linux** (Bash and `ss` from iproute2; systemd is optional):

```bash
bash scripts/linux/discover-services.sh
```

**Windows** (native Windows PowerShell with NetTCPIP and CIM; no WSL):

```powershell
.\scripts\windows\discover-services.ps1
```

These are local snapshots, not network scans. They list TCP listeners and UDP endpoints, with process or service owners when available. A port does not establish what protocol is running. Shared processes and HTTP.sys can obscure the owner. Unprivileged output may be incomplete. For containers, proxies and load balancers, record where the traffic actually terminates. Look up versions from the active service or its package; do not guess from the port or a client binary. Follow local execution policies.

## 2. Record cryptography for each service you use

Record the **authentication** (e.g. certificate, SSH host key or PSK), **key exchange**, and **traffic cipher** separately. In the CSV, keep one row per service and endpoint; distinguish **Configured**, **Observed** and **Not verified**. Use public certificates only; do not collect keys, credentials or complete configurations.

### HTTPS: Linux and Windows

- **Configured:** find the active binding in NGINX, Apache, IIS/HTTP.sys or Tomcat using the [HTTPS guide](https-p256.md). Identify the public certificate and its issuer.
- **Observed:** test the actual HTTPS name and port. For TLS version, cipher and key exchange, use a TLS client's handshake details. For example, on Linux with OpenSSL 3.x:

```bash
openssl s_client -connect www.example.com:443 -servername www.example.com -brief </dev/null
```

Record the protocol, cipher and temporary key/group **only if displayed**. The certificate key or TLS 1.3 cipher suite does not identify the key exchange. Look at the public frontend if it terminates TLS. [OpenSSL](https://docs.openssl.org/3.5/man1/openssl-s_client/)

### SSH: Linux and Windows with OpenSSH

- **Configured:** on Linux, `sudo sshd -T | grep -E '^(hostkey|hostcertificate|hostkeyalgorithms|kexalgorithms|ciphers) '`. On Windows, use the running OpenSSH Server installation and its active `sshd_config` (normally `%ProgramData%\ssh\sshd_config`). Do not copy host private keys.
- **Observed:** on a normal authorized OpenSSH login with the host key already trusted, use `ssh -v usuario@ssh.example.com`; look for `kex: algorithm`, `kex: host key algorithm` and the cipher in each direction. Do not disable host-key verification; disconnect normally. [OpenSSH](https://man.openbsd.org/ssh) · [Windows OpenSSH](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh-server-configuration)

### RDP: Windows

- **Configured** (when the RDP listener/WMI provider is present):

```powershell
Get-CimInstance -Namespace 'root/cimv2/TerminalServices' -ClassName Win32_TSGeneralSetting |
    Select-Object TerminalName, SecurityLayer, UserAuthenticationRequired, SSLCertificateSHA1Hash
```

- **Observed:** use a normal authorized RDP connection and available session evidence. Verify the listener's certificate if the client exposes it; if you cannot confirm the TLS version or key exchange, leave it unverified. Do not send an HTTPS probe to the raw RDP port. [Microsoft RDP listener](https://learn.microsoft.com/en-us/troubleshoot/windows-server/remote/remote-desktop-listener-certificate-configurations)

### WinRM: Windows

- **Configured:** run `winrm enumerate winrm/config/listener` and `winrm get winrm/config/service/auth`. Record the transport, port, and, for HTTPS, the certificate thumbprint. Authentication settings list permitted methods, not the one actually used.
- **Observed:** for HTTPS, use the [HTTPS check](https-p256.md) with the actual port. That only observes TLS, not the WinRM authentication method. An HTTP listener is not a TLS endpoint; do not infer that its message payload is unencrypted from the listener alone. [Microsoft WinRM](https://learn.microsoft.com/en-us/windows/win32/winrm/installation-and-configuration-for-windows-remote-management)

### OpenVPN: Linux

- **Configured:** run `openvpn --version`. On systemd, use `systemctl list-units --type=service 'openvpn*'` and `systemctl show openvpn-server@server -p ExecStart -p WorkingDirectory`; replace the example unit. Read only the relevant settings in the actual configuration: `cert` or `pkcs12`, `tls-version-min`, `tls-groups`, `tls-cipher` / `tls-ciphersuites`, and `data-ciphers` / `data-ciphers-fallback`.
- **Observed:** on that unit, `sudo journalctl -u openvpn-server@server --since today --no-pager | grep -Ei 'Control Channel:|Data Channel:'`. If it logs to a file, consult that log instead. Use an existing authorized session; if the key-exchange group is not shown, leave it unverified. AES-GCM is a data cipher, not proof of post-quantum key exchange. `openssl s_client` does not speak OpenVPN. [OpenVPN manual](https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual/)

### FortiGate: IPsec and SSL-VPN

**IPsec:** in the relevant VDOM, for interface-based tunnels:

```text
show full-configuration vpn ipsec phase1-interface | grep 'edit \|set ike-version \|set proposal \|set dhgrp \|set authmethod \|set certificate \|set ppk \|set addke'
show full-configuration vpn ipsec phase2-interface | grep 'edit \|set phase1name \|set proposal \|set pfs \|set dhgrp \|set addke'
diagnose vpn ike gateway list name TUNNEL_NAME | grep proposal
```

The first two show **configured** settings; the last is **observed IKE** for an active tunnel, not the negotiated Phase 2 transform or proof that an additional key exchange ran. If those are not in trustworthy session evidence, mark them unverified. Use filtered output only; raw diagnostics may display session keys. [FortiOS Phase 1](https://docs.fortinet.com/document/fortigate/7.2.11/cli-reference/305883427/config-vpn-ipsec-phase1-interface) · [Phase 2](https://docs.fortinet.com/document/fortigate/7.4.10/cli-reference/252893715/config-vpn-ipsec-phase2-interface)

**SSL-VPN:** where that settings path exists, run:

```text
show full-configuration vpn ssl settings | grep 'set servercert \|set ssl-min-proto-ver \|set ssl-max-proto-ver \|set ciphersuite \|set banned-cipher'
```

This is the configured certificate name and policy. From a computer authorized to reach the VPN's TLS port, use its real DNS name and port to observe the presented certificate; this is not an IPsec or FortiClient session test. [FortiOS SSL-VPN](https://docs.fortinet.com/document/fortigate/7.4.11/cli-reference/114404382/config-vpn-ssl-settings)

## What to do with the results

Prioritize testing post-quantum key exchange for traffic that must stay confidential for years. Plan migration of important certificates and signatures separately; check interoperability at both ends before changing anything. If information is missing, record the gap rather than assuming a service is ready. [NIST migration guidance](https://csrc.nist.gov/pubs/ir/8547/final)

**Validation:** Linux discovery run with TCP and UDP loopback sockets; Windows script syntax and output handling checked with simulated Windows cmdlets, not on Windows Server. Platform-specific commands were checked against their references, not run on live infrastructure.
