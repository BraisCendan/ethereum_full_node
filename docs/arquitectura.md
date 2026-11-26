# Arquitectura y conceptos

## Por qué dos clientes

Desde The Merge (septiembre de 2022), Ethereum funciona con prueba de participación y un nodo completo son
**dos programas que colaboran**:

| Capa | Cliente en este repo | Qué hace |
| --- | --- | --- |
| Ejecución (EL) | Geth | Ejecuta las transacciones en la EVM, mantiene el estado (cuentas, contratos, saldos) y la mempool. Expone el JSON-RPC que usan wallets y dApps. |
| Consenso (CL) | Lighthouse | Sigue la Beacon Chain: decide qué bloque es la cabeza válida de la cadena y cuál está finalizado, según las votaciones de los validadores. |

Ninguno funciona solo: el cliente de consenso le dice al de ejecución qué bloques ejecutar y cuál es la
cabeza de la cadena; el de ejecución valida el contenido de cada bloque.

## Diagrama

```mermaid
flowchart LR
    subgraph Internet
        PEL[Peers de ejecución<br/>devp2p]
        PCL[Peers de consenso<br/>libp2p]
        CP[Checkpoint sync<br/>endpoint]
    end

    subgraph Host
        subgraph red["Red Docker interna (eth-node)"]
            G[Geth<br/>:8545 RPC · :8551 Engine · :6060 métricas]
            L[Lighthouse<br/>:5052 Beacon API · :5054 métricas]
            P[Prometheus]
            GR[Grafana]
            NE[node-exporter]
        end
        J[(Volumen JWT<br/>secreto compartido)]
        U[Usuario local<br/>127.0.0.1]
    end

    PEL <-->|30303 tcp/udp| G
    PCL <-->|9000 tcp/udp · 9001 udp| L
    CP -->|estado finalizado reciente| L
    L -->|Engine API + JWT| G
    J -.-> G
    J -.-> L
    P -->|scrape| G
    P -->|scrape| L
    P -->|scrape| NE
    GR --> P
    U -->|8545 · 5052 · 3000 · 9090| red
```

## Cómo se comunican

- **Engine API (puerto 8551).** Es la interfaz por la que Lighthouse manda bloques a Geth para que los
  ejecute (`engine_newPayload`) y le indica la cabeza y el bloque finalizado (`engine_forkchoiceUpdated`).
  Está autenticada con un **token JWT** firmado con un secreto de 32 bytes que solo conocen los dos
  clientes. Aquí lo genera el servicio `jwt-init` la primera vez y lo guarda en un volumen con permisos 600.
- **P2P.** Cada cliente tiene su propia red de pares: Geth usa devp2p (puerto 30303) y Lighthouse usa libp2p
  (9000 y QUIC en 9001). Son los únicos puertos que deben ser accesibles desde Internet.
- **APIs de usuario.** El JSON-RPC de Geth (8545) y la Beacon API de Lighthouse (5052) solo se publican en
  `127.0.0.1`.

## Cómo sincroniza

1. **Checkpoint sync (Lighthouse).** En lugar de descargar la Beacon Chain desde el génesis, Lighthouse
   descarga un estado finalizado reciente desde un endpoint de confianza y sincroniza desde ahí. Esto reduce
   la sincronización de días a minutos. La contrapartida es confiar en ese endpoint (subjetividad débil): por
   eso conviene comparar el *state root* con otra fuente, por ejemplo un explorador de bloques.
2. **Snap sync (Geth).** Geth descarga una instantánea del estado y la va reparando con los datos más
   recientes, en vez de re-ejecutar todas las transacciones desde el génesis.
3. **Esquema `path` (Geth).** Guarda el estado indexado por ruta en el trie y poda automáticamente los
   estados antiguos, lo que mantiene el uso de disco estable.
4. **`--history.chain=postmerge` (opcional).** En mainnet descarta los bloques anteriores a The Merge, que
   ya no son necesarios para validar la cadena actual, y ahorra varios cientos de GB.

## Full node frente a archive node

Este repositorio monta un **full node**: valida todos los bloques y guarda el estado reciente, pero no todos
los estados históricos. Un *archive node* guarda el estado de cada bloque (necesario para consultas
históricas profundas) y ocupa muchísimo más disco.

## Requisitos orientativos

| Red | Disco | RAM | Uso recomendado |
| --- | --- | --- | --- |
| Hoodi / Sepolia | SSD, mucho menos que mainnet | 8-16 GB | Aprender y hacer pruebas |
| Mainnet | NVMe de 2 TB o más | 16-32 GB | Nodo real |

Un SSD NVMe es prácticamente obligatorio: con discos mecánicos el nodo no llega a seguir la cadena.
