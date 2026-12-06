# Diagnóstico de cadena TLS: claves P-256 en CA

**Idiomas:** [English](README.md) | Español

**¿Qué cambia?** El **15 de marzo de 2027**, Chrome y Edge prevén dejar de confiar en cadenas HTTPS públicas que dependan de una CA (raíz, intermedia o de firma cruzada) cuya **propia clave pública** sea ECDSA P-256 (`secp256r1` / `prime256v1`). Una clave P-256 en el **certificado del servidor** no activa por sí sola el bloqueo; un certificado RSA sí puede quedar afectado. No confundir con los cambios de vigencia de certificados o de EKU de autenticación de cliente. [Aviso de Chrome Root Program](https://groups.google.com/a/ccadb.org/g/public/c/E4M_IG6VT_o) · [Anuncio de Microsoft Edge](https://blogs.windows.com/msedgedev/2026/12/04/post-quantum-certificate-changes-coming-to-microsoft-edge/)

## 1. Revisa qué presenta el servicio

Desde un equipo de confianza con Bash y OpenSSL 3.x (Linux o WSL en Windows), prueba un servicio autorizado a la vez. Reemplaza el dominio y la dirección/puerto de ejemplo. La segunda forma conecta directamente al backend conservando el nombre TLS original (SNI).

```bash
bash check-chain.sh www.example.com
bash check-chain.sh www.example.com 192.0.2.10:8443
```

**FLAG** indica que el servicio presentó una CA P-256, no que el navegador necesariamente la usó. **NO MATCH** no significa que esté a salvo: el servidor normalmente no envía la raíz y el navegador puede armar otra cadena. Un fallo deja el estado **desconocido**. Abre la URL real en Chrome/Edge y revisa en el visor el certificado del servidor, todas las CA intermedias y la raíz. Mira la **curva de la clave pública** de cada CA, no el algoritmo de firma. Repite por nombre DNS, punto de terminación TLS y configuración de certificado alternativo que uses.

## 2. Ubica el certificado configurado si hace falta

- **Linux (NGINX/Apache):** identifica `ssl_certificate` o `SSLCertificateFile` en el sitio virtual activo. Inspecciona el PEM público, no la clave: `openssl x509 -in cert.pem -noout -subject -issuer -dates -fingerprint -sha256`. Esto lee solo el primer certificado; para ver la lista presentada usa el paso 1.
- **Windows Server (IIS / HTTP.sys):** ejecuta `netsh http show sslcert`; cruza **Certificate Hash** y **Certificate Store Name** en `certlm.msc`. Si usa Centralized Certificate Store o TLS termina fuera de HTTP.sys, empieza por el paso 1.
- **FortiGate:** verifica por separado el puerto HTTPS de administración y el puerto real de la VPN. Usa estos comandos para identificar los nombres configurados, en contexto global para administración y en el VDOM correspondiente para VPN cuando aplique. El comando de VPN solo sirve donde esa ruta exista; FortiOS 7.6.3 retiró el modo túnel de SSL-VPN. IPsec/IKE no es HTTPS y queda fuera de esta prueba.
- **CDN, balanceador, proxy inverso o ingress de Kubernetes:** revisa primero el nombre público. Comprueba el origen por separado solo si termina TLS y tienes acceso. Pueden presentar cadenas distintas.

```text
show full-configuration system global | grep admin-server-cert
show full-configuration vpn ssl settings | grep servercert
```

**Si se confirma:** pide a la CA o al proveedor que gestiona TLS una cadena sin claves P-256 en las CA y vuelve a revisar qué se presenta tras renovar. Para PKI privada o FortiClient, verifica por separado la política de confianza del cliente real. No subas claves privadas, archivos PFX ni configuraciones completas del firewall.

**Validación:** en laboratorio con OpenSSL 3.5.9, se detectó una CA P-256 con certificado de servidor RSA, no se marcó como afectado un servidor P-256 con CA P-384 y un puerto cerrado dio estado desconocido. Los comandos de Windows y FortiOS se contrastaron con la documentación de sus fabricantes, sin ejecutarlos en equipos reales.

[OpenSSL s_client](https://docs.openssl.org/3.5/man1/openssl-s_client/) · [OpenSSL x509](https://docs.openssl.org/3.5/man1/openssl-x509/) · [Microsoft netsh](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-http) · [Fortinet admin HTTPS](https://docs.fortinet.com/document/fortigate/7.4.9/administration-guide/825073) · [Fortinet SSL VPN](https://docs.fortinet.com/document/fortigate/7.4.6/cli-reference/114404382/config-vpn-ssl-settings) · [FortiOS 7.6.3](https://docs.fortinet.com/document/fortigate/7.6.3/fortios-release-notes/173430/ssl-vpn-tunnel-mode-no-longer-supported)
