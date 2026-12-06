# Inventario criptográfico por servicio

[Inicio](../README.es.md) · [English](service-inventory.md) | **Español**

Usa esta guía en **un sistema autorizado a la vez**. No escanea subredes ni modifica servicios. La [plantilla CSV](inventory-template.csv) es opcional.

## 1. Identifica qué corre en el servidor

Ejecuta desde la raíz del repositorio en el sistema correspondiente.

**Linux** (Bash y `ss` de iproute2; systemd opcional):

```bash
bash scripts/linux/discover-services.sh
```

**Windows** (Windows PowerShell nativo, con NetTCPIP y CIM; sin WSL):

```powershell
.\scripts\windows\discover-services.ps1
```

Los scripts muestran los puertos TCP en escucha y los endpoints UDP, con su proceso o servicio cuando es visible. Un puerto no confirma el protocolo. Los procesos compartidos y HTTP.sys pueden ocultar el propietario. Sin permisos de administrador la salida puede ser parcial. Si hay contenedores, proxies o balanceadores, anota dónde termina la conexión. Confirma la versión en el servicio activo o su paquete, no por el número de puerto ni por el binario del cliente. Respeta la política de ejecución local.

## 2. Revisa solo los servicios que uses

Registra por separado **autenticación** (certificado, clave SSH o clave compartida), **intercambio de claves** y **cifrado del tráfico**. Usa una fila por servicio y punto de acceso; distingue **Configurado**, **Observado** y **No verificado**. Usa solo certificados públicos. No recopiles claves, credenciales ni configuraciones completas.

### HTTPS: Linux y Windows

- **Configurado:** ubica el enlace activo en NGINX, Apache, IIS/HTTP.sys o Tomcat con la [guía HTTPS](https-p256.es.md). Identifica el certificado público y su emisor.
- **Observado:** comprueba el nombre y puerto reales. Ejemplo desde Linux, con OpenSSL 3.x:

```bash
openssl s_client -connect www.example.com:443 -servername www.example.com -brief </dev/null
```

Anota versión TLS, cifrado y clave temporal o grupo **solo si se muestran**. El certificado ni la suite TLS 1.3 identifican por sí solos el intercambio. Si TLS termina en el frontal público, prueba ese frontal. [OpenSSL](https://docs.openssl.org/3.5/man1/openssl-s_client/)

### SSH: Linux y Windows con OpenSSH

- **Configurado:** en Linux, `sudo sshd -T | grep -E '^(hostkey|hostcertificate|hostkeyalgorithms|kexalgorithms|ciphers) '`. En Windows, verifica la instalación activa de OpenSSH Server y su `sshd_config` (normalmente `%ProgramData%\ssh\sshd_config`). No copies claves privadas.
- **Observado:** en un inicio de sesión normal autorizado y con clave de host ya confiable, usa `ssh -v usuario@ssh.example.com`. Busca `kex: algorithm`, `kex: host key algorithm` y el cifrado de cada dirección. No desactives la verificación de clave de host. [OpenSSH](https://man.openbsd.org/ssh) · [OpenSSH en Windows](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh-server-configuration)

### RDP: Windows

- **Configurado** (si está disponible el proveedor WMI del servicio RDP):

```powershell
Get-CimInstance -Namespace 'root/cimv2/TerminalServices' -ClassName Win32_TSGeneralSetting |
    Select-Object TerminalName, SecurityLayer, UserAuthenticationRequired, SSLCertificateSHA1Hash
```

- **Observado:** usa una conexión RDP autorizada y la evidencia disponible. Verifica el certificado si el cliente lo muestra; si no puedes confirmar la versión TLS o el intercambio, déjalos sin verificar. No apuntes el script HTTPS al puerto de RDP. [Microsoft RDP](https://learn.microsoft.com/en-us/troubleshoot/windows-server/remote/remote-desktop-listener-certificate-configurations)

### WinRM: Windows

- **Configurado:** ejecuta `winrm enumerate winrm/config/listener` y `winrm get winrm/config/service/auth`. Anota transporte, puerto y huella si es HTTPS. La configuración de autenticación dice qué métodos se permiten, no cuál se usó.
- **Observado:** si es HTTPS, aplica el [chequeo TLS](https-p256.es.md) al puerto real. Eso no comprueba el método de autenticación de WinRM. Un listener HTTP no es un punto TLS; no deduzcas de ello que el contenido del mensaje viaja sin cifrar. [Microsoft WinRM](https://learn.microsoft.com/en-us/windows/win32/winrm/installation-and-configuration-for-windows-remote-management)

### OpenVPN: Linux

- **Configurado:** ejecuta `openvpn --version`. Con systemd, usa `systemctl list-units --type=service 'openvpn*'` y `systemctl show openvpn-server@server -p ExecStart -p WorkingDirectory`; reemplaza la unidad de ejemplo. En el archivo activo busca solo `cert` o `pkcs12`, `tls-version-min`, `tls-groups`, `tls-cipher` / `tls-ciphersuites` y `data-ciphers` / `data-ciphers-fallback`.
- **Observado:** para esa unidad, `sudo journalctl -u openvpn-server@server --since today --no-pager | grep -Ei 'Control Channel:|Data Channel:'`. Si escribe a un archivo, revisa ese registro. Usa una sesión autorizada existente; si no se muestra el grupo de intercambio, déjalo sin verificar. AES-GCM es el cifrado de los datos, no prueba de intercambio poscuántico. `openssl s_client` no habla OpenVPN. [Manual de OpenVPN](https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual/)

### FortiGate: IPsec y SSL-VPN

**IPsec:** en el VDOM correspondiente, para túneles basados en interfaz:

```text
show full-configuration vpn ipsec phase1-interface | grep 'edit \|set ike-version \|set proposal \|set dhgrp \|set authmethod \|set certificate \|set ppk \|set addke'
show full-configuration vpn ipsec phase2-interface | grep 'edit \|set phase1name \|set proposal \|set pfs \|set dhgrp \|set addke'
diagnose vpn ike gateway list name TUNNEL_NAME | grep proposal
```

Los dos primeros muestran la **configuración**; el último muestra la **propuesta de IKE observada** para un túnel activo, no la fase 2 negociada ni prueba de que se usó un intercambio adicional. Si la evidencia de sesión no lo muestra, anótalo como no verificado. Conserva los filtros: el diagnóstico completo puede mostrar claves de sesión. [Fase 1 de FortiOS](https://docs.fortinet.com/document/fortigate/7.2.11/cli-reference/305883427/config-vpn-ipsec-phase1-interface) · [Fase 2](https://docs.fortinet.com/document/fortigate/7.4.10/cli-reference/252893715/config-vpn-ipsec-phase2-interface)

**SSL-VPN:** si esa ruta de configuración existe en tu versión:

```text
show full-configuration vpn ssl settings | grep 'set servercert \|set ssl-min-proto-ver \|set ssl-max-proto-ver \|set ciphersuite \|set banned-cipher'
```

Esto indica el certificado y la política configurados. Desde un equipo autorizado para llegar al puerto TLS de la VPN, comprueba el certificado presentado con el nombre y puerto reales. No sustituye una prueba de sesión de FortiClient ni aplica a IPsec. [SSL-VPN en FortiOS](https://docs.fortinet.com/document/fortigate/7.4.11/cli-reference/114404382/config-vpn-ssl-settings)

## Qué hacer con el resultado

Empieza por probar el intercambio poscuántico en conexiones con datos que deban seguir siendo confidenciales durante años. Planifica aparte la migración de certificados y firmas críticas; comprueba compatibilidad en ambos extremos antes de cambiar nada. Si faltan datos, deja constancia en vez de asumir que el servicio está preparado. [Guía de migración de NIST](https://csrc.nist.gov/pubs/ir/8547/final)

**Validación:** descubrimiento Linux probado con sockets TCP y UDP locales. Sintaxis y manejo de resultados en PowerShell probados con comandos de Windows simulados, no en Windows Server. Los comandos por plataforma se contrastaron con las referencias, sin ejecutarlos en infraestructura real.
