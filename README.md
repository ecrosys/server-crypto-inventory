# TLS chain check: P-256 CA keys

**Languages:** English | [Español](README.es.md)

**What changes?** On **March 15, 2027**, Chrome and Edge plan to stop trusting public HTTPS chains that rely on a CA (root, intermediate, or cross-signed CA) whose **own public key** is ECDSA P-256 (`secp256r1` / `prime256v1`). A P-256 **server/leaf** key alone is not the trigger; an RSA leaf can still be affected. This is not the separate TLS certificate lifetime or client-auth EKU change. [Chrome Root Program notice](https://groups.google.com/a/ccadb.org/g/public/c/E4M_IG6VT_o) · [Microsoft Edge announcement](https://blogs.windows.com/msedgedev/2026/12/04/post-quantum-certificate-changes-coming-to-microsoft-edge/)

## 1. Check what the service presents

From a trusted Bash machine with OpenSSL 3.x (Linux or WSL on Windows), run against one authorized endpoint at a time. Replace the example DNS name and optional address/port. The second form connects directly to a backend while preserving the original TLS hostname (SNI).

```bash
bash check-chain.sh www.example.com
bash check-chain.sh www.example.com 192.0.2.10:8443
```

**FLAG** means a P-256 CA was presented, not necessarily used by the browser. **NO MATCH** is not a pass: the server usually omits its root, and browsers can build an alternate path. A failure is **unknown**. Open the actual URL in Chrome/Edge and inspect the leaf, all intermediate CAs and the root in the certificate viewer. Use the CA certificate's **public-key curve**, not its signature algorithm. Check separate endpoints for each DNS name, TLS termination point and alternative certificate configuration in use.

## 2. Find the configured certificate if needed

- **Linux (NGINX/Apache):** identify the active vhost's `ssl_certificate` or `SSLCertificateFile`. Inspect a public PEM certificate, not a key: `openssl x509 -in cert.pem -noout -subject -issuer -dates -fingerprint -sha256`. This reads the first certificate only; use step 1 for the presented list.
- **Windows Server (IIS / HTTP.sys):** run `netsh http show sslcert`; match the **Certificate Hash** and **Certificate Store Name** in `certlm.msc`. If the binding uses Centralized Certificate Store or TLS terminates outside HTTP.sys, start with step 1.
- **FortiGate:** inspect the GUI's HTTPS port and the VPN's actual port separately. Use the commands below to find configured names, in global context for admin HTTPS and the relevant VDOM for VPN where applicable. The VPN command is only for releases/configurations exposing this settings path; SSL-VPN tunnel mode was removed in FortiOS 7.6.3. IPsec/IKE is not HTTPS and is outside this check.
- **CDN, load balancer, reverse proxy, or Kubernetes ingress:** check the public hostname first. Check the origin separately only if it terminates TLS and you have access. The two may serve different chains.

```text
show full-configuration system global | grep admin-server-cert
show full-configuration vpn ssl settings | grep servercert
```

**If confirmed:** ask the CA or managed TLS provider for a chain without P-256 CA keys, then retest what is actually served after renewal. For private PKI or FortiClient, check the actual client's trust policy separately. Do not upload private keys, PFX files or raw firewall configurations.

**Validation:** OpenSSL 3.5.9 loopback tests flagged an RSA leaf with a P-256 CA, did not flag a P-256 leaf with a P-384 CA, and reported a closed port as unknown. Windows and FortiOS commands were checked against vendor documentation, not run on live devices.

[OpenSSL s_client](https://docs.openssl.org/3.5/man1/openssl-s_client/) · [OpenSSL x509](https://docs.openssl.org/3.5/man1/openssl-x509/) · [Microsoft netsh](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-http) · [Fortinet admin HTTPS](https://docs.fortinet.com/document/fortigate/7.4.9/administration-guide/825073) · [Fortinet SSL VPN](https://docs.fortinet.com/document/fortigate/7.4.6/cli-reference/114404382/config-vpn-ssl-settings) · [FortiOS 7.6.3](https://docs.fortinet.com/document/fortigate/7.6.3/fortios-release-notes/173430/ssl-vpn-tunnel-mode-no-longer-supported)
