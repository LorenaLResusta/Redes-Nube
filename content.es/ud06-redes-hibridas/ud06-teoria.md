---
title: "UD06 · Teoría"
weight: 1
bookToc: true
---

# UD06 · Redes híbridas

## Resumen del tema

Casi ninguna empresa vive solo en la nube: tiene oficinas, tiendas, almacenes o un centro de datos propio. Una **red híbrida** une esas instalaciones con las redes virtuales del proveedor como si fueran una sola. Para ello hacen falta tres cosas: un **camino** (un túnel cifrado por Internet o un enlace físico dedicado), **rutas** que digan qué redes hay al otro lado (mejor si se aprenden solas) y **seguridad** en el camino (cifrado y autenticación).

{{< ra "RA1:d,f" "RA3:b,c,d,e,f" >}}

> [!TIP]
> **Desde cero.** Una VPN es un **túnel**: los paquetes de la oficina hacia la nube se meten, cifrados, dentro de otros paquetes que viajan por Internet entre dos routers. Desde dentro parece un cable directo. El enrutamiento dinámico es como un GPS que se avisa entre routers: «por aquí llego a la red 10.20.0.0/16»; si un camino se corta, todos se enteran y buscan otro.

### Objetivos de aprendizaje

- Configurar el enrutamiento entre los sistemas locales y la nube, estático y dinámico.
- Establecer VPN de sitio a sitio cifradas y autenticadas entre la oficina y la VPC.
- Configurar VPN de punto a sitio con sus clientes.
- Diseñar conexiones directas y privadas con el proveedor valorando capacidad, latencia y coste.

---

## 1. Enrutamiento estático y dinámico

| | Estático | Dinámico |
|---|---|---|
| Quién escribe las rutas | Tú, en cada router | Los routers se las intercambian |
| Ante una caída | Nada cambia hasta que alguien lo arregla | Se recalcula solo en segundos |
| Complejidad | Mínima | Hay que diseñar el protocolo y sus filtros |
| Cuándo | Redes pequeñas que no cambian | Varios caminos, redundancia, muchas redes |

### 1.1 OSPF: dentro de una organización

**OSPF** (*Open Shortest Path First*) es un protocolo de **estado de enlace** para usar dentro de un mismo sistema autónomo (IGP). Cada router conoce el mapa completo de su área y calcula el camino más corto con el algoritmo de Dijkstra según el **coste** de cada enlace.

- Los vecinos se descubren con paquetes *Hello* (cada 10 s; vecino muerto a los 40 s).
- En una red compartida se elige un router designado (DR) para reducir mensajes.
- Las **interfaces *loopback*** dan a cada router una dirección que no depende de ningún cable: si un enlace cae, la loopback sigue alcanzable por otro.

### 1.2 BGP: entre organizaciones

**BGP** (*Border Gateway Protocol*) es el protocolo que une Internet. Cada organización es un **sistema autónomo** (AS) con un número: públicos (asignados por RIPE) o **privados** (`64512–65534`). En TaquillaAlacant, la oficina es el AS `65050` y la nube el `64512` (el número que AWS usa por defecto en su lado).

| Concepto | Qué es |
|---|---|
| **eBGP / iBGP** | Sesión entre AS distintos / dentro del mismo AS |
| **Anuncio** (*network*) | Las redes que un AS dice que alcanza |
| **AS_PATH** | Lista de AS que ha recorrido el anuncio; el camino más corto gana y evita bucles |
| **LOCAL_PREF** | Preferencia de salida dentro de tu AS (mayor gana) |
| **Prepend** | Alargar artificialmente tu AS_PATH en un enlace para que los demás lo prefieran menos (respaldo) |
| **Filtros** (*prefix-list*, *route-map*) | Qué se acepta y qué se anuncia; sin ellos, un error puede anunciar media Internet |
| **Temporizadores** | *Keepalive* y *hold* (60/180 s por defecto); **BFD** detecta la caída en menos de un segundo |

Las VPN y los enlaces dedicados de todos los proveedores usan BGP para intercambiar rutas con el cliente. **FRRouting** (FRR) es el *software* libre de enrutamiento que usarás: habla OSPF, BGP, BFD y muchos más, con una consola (`vtysh`) parecida a la de los routers comerciales.

## 2. VPN de sitio a sitio con IPsec

**IPsec** protege los paquetes IP en dos fases:

| Fase | Protocolo | Qué negocia |
|---|---|---|
| 1 | **IKEv2** (UDP 500, y 4500 con NAT) | Autentica los extremos (clave compartida o certificados) y crea un canal seguro de control |
| 2 | **ESP** (protocolo IP 50, o encapsulado en UDP 4500 con NAT) | Las asociaciones que cifran el tráfico: qué redes (**selectores de tráfico**) y con qué algoritmos |

Recomendaciones actuales: IKEv2, AES-GCM de 256 bits, grupos de curva elíptica (`ecp384`) o `curve25519` con secreto perfecto hacia delante (PFS), y **certificados** en producción (la clave compartida, solo en el laboratorio y bien larga).

{{< ilustra id="ud06-ipsec" alt="Un paquete entre dos redes privadas. El router de la oficina lo mete entero, cifrado, dentro de otro paquete con direcciones públicas. En internet solo se ve el de fuera; el otro router lo saca." pie="Por internet solo se ven las direcciones de los dos routers." >}}

### 2.1 Basada en políticas o basada en rutas

| | **Basada en políticas** | **Basada en rutas** |
|---|---|---|
| Qué se cifra | Lo que coincide con los selectores (`10.20.0.0/16 ↔ 192.168.50.0/24`) | Lo que la tabla de rutas mande a la **interfaz de túnel** |
| Añadir una red | Cambiar los selectores en los dos lados | Añadir una ruta (o que la anuncie BGP) |
| Enrutamiento dinámico | No | **Sí**, BGP sobre el túnel |
| Uso | Túneles simples | Redes que crecen, redundancia |

### 2.2 VPN gestionada del proveedor

AWS Site-to-Site VPN conecta una **pasarela privada virtual** (VGW, en una VPC) o un Transit Gateway con una **pasarela de cliente** (CGW, que representa tu router) mediante **dos túneles** a dos extremos distintos de AWS, con BGP. Cuesta unos 0,05 $ por hora y conexión más el tráfico. En el laboratorio, si no está disponible, se monta el extremo de la nube con **strongSwan en una instancia**, que es exactamente lo que hacen muchas empresas para conectar con otros proveedores o para tener control total.

La misma técnica sirve para unir **dos nubes** (AWS con Azure o Google Cloud): cada una pone su pasarela VPN y se conectan por IPsec con BGP.

```mermaid
flowchart LR
    subgraph Oficina["Oficina · AS 65050"]
      PC[Taquilla] --- GW[gw-oficina<br/>strongSwan + FRR]
    end
    subgraph Nube["VPC producción · AS 64512"]
      VPN[vpn-nube<br/>strongSwan + FRR] --- APP[Servidores]
    end
    GW == "IPsec IKEv2 · BGP 169.254.10.0/30" ==> VPN
```

> [!IMPORTANT]
> Igual que la instancia NAT, la instancia VPN reenvía paquetes que no son suyos: **desactiva la comprobación de origen/destino** y añade en las tablas de la VPC la ruta hacia la oficina apuntando a su **interfaz**. Y recuerda que el túnel añade cabeceras: baja el MTU (1400) o ajusta el MSS para que no se fragmenten los paquetes.

## 3. VPN de punto a sitio

Conecta **personas** (portátiles, móviles) a la red de la empresa.

| | **WireGuard** | **OpenVPN** | **IPsec IKEv2** | **AWS Client VPN** |
|---|---|---|---|---|
| Código | ~4000 líneas, en el núcleo de Linux | Grande, en espacio de usuario | En el sistema | Servicio gestionado (OpenVPN) |
| Autenticación | Par de claves por dispositivo | Certificados, usuario y contraseña, MFA | Certificados, EAP | Certificados, directorio activo, SAML |
| Rendimiento | Muy alto | Medio | Alto | Medio · ~0,10 $/h por conexión 💶 |

Decisiones de diseño:

- **Túnel dividido** (*split tunnel*): solo el tráfico de la empresa va por la VPN (`AllowedIPs = 10.20.0.0/16`), el resto sale por la conexión de casa. Menos carga, pero el portátil queda expuesto a la red local.
- **Una dirección fija por persona** (`10.99.0.10/32`), para poder filtrar y auditar quién hace qué.
- **Revocación**: al irse alguien, se borra su clave pública del servidor.

## 4. Conexiones directas y emparejamiento público

Por Internet, la latencia y el ancho de banda varían. Cuando la conexión con la nube es crítica (una tienda que vende presencialmente, réplicas de bases de datos, mucho volumen), se contrata un **enlace físico privado**:

| Concepto | AWS Direct Connect | Equivalente en otros |
|---|---|---|
| **Conexión dedicada** | Un puerto de 1, 10, 100 o 400 Gbit/s en una ubicación de Direct Connect | Azure ExpressRoute Direct, Google Dedicated Interconnect |
| **Conexión alojada** | De 50 Mbit/s a 25 Gbit/s a través de un socio operador | ExpressRoute por proveedor, Partner Interconnect |
| **Interfaz virtual privada** | VLAN + BGP hacia una VPC (por una VGW) | *Private peering* |
| **Interfaz virtual de tránsito** | Hacia un Transit Gateway | — |
| **Interfaz virtual pública** (emparejamiento público) | Llegar a los servicios **públicos** del proveedor (S3, por ejemplo) por el enlace, sin Internet | *Microsoft peering* |
| **Direct Connect Gateway** | Una conexión llega a VPC de varias regiones | — |

Los pasos en la vida real: elegir la **ubicación** (en España hay en Madrid), pedir el puerto, recibir la **LOA-CFA** (la autorización para que el centro de datos conecte el cable), contratar la **conexión cruzada** o un operador hasta tu oficina, configurar la **VLAN** (802.1Q) y la sesión **BGP** en tu router físico. Se tarda **semanas**, y para tener alta disponibilidad se piden **dos enlaces en dos ubicaciones** (o un enlace y una VPN de respaldo). El tráfico no va cifrado por defecto: se añade **MACsec** (en puertos de 10 Gbit/s o más) o una VPN por encima.

{{< sabias titulo="BGP se diseñó en dos servilletas" fuente="Wikipedia · Border Gateway Protocol" url="https://es.wikipedia.org/wiki/Border_Gateway_Protocol" >}}
En 1989, Kirk Lougheed (Cisco) y Yakov Rekhter (IBM) esbozaron en una comida el protocolo que sustituiría al viejo EGP. Sus notas quedaron en **tres servilletas**, por lo que se le conoce como el «protocolo de las tres servilletas». Más de 35 años después, BGP-4 sigue uniendo las más de 75 000 sistemas autónomos de Internet.
{{< /sabias >}}

{{< caso titulo="Pakistán deja YouTube fuera de Internet (2008)" fuente="RIPE NCC · YouTube Hijacking" url="https://www.ripe.net/publications/news/industry-developments/youtube-hijacking-a-ripe-ncc-ris-case-study" >}}
En febrero de 2008, el Gobierno de Pakistán ordenó bloquear YouTube. Un operador lo hizo anunciando por BGP una ruta **más específica** hacia las direcciones de YouTube… y el anuncio se escapó a su proveedor internacional, que lo propagó a todo el mundo. Durante unas dos horas, gran parte de Internet envió el tráfico de YouTube a Pakistán. La causa: **faltaban filtros** de lo que se aceptaba de un cliente. Por eso los `prefix-list` de las prácticas no son opcionales.
{{< /caso >}}

## Autoevaluación

{{< quiz >}}
- q: "¿Qué protocolo usarías entre los dos routers de la oficina y cuál entre la oficina y la nube?"
  options: ["BGP y OSPF", "OSPF dentro de la oficina y BGP con la nube", "RIP en los dos", "Solo rutas estáticas"]
  answer: 1
  explain: "OSPF es un IGP para dentro de una organización; BGP intercambia rutas entre sistemas autónomos, y es lo que usan las VPN de los proveedores."
- q: "La oficina tiene un enlace principal y uno de respaldo con la nube. ¿Cómo haces que la nube prefiera el principal para llegar a la oficina?"
  options: ["Subiendo el MTU", "Alargando el AS_PATH (prepend) en lo que anuncias por el respaldo", "Bajando el TTL", "Con un grupo de seguridad"]
  answer: 1
  explain: "El otro AS elige el camino con AS_PATH más corto; el prepend hace el respaldo menos atractivo."
- q: "¿Qué ventaja tiene una VPN basada en rutas frente a una basada en políticas?"
  options: ["Cifra mejor", "Permite enrutamiento dinámico con BGP y añadir redes sin tocar los selectores", "No necesita IKE", "Es gratuita"]
  answer: 1
  explain: "Con una interfaz de túnel, lo que se cifra lo decide la tabla de rutas, que BGP puede mantener sola."
- q: "Con WireGuard, AllowedIPs = 10.20.0.0/16 en el cliente significa…"
  options: ["Que todo su tráfico va por la VPN", "Túnel dividido: solo el tráfico hacia 10.20.0.0/16 va por la VPN", "Que el servidor acepta cualquier IP", "Que se usa DHCP"]
  answer: 1
  explain: "AllowedIPs define qué destinos se envían por el túnel en el cliente."
- q: "¿Qué interfaz virtual de Direct Connect usas para llegar a S3 por el enlace sin pasar por Internet?"
  options: ["Privada", "Pública (emparejamiento público)", "De tránsito", "Ninguna"]
  answer: 1
  explain: "La interfaz virtual pública da acceso a los servicios públicos del proveedor por el enlace dedicado."
{{< /quiz >}}

## Vídeos y recursos para aprender desde cero

{{< recurso tipo="Docs" titulo="Documentación de FRRouting" autor="FRR" url="https://docs.frrouting.org/en/latest/" desc="OSPF, BGP, BFD y la consola vtysh." >}}
{{< recurso tipo="Docs" titulo="strongSwan: swanctl.conf" autor="strongSwan" url="https://docs.strongswan.org/docs/latest/swanctl/swanctlConf.html" desc="Referencia de la configuración moderna de strongSwan." >}}
{{< recurso tipo="Docs" titulo="WireGuard: inicio rápido" autor="WireGuard" url="https://www.wireguard.com/quickstart/" desc="Claves, interfaces y pares en pocos minutos." >}}
{{< recurso tipo="Docs" titulo="¿Qué es AWS Site-to-Site VPN?" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpn/latest/s2svpn/VPC_VPN.html" desc="Pasarelas, túneles, BGP y configuración de dispositivos de cliente." >}}
{{< recurso tipo="Docs" titulo="¿Qué es AWS Direct Connect?" autor="AWS" url="https://docs.aws.amazon.com/es_es/directconnect/latest/UserGuide/Welcome.html" desc="Conexiones, interfaces virtuales, ubicaciones y MACsec." >}}

> [!TIP]
> **Ponte a prueba.** ¿Has terminado la unidad? Intenta ganar la medalla en el [juego](/ud06-redes-hibridas/ud06-juego/): quiz, parejas y caza de errores.

## Referencias

- RFC 4271. *A Border Gateway Protocol 4 (BGP-4)*.
- RFC 2328. *OSPF Version 2*.
- RFC 7296. *Internet Key Exchange Protocol Version 2 (IKEv2)*.
- Donenfeld, J. A. *WireGuard: Next Generation Kernel Network Tunnel* (NDSS 2017).
