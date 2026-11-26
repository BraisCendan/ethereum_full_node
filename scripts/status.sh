#!/usr/bin/env bash
# -----------------------------------------------------------------------------
#  Muestra el estado de sincronización y conectividad de ambos clientes
#  consultando sus APIs locales (JSON-RPC de Geth y Beacon API de Lighthouse).
#
#  Uso: ./scripts/status.sh
# -----------------------------------------------------------------------------
set -euo pipefail

cd "$(dirname "$0")/.."

# Carga los puertos de .env si existe
if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

GETH_URL="http://127.0.0.1:${GETH_HTTP_PORT:-8545}"
BEACON_URL="http://127.0.0.1:${LIGHTHOUSE_HTTP_PORT:-5052}"

for bin in curl jq; do
  command -v "$bin" >/dev/null || { echo "Falta '$bin'. Instálalo y vuelve a intentarlo." >&2; exit 1; }
done

rpc() {
  curl -sf -m 5 -X POST -H 'Content-Type: application/json' \
    --data "{\"jsonrpc\":\"2.0\",\"method\":\"$1\",\"params\":[],\"id\":1}" "$GETH_URL"
}

hex2dec() { printf '%d' "$1"; }

echo "================ Capa de ejecución (Geth) ================"
if ! block_hex=$(rpc eth_blockNumber | jq -r '.result'); then
  echo "Geth no responde en $GETH_URL"
else
  peers_hex=$(rpc net_peerCount | jq -r '.result')
  syncing=$(rpc eth_syncing | jq -c '.result')
  echo "Bloque actual : $(hex2dec "$block_hex")"
  echo "Peers         : $(hex2dec "$peers_hex")"
  if [[ "$syncing" == "false" ]]; then
    echo "Sincronización: completada"
  else
    current=$(jq -r '.currentBlock' <<<"$syncing")
    highest=$(jq -r '.highestBlock' <<<"$syncing")
    echo "Sincronización: en curso (bloque $(hex2dec "$current") de $(hex2dec "$highest"))"
  fi
fi

echo
echo "============== Capa de consenso (Lighthouse) =============="
if ! sync=$(curl -sf -m 5 "$BEACON_URL/eth/v1/node/syncing"); then
  echo "Lighthouse no responde en $BEACON_URL"
else
  peers=$(curl -sf -m 5 "$BEACON_URL/eth/v1/node/peer_count" | jq -r '.data.connected')
  echo "Slot cabeza   : $(jq -r '.data.head_slot' <<<"$sync")"
  echo "Distancia     : $(jq -r '.data.sync_distance' <<<"$sync") slots"
  echo "Sincronizando : $(jq -r '.data.is_syncing' <<<"$sync")"
  echo "EL offline    : $(jq -r '.data.el_offline' <<<"$sync")"
  echo "Peers         : $peers"
fi
