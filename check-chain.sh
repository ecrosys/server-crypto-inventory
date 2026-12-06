#!/usr/bin/env bash
# Inspect only the certificate list sent by one TLS endpoint.
set -euo pipefail
if [[ $# -lt 1 || $# -gt 2 || -z ${1:-} ]]; then
  printf 'Usage: bash %s DNS_NAME [HOST:PORT]\n' "$0" >&2
  exit 2
fi
dns=$1
endpoint=${2:-"$dns:443"}
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

# Preserve handshake errors; the PEM list is not a browser-validated path.
for tool in openssl timeout; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    printf 'UNKNOWN: missing %s.\n' "$tool" >&2
    exit 2
  fi
done
if ! timeout 10s openssl s_client -connect "$endpoint" -servername "$dns" -showcerts \
    </dev/null >"$tmp/handshake" 2>"$tmp/errors"; then
  cat "$tmp/errors" >&2
  echo 'UNKNOWN: handshake failed; no conclusion.' >&2
  exit 2
fi
awk -v dir="$tmp" '
  /^-----BEGIN CERTIFICATE-----$/ { file = sprintf("%s/cert-%04d.pem", dir, ++n) }
  file != "" { print > file }
  /^-----END CERTIFICATE-----$/ && file != "" { close(file); file = "" }
' "$tmp/handshake"
shopt -s nullglob
certs=("$tmp"/cert-*.pem)
if (( ${#certs[@]} == 0 )); then
  echo 'UNKNOWN: no certificates received.' >&2
  exit 2
fi

flag=0
for i in "${!certs[@]}"; do
  pem=${certs[i]}
  printf '\n[%s] %s\n' "$((i+1))" "$( [[ $i == 0 ]] && echo Leaf || echo Presented-issuer-candidate )"
  openssl x509 -in "$pem" -noout -subject -issuer -dates -fingerprint -sha256
  constraints=$(openssl x509 -in "$pem" -noout -ext basicConstraints 2>/dev/null)
  key=$(openssl x509 -in "$pem" -noout -pubkey | openssl pkey -pubin -text_pub -noout)
  printf '%s\n' "$key" | awk '/Public-Key:|ASN1 OID:|NIST CURVE:/ {print}'
  if [[ $i != 0 && $constraints == *CA:TRUE* ]] &&
      grep -Eq 'ASN1 OID: (prime256v1|secp256r1)([[:space:]]|$)|NIST CURVE: P-256([[:space:]]|$)' <<<"$key"; then
    echo 'FLAG: presented CA certificate has a P-256 key.'
    flag=1
  fi
done

if (( flag )); then
  echo 'REVIEW: P-256 CA presented. Confirm the path Chrome/Edge builds.'
else
  echo 'INCONCLUSIVE: no P-256 CA presented. This is not a browser pass.'
fi
echo 'Check the browser-selected path, including the root usually not sent by the server.'
