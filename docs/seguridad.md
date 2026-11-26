# Seguridad

Un nodo de Ethereum es un servicio expuesto a Internet de forma permanente. Este documento recoge el modelo
de amenazas y las medidas aplicadas en el repositorio.

## Superficie de ataque

| Componente | Expuesto a | Riesgo si se expone mal | Medida aplicada |
| --- | --- | --- | --- |
| P2P de Geth (30303) | Internet | DoS, mensajes malformados | Expuesto por necesidad; cliente actualizado y límite de peers |
| P2P de Lighthouse (9000/9001) | Internet | DoS, mensajes malformados | Expuesto por necesidad; cliente actualizado |
| JSON-RPC de Geth (8545) | Solo localhost | Abuso de recursos, fuga de información y, con APIs de administración, control del nodo | Publicado en `127.0.0.1`; solo `eth,net,web3`; `vhosts` restringido |
| Engine API (8551) | Solo red Docker interna | Quien la controle decide qué cadena sigue el nodo | No se publica en el host; JWT obligatorio; `authrpc.vhosts=geth` |
| Beacon API (5052) | Solo localhost | Fuga de información, abuso de recursos | Publicado en `127.0.0.1` |
| Grafana / Prometheus | Solo localhost | Acceso al panel, fuga de métricas | Publicados en `127.0.0.1`; registro de usuarios desactivado |

## Medidas aplicadas

**Mínima exposición de red.** Solo los puertos P2P se publican en todas las interfaces. Todo lo demás se
publica en `127.0.0.1` o ni siquiera sale de la red Docker. Para acceder desde fuera se usa un túnel SSH:

```bash
ssh -L 3000:127.0.0.1:3000 -L 8545:127.0.0.1:8545 usuario@servidor
```

**Docker y UFW.** Docker añade sus propias reglas de iptables para los puertos publicados y **puede saltarse
las reglas de UFW**. Un error común es publicar `8545:8545` pensando que el firewall lo bloquea, y que en
realidad quede abierto a Internet. Por eso aquí la protección de las APIs está en el propio
`docker-compose.yml` (`127.0.0.1:puerto`) y `scripts/firewall.sh` es una segunda capa, no la primera.

**Secreto JWT.** Se genera dentro de un contenedor sin red (`network_mode: none`) con 32 bytes de
`/dev/urandom`, se guarda con `umask 077` y se monta en solo lectura en los clientes. No está en el
repositorio ni en el directorio de trabajo.

**Mínimo privilegio en contenedores.** Todos los servicios usan `cap_drop: ALL` y
`no-new-privileges:true`. Ninguno necesita capacidades de Linux adicionales porque no usan puertos por
debajo de 1024.

**APIs RPC mínimas.** No se habilitan `admin`, `debug`, `personal`, `txpool` ni `miner` en el JSON-RPC.

**Versiones fijadas.** Las imágenes no usan `latest`. Cada actualización es un cambio explícito en `.env`
que se puede revisar contra las notas de versión. Las versiones de los clientes de consenso y ejecución
publican con frecuencia parches de seguridad, así que conviene seguir sus canales.

**Parada limpia.** `stop_grace_period: 5m` en Geth evita corromper la base de datos si Docker mata el
proceso antes de que termine de escribir.

**Logs acotados.** Rotación de logs (5 × 50 MB por servicio) para que un pico de errores no llene el disco y
tumbe el nodo.

## Mejoras posibles

- Fijar las imágenes por *digest* (`imagen@sha256:...`) además de por etiqueta, y verificar firmas.
- Alertas de Prometheus/Alertmanager: nodo desincronizado, pocos peers, disco por debajo del 15 %.
- Un proxy inverso con TLS y autenticación delante del RPC, si hay que servirlo a otras máquinas.
- Diversidad de clientes: alternar a Nethermind/Reth o Teku/Nimbus para reducir el riesgo de un fallo en un
  cliente mayoritario.
