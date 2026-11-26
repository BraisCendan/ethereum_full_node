# Ethereum full node con Docker

Despliegue reproducible de un **full node de Ethereum** con **Geth** (capa de ejecución) y **Lighthouse**
(capa de consenso), con **monitorización** (Prometheus, Grafana y node-exporter) y una configuración
**endurecida** desde el punto de vista de la seguridad.

Funciona en **mainnet** y en las testnets **Hoodi** y **Sepolia**. Por defecto usa Hoodi para poder
probarlo sin necesitar un servidor de 2 TB.

## Características

- **Arquitectura post-Merge completa**: cliente de ejecución y de consenso conectados por la Engine API
  autenticada con JWT.
- **Sincronización rápida**: *checkpoint sync* en Lighthouse y *snap sync* con esquema `path` en Geth.
- **Seguridad por defecto**: solo los puertos P2P quedan expuestos, las APIs se publican en `127.0.0.1`,
  los contenedores no tienen capacidades de Linux y el secreto JWT se genera automáticamente. Ver
  [docs/seguridad.md](docs/seguridad.md).
- **Observabilidad**: Prometheus recoge las métricas de ambos clientes y del host, y Grafana se arranca
  con la fuente de datos y un dashboard ya cargados.
- **Versiones fijadas** y configuración centralizada en `.env`.
- **CI** que valida el `docker-compose.yml`, los scripts (ShellCheck), el YAML y la configuración de
  Prometheus en cada push.

## Arquitectura

```mermaid
flowchart LR
    I((Internet)) <-->|P2P 30303| G[Geth<br/>ejecución]
    I <-->|P2P 9000/9001| L[Lighthouse<br/>consenso]
    L -->|Engine API + JWT| G
    P[Prometheus] --> G & L
    GR[Grafana] --> P
    U[Usuario<br/>127.0.0.1] --> G & L & GR
```

Explicación detallada de cada pieza, de la sincronización y de los requisitos en
[docs/arquitectura.md](docs/arquitectura.md).

## Requisitos

- Linux (probado en Ubuntu 24.04) con Docker Engine y el plugin Docker Compose v2.
- `curl` y `jq` para el script de estado.
- **Testnet**: SSD, 8-16 GB de RAM y 4 núcleos.
- **Mainnet**: NVMe de 2 TB o más, 16-32 GB de RAM y conexión estable sin límite de datos.

## Inicio rápido

```bash
git clone https://github.com/BraisCendan/ethereum_full_node.git
cd ethereum-full-node

make init           # crea .env a partir de .env.example
nano .env           # elige la red y cambia la contraseña de Grafana

make up             # arranca Geth + Lighthouse
make logs           # sigue los logs
make status         # estado de sincronización y peers
```

Con monitorización:

```bash
make up-all         # nodo + Prometheus + Grafana + node-exporter
```

Grafana queda en `http://127.0.0.1:3000`, con el dashboard en la carpeta **Ethereum**. En un servidor
remoto, ábrelo con un túnel SSH: `ssh -L 3000:127.0.0.1:3000 usuario@servidor`.

### Cambiar de red

En `.env`, ajusta `NETWORK` y la `CHECKPOINT_SYNC_URL` correspondiente (vienen listadas en el propio
archivo). Para mainnet se recomienda además `GETH_CACHE=4096` y `GETH_HISTORY_CHAIN=postmerge`.

### Firewall

```bash
sudo ./scripts/firewall.sh   # deniega todo lo entrante salvo SSH y los puertos P2P
```

## Comprobar que funciona

```bash
$ make status
================ Capa de ejecución (Geth) ================
Bloque actual : ...
Peers         : ...
Sincronización: completada

============== Capa de consenso (Lighthouse) ==============
Slot cabeza   : ...
Distancia     : 0 slots
Sincronizando : false
EL offline    : false
Peers         : ...
```

El nodo está al día cuando Geth no está sincronizando, la distancia de Lighthouse es 0 o casi 0 y
`EL offline` es `false`.

También puedes consultar el RPC directamente:

```bash
curl -s -X POST -H 'Content-Type: application/json' \
  --data '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' \
  http://127.0.0.1:8545
```

## Comandos

| Comando | Descripción |
| --- | --- |
| `make init` | Crea `.env` a partir de la plantilla |
| `make up` / `make up-all` | Arranca el nodo / el nodo y la monitorización |
| `make down` | Detiene los servicios y conserva los datos |
| `make logs` | Logs de Geth y Lighthouse |
| `make status` | Sincronización y peers de ambos clientes |
| `make update` | Descarga las versiones de `.env` y reinicia |
| `make config` | Valida la configuración resultante |
| `make clean` | Borra los datos de la cadena (pide confirmación) |

## Estructura

```
.
├── docker-compose.yml            # servicios, red, volúmenes y endurecimiento
├── .env.example                  # red, versiones, puertos y ajustes
├── Makefile                      # atajos de operación
├── scripts/
│   ├── status.sh                 # estado de sincronización vía JSON-RPC y Beacon API
│   └── firewall.sh               # reglas UFW mínimas
├── monitoring/
│   ├── prometheus/prometheus.yml
│   └── grafana/                  # fuente de datos y dashboard aprovisionados
├── docs/
│   ├── arquitectura.md           # EL/CL, Engine API, sincronización, requisitos
│   └── seguridad.md              # modelo de amenazas y medidas aplicadas
└── .github/workflows/ci.yml      # validación automática
```

## Actualizar los clientes

1. Lee las notas de versión de [Geth](https://github.com/ethereum/go-ethereum/releases) y
   [Lighthouse](https://github.com/sigp/lighthouse/releases), sobre todo antes de un *hard fork*.
2. Cambia `GETH_VERSION` y `LIGHTHOUSE_VERSION` en `.env`.
3. Ejecuta `make update`.

## Hoja de ruta

- [ ] Alertas con Alertmanager (desincronización, pocos peers, disco bajo)
- [ ] Clientes alternativos seleccionables (Nethermind/Reth y Teku/Nimbus) para la diversidad de clientes
- [ ] Imágenes fijadas por digest y verificación de firmas
- [ ] Despliegue con Ansible en un servidor remoto

## Licencia

[MIT](LICENSE) © 2026 Brais Cendán Fernández
