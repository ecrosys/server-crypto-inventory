# Chequeo HTTPS: claves P-256 en CA

[Inicio](../README.es.md) · [English](https-p256.md) | **Español**

El **15 de marzo de 2027**, Chrome y Edge prevén dejar de confiar en cadenas HTTPS públicas que dependan de una CA raíz o intermedia con clave pública ECDSA P-256. **Una clave P-256 solo en el certificado del sitio no activa el bloqueo.** [Aviso de Chrome](https://groups.google.com/a/ccadb.org/g/public/c/E4M_IG6VT_o) · [Aviso de Edge](https://blogs.windows.com/msedgedev/2026/12/04/post-quantum-certificate-changes-coming-to-microsoft-edge/)

## 1. Desde otro equipo (Internet o LAN)

**Sin instalar nada:** abre la URL real en Chrome o Edge. En el visor de certificados, revisa la **clave pública** de las CA intermedias y la raíz, no el algoritmo de firma. P-256 puede aparecer como `secp256r1` o `prime256v1`. Si el visor no muestra la curva, usa un script o consulta a la CA.

**Linux** (Bash, OpenSSL 3.x y `timeout` de GNU):

```bash
bash check-chain.sh www.example.com
bash check-chain.sh www.example.com www.example.com:8443
```

**Windows** (PowerShell nativo, sin WSL ni OpenSSL). Diseñado para Windows PowerShell 5.1 o posterior; abajo se indica qué quedó probado. Si la política de ejecución bloquea el script, usa el navegador o consulta al administrador; no la desactives.

```powershell
.\check-chain.ps1 -DnsName www.example.com
.\check-chain.ps1 -DnsName www.example.com -Port 8443
```

Los scripts están en la raíz del repositorio ([Bash](../check-chain.sh) · [PowerShell](../check-chain.ps1)). Ejecútalos desde esa carpeta y solo contra servicios autorizados. Los scripts abren una conexión TLS, no hacen una petición HTTP. Linux lista lo que envió el servidor; PowerShell muestra la cadena que armó .NET, que puede diferir de la de Chrome o Edge. **FLAG/REVIEW** indica que se encontró una CA P-256; confirma la cadena del navegador. **INCONCLUSIVE** y **UNKNOWN** no son un visto bueno. El servidor normalmente no envía la raíz.

## 2. Desde el servidor

Si el puerto HTTPS solo es accesible localmente, conéctate a la IP donde escucha el servicio, pero conserva el **nombre real del sitio** para que entregue el certificado correcto. Sustituye los valores de ejemplo:

```bash
bash check-chain.sh www.example.com 127.0.0.1:8443
```

```powershell
.\check-chain.ps1 -DnsName www.example.com -ConnectTo 127.0.0.1 -Port 8443
```

Si no puedes conectarte al puerto, revisa el certificado configurado en ese sitio:

- **NGINX / Apache:** ubica `ssl_certificate` o `SSLCertificateFile` y el archivo de CA intermedias, si está configurado.
- **IIS / HTTP.sys:** ejecuta `netsh http show sslcert` y cruza el hash y el almacén del enlace en `certlm.msc`.
- **Tomcat:** revisa `SSLHostConfig` en el `server.xml` activo para identificar los archivos o el almacén Java y su alias.
- **FortiGate:** usa el navegador o el script desde un equipo autorizado que llegue al puerto HTTPS. Si solo tienes CLI, `show full-configuration vpn ssl settings | grep servercert` (donde aplique) identifica el certificado de SSL-VPN. Para HTTPS de administración usa `show full-configuration system global | grep admin-server-cert`. Muestran el nombre, no la cadena.

La configuración local no prueba qué recibe el visitante. Si un CDN o balanceador termina el TLS público, comprueba la URL pública. Si la cadena está afectada, pide una de reemplazo a la CA o al proveedor y vuelve a comprobar tras el cambio.

**Validación:** Bash/OpenSSL 3.5.9 y PowerShell 7.6.8 en Linux. Ambos detectaron una CA P-256 con certificado de sitio RSA, no marcaron un sitio P-256 con CA P-384 y reportaron un puerto cerrado como desconocido. Windows PowerShell 5.1 no se probó en Windows.
