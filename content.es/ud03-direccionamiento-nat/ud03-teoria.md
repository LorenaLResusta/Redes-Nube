---
title: "UD03 · Teoría"
weight: 1
bookToc: true
---

# UD03 · Direcciones públicas y NAT

## Resumen del tema

En TaquillaAlacant hay decenas de servidores, pero solo el balanceador tiene que ser accesible desde Internet. Los demás necesitan **salir** (para actualizarse o llamar a la pasarela de pago) sin que nadie pueda **entrar**. Eso se consigue con la traducción de direcciones (**NAT**), que permite que muchos recursos privados compartan muy pocas IP públicas. Y para administrarlos, en vez de abrir el puerto 22 al mundo, se usa un canal que inicia el propio servidor.

{{< ra "RA2:d,e,f" >}}

> [!TIP]
> **Desde cero.** En tu casa, todos los dispositivos tienen IP privadas (`192.168.1.x`) y salen a Internet con la única IP pública del router. El router apunta en una tabla quién pidió qué, para devolver cada respuesta al dispositivo correcto. Eso es una **NAT de origen**. Desde fuera nadie puede iniciar una conexión con tu portátil, porque el router no sabe a quién dársela.

### Objetivos de aprendizaje

- Asignar a cada recurso el direccionamiento privado y público que necesita, con IP fijas cuando haga falta.
- Calcular el coste de las IP públicas y de las distintas formas de NAT.
- Dar salida a Internet a subredes privadas con una NAT gestionada o una instancia NAT.
- Administrar servidores privados sin exponer puertos de administración.

---

## 1. Tipos de direcciones de una instancia

| Tipo | Cómo se obtiene | ¿Cambia? | Coste |
|---|---|---|---|
| **IP privada principal** | Automática del rango de la subred o **elegida** al crear | Nunca mientras exista la interfaz | Gratis |
| **IP privadas secundarias** | Añadidas a la interfaz | No | Gratis |
| **IP pública automática** | Al lanzar, si la subred o la instancia lo piden | **Sí**, al parar y arrancar | 0,005 $/h 💶 |
| **IP elástica** (EIP) | Reservada en la cuenta y asociada a una interfaz | No, hasta que la liberas | 0,005 $/h 💶, esté asociada o no |
| **IPv6** | Del bloque `/56` de Amazon asignado a la VPC | No | Gratis |

Desde **febrero de 2024**, AWS cobra **todas** las IPv4 públicas, también las de los balanceadores y las NAT. 0,005 $/h son unos **3,60 $ al mes por dirección**: una red con 20 IP públicas olvidadas cuesta más de 800 $ al año sin hacer nada. Por eso el diseño de TaquillaAlacant tiene **una sola IP pública por zona** (la de la NAT) y el balanceador.

### 1.1 IP fijas internas

Hay recursos a los que otros apuntan por IP y conviene que no cambien: la base de datos de la práctica, un servidor DNS, la interfaz de un cortafuegos. Opciones:

- Elegir la **IP privada principal** al crear la instancia.
- Crear una **interfaz de red elástica** (ENI) con IP fija y adjuntarla a la instancia: si la instancia muere, la interfaz (y su IP) se pasa a otra.
- Reservar un trozo de la subred (**reserva de CIDR de subred**) para que AWS no asigne esas IP automáticamente.

## 2. NAT de origen en la nube

Con una NAT, la ruta por defecto de la subred privada apunta a la NAT, y la NAT sale por la IGW con su IP pública:

```mermaid
flowchart LR
    W1[web-1<br/>10.20.10.37] --> NAT
    W2[web-2<br/>10.20.11.12] --> NAT
    NAT[NAT<br/>10.20.0.50 · IP pública 3.x.x.x] --> IGW[IGW] --> I((Internet))
    I -. "respuestas" .-> IGW -.-> NAT -.-> W1
    X((Atacante)) -. "no puede iniciar" .-x NAT
```

### 2.1 NAT gestionada frente a instancia NAT

| | **Pasarela NAT gestionada** | **Instancia NAT** (Debian + nftables) |
|---|---|---|
| Disponibilidad | Redundante **dentro de su zona** | La que tú montes (una instancia es un punto de fallo) |
| Ancho de banda | Hasta 100 Gbit/s automáticamente | El de la instancia |
| Mantenimiento | Ninguno | Parches, supervisión, reglas |
| Filtrado | No filtra: usa las ACL de red | Lo que quieras con nftables (lista de destinos, registro) |
| Coste en `us-east-1` | ~0,045 $/h + **0,045 $/GB** procesado + IP | Instancia `t3.micro` ~0,01 $/h + IP |
| Coste al mes (una zona, 100 GB, sin contar la transferencia a Internet, que se paga igual) | ~41 $ | ~11 $ |

Para alta disponibilidad se pone **una NAT por zona**, y cada subred de aplicación usa la de su zona: así la caída de una zona no deja sin salida a la otra, y no se paga tráfico entre zonas. En el laboratorio usarás solo una para ahorrar.

> [!IMPORTANT]
> Una instancia NAT reenvía paquetes que **no son suyos**. Por defecto, AWS descarta todo paquete cuyo origen o destino no sea la propia instancia (*source/destination check*). Hay que **desactivar esa comprobación** en su interfaz. Lo mismo valdrá para el router VPN (UD06) y el cortafuegos de inspección (UD07).

### 2.2 NAT de destino y reenvío de puertos

La NAT de la nube solo traduce **conexiones salientes**. Para publicar un servicio interno se usa un **balanceador** (UD04), nunca un reenvío de puertos: el balanceador termina la conexión, comprueba la salud de los servidores y reparte la carga.

{{< ilustra id="ud03-nat" alt="Los servidores privados salen a internet por la pasarela NAT, que está en la subred pública y pone su dirección. Una conexión que empieza en internet no puede entrar." pie="Salir, sí; que entren desde fuera, no." >}}

## 3. IPv6 y la puerta de enlace solo de salida

Con IPv6 no hay escasez ni NAT: cada instancia tiene una dirección global. Para conseguir el mismo efecto que una NAT («salir sí, entrar no»), AWS ofrece la **puerta de enlace solo de salida** (*egress-only internet gateway*): una ruta `::/0 → eigw-…` en la subred privada. Es gratuita, y por eso, en redes con mucho tráfico saliente, pasar a IPv6 ahorra el coste de procesamiento de la NAT.

## 4. Administrar sin abrir puertos

Un puerto 22 abierto a Internet recibe intentos de acceso a los pocos minutos de crear la instancia. Alternativas, de peor a mejor:

| Método | Puertos abiertos | Inconvenientes |
|---|---|---|
| SSH directo con IP pública | 22 al mundo (o a tu IP, que cambia) | Exposición, claves repartidas |
| **Bastión** en subred pública | 22 en el bastión | Otra máquina que parchear y vigilar |
| **EC2 Instance Connect Endpoint** | Ninguno hacia Internet | Sigue siendo SSH; se controla con IAM |
| **Session Manager** (AWS Systems Manager) | **Ninguno**, ni siquiera de entrada | Necesita el agente y salida HTTPS (NAT o puntos de enlace) |

Con **Session Manager**, el agente que corre en la instancia abre una conexión **saliente** HTTPS hacia el servicio, y tu consola o tu CLI se enganchan a ella. El permiso para entrar se da con IAM, cada sesión queda **registrada** (quién, cuándo y, si se configura, qué tecleó) y además permite reenviar puertos (`AWS-StartPortForwardingSession`) para, por ejemplo, conectarte a la base de datos desde tu equipo.

{{< sabias titulo="Las IPv4 se agotaron hace más de diez años" fuente="RIPE NCC · IPv4 exhaustion" url="https://www.ripe.net/manage-ips-and-asns/ipv4/ipv4-run-out/" >}}
El registro europeo de direcciones, RIPE NCC, entregó su último bloque libre de IPv4 en **noviembre de 2019**. Desde entonces, quien necesita direcciones las compra o alquila a otros, a precios que han superado los **50 $ por dirección**. AWS tiene millones, pero el coste de mantenerlas es lo que acabó trasladando a sus clientes en 2024.
{{< /sabias >}}

{{< caso titulo="Un fallo de SSH expuesto a todo Internet: regreSSHion (2024)" fuente="Qualys · regreSSHion CVE-2024-6387" url="https://blog.qualys.com/vulnerabilities-threat-research/2024/07/01/regresshion-remote-unauthenticated-code-execution-vulnerability-in-openssh-server" >}}
En julio de 2024 se publicó una vulnerabilidad de OpenSSH que permitía ejecutar código como *root* sin autenticarse. Los investigadores encontraron **más de 14 millones** de servidores con SSH expuesto a Internet potencialmente vulnerables. Los servidores administrados por Session Manager o detrás de un acceso sin puertos abiertos no estaban al alcance de nadie desde fuera: la mejor defensa de un servicio es que no se vea.
{{< /caso >}}

## Autoevaluación

{{< quiz >}}
- q: "Paras y vuelves a arrancar una instancia con IP pública automática. ¿Qué pasa con su IP pública?"
  options: ["Se mantiene", "Cambia", "Se convierte en elástica", "Desaparece la privada"]
  answer: 1
  explain: "La IP pública automática se libera al parar; si necesitas que no cambie, usa una IP elástica."
- q: "¿Qué cuesta una IP elástica que tienes reservada pero sin asociar?"
  options: ["Nada", "Lo mismo que una asociada: unos 3,60 $ al mes", "El doble", "Solo el tráfico"]
  answer: 1
  explain: "Desde 2024 se paga cualquier IPv4 pública, asociada o no."
- q: "Tu instancia NAT tiene ruta, IP pública y nftables bien, pero los servidores privados no salen. ¿Qué falta casi siempre?"
  options: ["Reiniciar", "Desactivar la comprobación de origen/destino de su interfaz", "Abrir el puerto 22", "Una zona privada DNS"]
  answer: 1
  explain: "Sin desactivarla, AWS descarta los paquetes que la NAT reenvía."
- q: "¿Por qué se pone una NAT gestionada por zona de disponibilidad?"
  options: ["Porque es obligatorio", "Para que la caída de una zona no deje sin salida a la otra y no pagar tráfico entre zonas", "Para tener más IP privadas", "Para filtrar mejor"]
  answer: 1
  explain: "La NAT gestionada es redundante dentro de su zona, no entre zonas."
- q: "¿Qué ventaja tiene Session Manager frente a un bastión?"
  options: ["Es más rápido", "No hay ningún puerto de entrada abierto y cada sesión queda registrada con permisos de IAM", "No necesita IAM", "Funciona sin agente"]
  answer: 1
  explain: "El agente sale hacia el servicio; no hay nada expuesto que atacar."
{{< /quiz >}}

## Vídeos y recursos para aprender desde cero

{{< recurso tipo="Docs" titulo="Pasarelas NAT" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/userguide/vpc-nat-gateway.html" desc="Funcionamiento, alta disponibilidad y precios de la NAT gestionada." >}}
{{< recurso tipo="Docs" titulo="Instancias NAT" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/userguide/VPC_NATInstance.html" desc="Cómo montar una NAT propia y la comprobación de origen/destino." >}}
{{< recurso tipo="Docs" titulo="Session Manager" autor="AWS" url="https://docs.aws.amazon.com/es_es/systems-manager/latest/userguide/session-manager.html" desc="Acceso a instancias sin puertos abiertos ni claves SSH." >}}
{{< recurso tipo="Docs" titulo="Wiki de nftables" autor="netfilter.org" url="https://wiki.nftables.org/" desc="Tablas, cadenas, NAT y registro con nftables." >}}

> [!TIP]
> **Ponte a prueba.** ¿Has terminado la unidad? Intenta ganar la medalla en el [juego](/ud03-direccionamiento-nat/ud03-juego/): quiz, parejas y caza de errores.

## Referencias

- AWS. *New – AWS Public IPv4 Address Charge* (2023).
- AWS. *Amazon VPC pricing*: <https://aws.amazon.com/vpc/pricing/>
- RFC 3022. *Traditional IP Network Address Translator*.
