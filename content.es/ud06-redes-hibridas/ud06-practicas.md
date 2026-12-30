---
title: "UD06 · Prácticas"
weight: 2
bookToc: true
---

# UD06 · Prácticas

{{< ra "RA1:d,f" "RA3:b,c,d,e,f" >}}

| Práctica | Tipo | Nivel | Horas | CE principales |
|---|---|---|--:|---|
| [6.1 Laboratorio de routers con FRRouting](#práctica-61--laboratorio-de-routers-con-frrouting) | Guiada | ●●○ | 2 | RA3: e · RA1: f |
| [6.2 IPsec entre la oficina y la nube](#práctica-62--ipsec-entre-la-oficina-y-la-nube) | Guiada | ●●○ | 2 | RA3: b, f · RA1: f |
| [6.3 BGP por el túnel](#práctica-63--bgp-por-el-túnel) | Guiada | ●●● | 1,5 | RA3: e |
| [6.4 WireGuard para teletrabajar](#práctica-64--wireguard-para-teletrabajar) | Guiada | ●●○ | 1 | RA3: f · RA1: d |
| [6.5 Propuesta de enlace dedicado](#práctica-65--propuesta-de-enlace-dedicado) | Autónoma | ●●○ | 0,5 | RA3: c, d |
| [Tarea del proyecto · Una sola red](#tarea-del-proyecto--una-sola-red) | Proyecto | ●●● | 0,5 | RA1: f · RA3: b, e |
| **Total** | | | **7,5 h** | |

## Preparación

- En `red-lab`: Docker Engine instalado y una **instantánea** de la máquina (vas a tocar rutas).
- En AWS: la red de producción (UD01) y los servidores web en la capa de aplicación.
- La **oficina** se simula con una VPC `192.168.50.0/24` en la región `us-west-2` (una única subred pública `192.168.50.0/24`). Créala en la consola con el asistente *VPC and more* o con la CLI. Si en tu instituto o en casa se permite el tráfico UDP 500 y 4500 hacia Internet, puedes usar `red-lab` como router de la oficina.

Descarga los ficheros de la unidad:

{{< descarga "recursos/taquilla-red/ud06/vpn/ipsec-nube.conf" >}}
{{< descarga "recursos/taquilla-red/ud06/vpn/ipsec-oficina.conf" >}}

---

## Práctica 6.1 · Laboratorio de routers con FRRouting

{{< practica num="6.1" tipo="Guiada" duracion="2 h" nivel="2" ra="RA3: e · RA1: f" entorno="Docker · FRRouting · vtysh" entrega="sí" >}}

#### Objetivo

Montar en `red-lab` una oficina con dos routers unidos por OSPF y conectados por BGP a un router del proveedor por dos enlaces, comprobar que las rutas se aprenden solas y que el tráfico cambia de camino cuando cae un enlace.

```mermaid
flowchart LR
    PC[pc<br/>192.168.50.10] --- R1
    PC --- R2
    R1[r1 · AS 65050<br/>lo 1.1.1.1] <-- "OSPF (LAN e interna)" --> R2[r2 · AS 65050<br/>lo 2.2.2.2]
    R1 == "eBGP enlace1<br/>172.31.13.0/29" ==> R3[r3 · AS 64512<br/>proveedor]
    R2 == "eBGP enlace2<br/>172.31.23.0/29" ==> R3
    R3 --- WEB[web<br/>10.20.10.10]
```

#### Desarrollo

{{% steps %}}

1. **Descarga el laboratorio** en `~/frr-lab/` respetando las carpetas:

    {{< descarga "recursos/taquilla-red/ud06/frr-lab/compose.yaml" >}}
    {{< descarga "recursos/taquilla-red/ud06/frr-lab/Dockerfile" >}}
    {{< descarga "recursos/taquilla-red/ud06/frr-lab/r1/frr.conf" >}}
    {{< descarga "recursos/taquilla-red/ud06/frr-lab/r2/frr.conf" >}}
    {{< descarga "recursos/taquilla-red/ud06/frr-lab/r3/frr.conf" >}}

    Lee los tres `frr.conf`: ¿qué redes mete cada router en OSPF? ¿Qué vecinos BGP tiene cada uno y de qué tipo (eBGP o iBGP)? ¿Por qué el iBGP entre `r1` y `r2` usa las loopback?

2. **Arranca** (la primera vez construye la imagen):

    ```bash
    cd ~/frr-lab
    docker compose up -d --build
    sleep 60      # OSPF tarda unos 40 s en elegir router designado
    ```

3. **OSPF.**

    ```bash
    docker compose exec r1 vtysh -c 'show ip ospf neighbor' -c 'show ip route ospf'
    ```

    `r1` debe ver a `2.2.2.2` como vecino por dos interfaces y aprender su loopback por OSPF.

4. **BGP.**

    ```bash
    docker compose exec r1 vtysh -c 'show bgp summary' -c 'show ip bgp'
    docker compose exec r3 vtysh -c 'show ip bgp'
    ```

    Interpreta la tabla de `r3`: ¿cuántos caminos tiene hacia `192.168.50.0/24`? ¿Cuál elige (`>`) y por qué?

5. **Extremo a extremo.**

    ```bash
    docker compose exec pc traceroute -n 10.20.10.10
    docker compose exec pc busybox wget -qO- http://10.20.10.10/
    ```

6. **Principal y respaldo.** En `r2/frr.conf` quita el `!` de las dos líneas `route-map` y reinicia (`docker compose restart r2`). Vuelve a mirar la tabla BGP de `r3` y la de `r2`. Explica qué hace cada *route-map*: el *prepend* (AS_PATH más largo hacia el proveedor) y la `local-preference 50` (preferencia de salida dentro de la oficina).

7. **Corta el enlace principal** y mide cuánto tarda en recuperarse:

    ```bash
    docker compose exec -d pc ping -i 0.5 10.20.10.10 -O
    docker network disconnect frr-lab_enlace1 frr-lab-r1-1
    docker compose exec pc traceroute -n 10.20.10.10      # ahora por r2
    docker network connect --ip 172.31.13.2 frr-lab_enlace1 frr-lab-r1-1
    ```

    En el laboratorio se recupera en unos 15 segundos gracias a `timers bgp 5 15`. ¿Cuánto tardaría con los valores por defecto (60/180)?

{{% /steps %}}

#### Comprobación

- [ ] Salidas de `show ip ospf neighbor` y `show ip bgp` de los tres routers comentadas.
- [ ] El tráfico pasa por `r2` al cortar el enlace principal y vuelve a `r1` al reponerlo.
- [ ] Tiempo de recuperación medido y explicado con los temporizadores.

#### Errores habituales

- **El `traceroute` no pasa de `r1`.** Con Docker 28 o posterior, las redes necesitan la opción `nat-unprotected` que ya trae el `compose.yaml`; si la has quitado, Docker descarta lo que reenvían los routers.
- **iBGP en estado `Active`.** Las loopback aún no se conocen por OSPF: espera un minuto.
- **Choque de direcciones.** Si tu red real es `192.168.50.0/24`, cambia ese rango en el `compose.yaml` y en los `frr.conf`.

#### Ampliación

Activa **BFD** entre `r1` y `r3` (`neighbor 172.31.13.3 bfd` y una sección `bfd` con `peer`) y repite el corte: la recuperación baja a menos de un segundo.

#### Limpieza

`docker compose down` (la imagen se queda para la práctica 6.3).

---

## Práctica 6.2 · IPsec entre la oficina y la nube

{{< practica num="6.2" tipo="Guiada" duracion="2 h" nivel="2" ra="RA3: b, f · RA1: f" entorno="strongSwan · EC2 · dos regiones" entrega="sí" >}}

#### Objetivo

Unir la oficina (`192.168.50.0/24`) con la VPC de producción (`10.20.0.0/16`) mediante un túnel IPsec IKEv2 cifrado y autenticado, con las rutas necesarias a cada lado.

#### Desarrollo

{{< ilustra id="ud06-p-ipsec" alt="Mapa de la práctica: a la izquierda la oficina, 192.168.50.0/24, con pc-oficina y gw-oficina. A la derecha la VPC, 10.20.0.0/16, con vpn-nube y los servidores. El túnel IPsec une los dos routers." pie="El mapa de lo que vas a montar." >}}

{{% steps %}}

1. **Los dos routers VPN.**
    - `vpn-nube`: Debian 13, `t3.micro`, subred pública de producción, **IP elástica**, perfil `LabInstanceProfile`. Grupo `sg-vpn` con UDP 500 y 4500 **solo desde la IP elástica de la oficina**, y todo el tráfico desde `192.168.50.0/24`.
    - `gw-oficina`: igual, en la VPC de la oficina (`us-west-2`), con su IP elástica y UDP 500/4500 solo desde la IP de `vpn-nube`.
    - Un equipo `pc-oficina` sin IP pública en la VPC de la oficina.

2. **Desactiva la comprobación de origen/destino** en las dos instancias VPN (`--no-source-dest-check`) y añade las rutas:
    - En `rt-app` y `rt-datos` de producción: `192.168.50.0/24 → interfaz de vpn-nube`.
    - En la tabla de la oficina: `10.20.0.0/16 → interfaz de gw-oficina`.
    - En `sg-web`: admite el puerto 80 desde `192.168.50.0/24`.

3. **Instala strongSwan** en las dos:

    ```bash
    sudo apt update && sudo apt install -y charon-systemd strongswan-swanctl libstrongswan-standard-plugins
    echo 'net.ipv4.ip_forward = 1' | sudo tee /etc/sysctl.d/90-vpn.conf && sudo sysctl --system
    openssl rand -base64 32      # la clave compartida, una sola vez, para los dos extremos
    ```

4. **Configura cada extremo** con su fichero (`ipsec-nube.conf` en `vpn-nube` e `ipsec-oficina.conf` en `gw-oficina`), sustituyendo las IP públicas y la clave, en `/etc/swanctl/conf.d/taquilla.conf` con permisos `600`. Carga y comprueba:

    ```bash
    sudo swanctl --load-all
    sudo swanctl --list-conns
    sudo swanctl --list-sas        # IKE_SA ESTABLISHED y CHILD_SA INSTALLED
    ```

5. **Prueba el túnel** desde `pc-oficina`:

    ```bash
    curl -s http://<ip-privada-de-web-1>/ | grep -o 'i-[0-9a-f]*'
    ping -c3 db.taquilla.internal || ping -c3 10.20.20.10
    ```

    ¿Resuelve el nombre? ¿Por qué no? (Pista: zonas privadas y DNS híbrido en la UD02.)

6. **Míralo cifrado.** En `vpn-nube`, mientras haces `curl` desde la oficina:

    ```bash
    sudo tcpdump -ni ens5 'udp port 4500' -c 5     # fuera: solo ESP encapsulado
    sudo ip xfrm state                              # algoritmos y SPI en uso
    sudo ip xfrm policy                             # los selectores de tráfico
    ```

7. **Rompe la autenticación.** Cambia la clave en un extremo, recarga y mira el error (`sudo journalctl -u strongswan -n 20` o `journalctl -t charon-systemd`). Déjalo bien.

{{% /steps %}}

#### Comprobación

- [ ] `swanctl --list-sas` muestra el IKE_SA y el CHILD_SA con AES-GCM-256 en los dos extremos.
- [ ] `pc-oficina` llega a la web privada de producción y `tcpdump` solo muestra tráfico cifrado.
- [ ] Explicación del error del paso 7 y de por qué falla la resolución del paso 5.

#### Errores habituales

- **`NO_PROPOSAL_CHOSEN`.** Las propuestas no coinciden en los dos extremos o faltan los complementos criptográficos (`libstrongswan-standard-plugins`).
- **`AUTHENTICATION_FAILED`.** La clave o las identidades (`id`) no coinciden: detrás de una IP elástica, la identidad es la IP **pública**.
- **El túnel sube pero no pasa nada.** Falta la ruta en la VPC, la comprobación de origen/destino sigue activa o el grupo de seguridad del destino no admite la red del otro lado.

> [!NOTE]
> **Si tu cuenta permite AWS Site-to-Site VPN**, haz la variante gestionada: crea una pasarela de cliente con la IP de `gw-oficina`, una pasarela privada virtual asociada a producción y la conexión VPN; descarga la configuración para *strongSwan* y compara sus parámetros con los tuyos. Bórrala al terminar 💶.

---

## Práctica 6.3 · BGP por el túnel

{{< practica num="6.3" tipo="Guiada" duracion="1,5 h" nivel="3" ra="RA3: e" entorno="strongSwan · interfaces XFRM · FRRouting" entrega="sí" >}}

#### Objetivo

Convertir el túnel en una VPN **basada en rutas** con una interfaz de túnel y que las redes de cada lado se anuncien por BGP, con filtros, en lugar de escribirse en los selectores.

#### Desarrollo

{{% steps %}}

1. **La interfaz de túnel.** En los dos extremos:

    {{< descarga "recursos/taquilla-red/ud06/vpn/tunel-bgp.sh" >}}

    ```bash
    sudo ./tunel-bgp.sh nube       # en vpn-nube   (169.254.10.1/30)
    sudo ./tunel-bgp.sh oficina    # en gw-oficina (169.254.10.2/30)
    ```

2. **Cambia el hijo de swanctl** en los dos lados para que acepte cualquier tráfico y lo entregue a la interfaz `if_id 42`:

    ```text
    children {
      red-oficina {              # (red-nube en la oficina)
        local_ts = 0.0.0.0/0
        remote_ts = 0.0.0.0/0
        if_id_in = 42
        if_id_out = 42
        esp_proposals = aes256gcm16-ecp384
        start_action = start     # trap no sirve con 0.0.0.0/0
      }
    }
    ```

    Recarga (`sudo swanctl --load-all`) y comprueba que `ping 169.254.10.2` funciona desde `vpn-nube`. Fíjate en que **ya no hay ninguna red de la empresa** en la configuración de IPsec.

3. **FRRouting en las dos instancias.**

    {{< descarga "recursos/taquilla-red/ud06/vpn/bgp-nube.conf" >}}
    {{< descarga "recursos/taquilla-red/ud06/vpn/bgp-oficina.conf" >}}

    ```bash
    sudo apt install -y frr
    sudo sed -i 's/^bgpd=no/bgpd=yes/' /etc/frr/daemons
    sudo cp bgp-nube.conf /etc/frr/frr.conf     # bgp-oficina.conf en gw-oficina
    sudo systemctl restart frr
    sudo vtysh -c 'show bgp summary' -c 'show ip route bgp'
    ```

4. **Rutas aprendidas.** En `gw-oficina`, `ip route` debe mostrar `10.20.0.0/16` (y `10.30.0.0/16` si tienes la VPC compartida) **por la interfaz `xfrm-taquilla`**, aprendidas por BGP. Prueba de nuevo desde `pc-oficina`.

5. **Una red nueva sin tocar IPsec.** En la oficina se crea la red de las impresoras `192.168.51.0/24`. Añade en `gw-oficina` una ruta estática y anúnciala (`network 192.168.51.0/24` y amplía el `prefix-list A-NUBE`). Comprueba en `vpn-nube` que aparece sola en `show ip bgp`. ¿Qué tendrías que haber cambiado con la VPN basada en políticas?

6. **Los filtros salvan.** Anuncia por error desde la oficina `10.20.0.0/16` (la red de la nube). ¿Qué hace el `prefix-list DE-OFICINA` de `vpn-nube`? Míralo con `show ip bgp neighbors 169.254.10.2 received-routes` (necesita `soft-reconfiguration inbound`) y explica qué habría pasado sin filtro.

7. **Caída del túnel.** Para strongSwan en la oficina (`sudo systemctl stop strongswan`) y mide cuánto tarda `vpn-nube` en retirar la ruta (`timers bgp 10 30`).

{{% /steps %}}

#### Comprobación

- [ ] Captura de `show ip bgp` en los dos extremos con las redes del otro lado.
- [ ] La red `192.168.51.0/24` se aprende sin tocar la configuración de IPsec.
- [ ] El anuncio erróneo del paso 6 se descarta.

#### Limpieza

Para las instancias de la oficina cuando no las uses y **libera las IP elásticas** al terminar la unidad 💶. Guarda las configuraciones en tu repositorio (sin la clave).

---

## Práctica 6.4 · WireGuard para teletrabajar

{{< practica num="6.4" tipo="Guiada" duracion="1 h" nivel="2" ra="RA3: f · RA1: d" entorno="WireGuard · nftables · red-lab" entrega="sí" >}}

#### Objetivo

Dar acceso a la red privada de la nube a una persona que teletrabaja, con una clave por dispositivo, una IP fija y túnel dividido.

#### Desarrollo

{{% steps %}}

1. **Claves.** En `vpn-nube` y en `red-lab`:

    ```bash
    sudo apt install -y wireguard-tools
    umask 077; wg genkey | tee privada.key | wg pubkey > publica.key
    ```

2. **Servidor y cliente.**

    {{< descarga "recursos/taquilla-red/ud06/vpn/wg-servidor.conf" >}}
    {{< descarga "recursos/taquilla-red/ud06/vpn/wg-cliente.conf" >}}

    Copia cada uno a su sitio (`/etc/wireguard/wg0.conf` en el servidor y `/etc/wireguard/taquilla.conf` en `red-lab`), con las claves cruzadas: cada lado lleva **su** clave privada y la clave **pública del otro**.

3. **AWS.** En `sg-vpn`, admite UDP 51820 desde `0.0.0.0/0` (WireGuard no responde a quien no tenga una clave válida). En `rt-app`, añade `10.99.0.0/24 → interfaz de vpn-nube`, y en `sg-web` el puerto 80 desde `10.99.0.0/24`.

4. **Levanta el túnel.**

    ```bash
    sudo systemctl enable --now wg-quick@wg0         # en vpn-nube
    sudo wg-quick up taquilla                         # en red-lab
    sudo wg show
    ```

5. **Prueba** desde `red-lab`:

    ```bash
    curl -s http://<ip-privada-de-web-1>/ | grep -o 'i-[0-9a-f]*'
    dig +short db.taquilla.internal          # resuelve gracias a la NAT de DNS del servidor
    curl -s https://checkip.amazonaws.com    # tu IP de casa: túnel dividido
    ```

    En el servidor web, el registro de nginx muestra `10.99.0.10`: se sabe **quién** ha entrado.

6. **Revoca** el acceso: borra la sección `[Peer]` del servidor y recarga (`sudo wg syncconf wg0 <(sudo wg-quick strip wg0)`). Comprueba que el cliente ya no llega.

{{% /steps %}}

#### Comprobación

- [ ] `wg show` con el último *handshake* reciente y bytes en los dos sentidos.
- [ ] Acceso a la web privada y resolución de `taquilla.internal` desde casa.
- [ ] Tras la revocación, el cliente deja de llegar sin tocar nada más.

#### Errores habituales

- **No hay *handshake*.** El puerto 51820/UDP no está abierto o las claves públicas están cruzadas al revés.
- **Hay *handshake* pero no llega a la web.** Falta la ruta de vuelta `10.99.0.0/24` en la VPC o la comprobación de origen/destino.

---

## Práctica 6.5 · Propuesta de enlace dedicado

{{< practica num="6.5" tipo="Autónoma" duracion="0,5 h" nivel="2" ra="RA3: c, d" entorno="Documentación de AWS · calculadora de precios" entrega="sí" >}}

TaquillaAlacant abre un **centro de venta telefónica** con 60 puestos en Alicante que trabaja todo el día contra la nube y replica cada noche 2 TB. La dirección pide una conexión privada, de baja latencia y con calidad garantizada. No se puede contratar en el laboratorio: tienes que **proponerla** como lo haría el departamento de sistemas.

Entrega en `ud06/enlace-dedicado.md`:

1. **Diseño**: tipo de conexión (dedicada o alojada) y capacidad, ubicación, operador hasta la oficina, interfaces virtuales (privada hacia la VPC y **pública** para llegar a S3 por el enlace), ASN y direcciones de las sesiones BGP, VLAN y diagrama.
2. **Alta disponibilidad**: segundo enlace en otra ubicación o VPN de respaldo por Internet, y cómo se prefiere el principal (AS_PATH, LOCAL_PREF).
3. **Configuración del router físico** de la oficina (en sintaxis de FRR o de un fabricante): subinterfaz 802.1Q, sesión BGP con el proveedor y filtros.
4. **Cifrado**: MACsec o IPsec por encima, y por qué.
5. **Coste mensual** con la [calculadora de AWS](https://calculator.aws/) (puerto y transferencia de salida) comparado con la VPN actual, y **latencia** esperada frente a Internet.

| Criterio | Peso |
|---|--:|
| Diseño técnico completo y coherente | 40 % |
| Alta disponibilidad y calidad de servicio | 25 % |
| Configuración del router físico | 15 % |
| Costes justificados | 20 % |

---

## Tarea del proyecto · Una sola red

{{< practica num="P6" tipo="Proyecto" duracion="0,5 h" nivel="3" ra="RA1: f · RA3: b, e" entorno="Repositorio red-taquilla-<alumno>" entrega="sí" >}}

En `ud06/` de tu repositorio:

1. Código OpenTofu de las instancias VPN (con su IP elástica, la comprobación de origen/destino desactivada y las rutas de la VPC), y las configuraciones de strongSwan, FRR y WireGuard **sin claves** (usa marcadores).
2. `hibrida.md`: diagrama de la red híbrida, tabla de rutas aprendidas en cada extremo y la prueba de caída del túnel con el tiempo de recuperación.

| Criterio | Peso |
|---|--:|
| Túnel cifrado y autenticado con parámetros actuales | 35 % |
| Rutas dinámicas con filtros, probadas ante una caída | 35 % |
| VPN de teletrabajo y documentación sin secretos | 30 % |
