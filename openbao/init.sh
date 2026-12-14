#!/bin/sh
# One-shot job: put the AES key into OpenBao and hand the API a read-only token.
set -eu
log() { echo "[init] $*"; }

log "running as uid $(id -u), BAO_ADDR=$BAO_ADDR"
log "waiting for OpenBao..."
i=0
until bao status >/dev/null 2>&1; do
  i=$((i+1))
  if [ "$i" -gt 30 ]; then log "OpenBao is not ready"; exit 1; fi
  sleep 1
done
log "OpenBao is up"

if ! bao secrets list -format=json 2>/dev/null | grep -q '"secret/"'; then
  log "enabling kv-v2 at secret/"
  bao secrets enable -path=secret -version=2 kv
fi

if ! bao kv get -mount=secret secure-notes >/dev/null 2>&1; then
  KEY=$(head -c 32 /dev/urandom | base64 | tr -d '\n')
  bao kv put -mount=secret secure-notes aes_key="$KEY" >/dev/null
  log "generated a random AES-256 key and stored it at secret/secure-notes"
fi

log "writing read-only policy"
printf 'path "secret/data/secure-notes" {\n  capabilities = ["read"]\n}\n' | bao policy write secure-notes-read - >/dev/null

log "creating app token"
bao token create -policy=secure-notes-read -ttl=720h -field=token > /bao-token/app_token
chmod 644 /bao-token/app_token
log "done: read-only app token written (policy secure-notes-read)"
