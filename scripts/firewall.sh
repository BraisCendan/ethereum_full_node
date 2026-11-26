#!/usr/bin/env bash
# -----------------------------------------------------------------------------
#  Configura UFW con la política mínima para el nodo:
#    - todo el tráfico entrante denegado por defecto
#    - SSH permitido (para no perder el acceso al servidor)
#    - solo los puertos P2P de Geth y Lighthouse abiertos
#
#  Las APIs (8545, 5052, 3000, 9090) NO se abren: en docker-compose.yml ya
#  están publicadas únicamente en 127.0.0.1. Para consultarlas desde otra
#  máquina usa un túnel SSH:  ssh -L 3000:127.0.0.1:3000 usuario@servidor
#
#  Ojo: Docker gestiona sus propias reglas de iptables y puede saltarse UFW
#  para los puertos publicados. Por eso la protección real de las APIs es
#  publicarlas solo en 127.0.0.1, no este script. Ver docs/seguridad.md.
#
#  Uso: sudo ./scripts/firewall.sh
# -----------------------------------------------------------------------------
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Ejecuta este script con sudo." >&2
  exit 1
fi

command -v ufw >/dev/null || { echo "UFW no está instalado (apt install ufw)." >&2; exit 1; }

cd "$(dirname "$0")/.."
if [[ -f .env ]]; then
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

GETH_P2P_PORT=${GETH_P2P_PORT:-30303}
LIGHTHOUSE_P2P_PORT=${LIGHTHOUSE_P2P_PORT:-9000}
LIGHTHOUSE_QUIC_PORT=${LIGHTHOUSE_QUIC_PORT:-9001}
SSH_PORT=${SSH_PORT:-22}

ufw default deny incoming
ufw default allow outgoing

ufw limit "${SSH_PORT}/tcp" comment 'SSH (con limitación de intentos)'

ufw allow "${GETH_P2P_PORT}/tcp"        comment 'Geth P2P'
ufw allow "${GETH_P2P_PORT}/udp"        comment 'Geth discovery'
ufw allow "${LIGHTHOUSE_P2P_PORT}/tcp"  comment 'Lighthouse P2P'
ufw allow "${LIGHTHOUSE_P2P_PORT}/udp"  comment 'Lighthouse discovery'
ufw allow "${LIGHTHOUSE_QUIC_PORT}/udp" comment 'Lighthouse QUIC'

ufw --force enable
ufw status verbose
