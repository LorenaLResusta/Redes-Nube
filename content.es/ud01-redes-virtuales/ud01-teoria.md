---
title: "UD01 · Teoría"
weight: 1
bookToc: true
---

# UD01 · Redes virtuales en la nube

## Resumen del tema

En un centro de datos propio, la red son cables, conmutadores y routers. En la nube, la red es **software**: se crea con unos clics o unas líneas de código, pero sigue las mismas reglas que una red física. Hay rangos de direcciones que no pueden solaparse, tablas de rutas que deciden el camino de cada paquete y cortafuegos que dejan pasar solo lo necesario. Si entiendes una red de tu instituto, entiendes una VPC.

{{< ra "RA1:a,b" >}}

> [!TIP]
> **Desde cero.** Imagina un edificio de oficinas (la **región**) con varias plantas independientes, cada una con su propia luz y su propia salida de emergencia (las **zonas de disponibilidad**). Alquilas un espacio privado en el edificio (la **VPC**) y lo divides en despachos (las **subredes**). Unos despachos dan a la calle (públicos) y otros solo al pasillo interior (privados). Los carteles del pasillo que indican «salida, por aquí» son las **tablas de rutas**, y el conserje que pide la acreditación en cada puerta es el **grupo de seguridad**.

### Objetivos de aprendizaje

- Elegir regiones y zonas de disponibilidad según la disponibilidad y la latencia necesarias.
- Planificar el direccionamiento de una VPC y dividirlo en subredes por zona y por capa.
- Configurar tablas de rutas y puertas de enlace para separar lo público de lo privado.
- Filtrar el tráfico con grupos de seguridad y ACL de red según los flujos que deben permitirse.

---

## 1. Regiones y zonas de disponibilidad

| Concepto | Qué es | Ejemplo en AWS |
|---|---|---|
| **Región** | Zona geográfica con varios centros de datos, aislada de las demás | `us-east-1` (Virginia), `eu-south-2` (España, Aragón) |
| **Zona de disponibilidad (AZ)** | Uno o varios centros de datos con energía, refrigeración y red propias, a pocos kilómetros de las otras zonas de la región | `us-east-1a`, `us-east-1b` |
| **Ubicación perimetral** | Punto de presencia cercano al usuario para la CDN y el DNS | Madrid, Barcelona, Lisboa… |

Una VPC pertenece a **una región** y abarca **todas sus zonas**. Cada subred, en cambio, vive en **una sola zona**. Por eso la regla básica de diseño es: **cada capa, en al menos dos zonas**. Si cae un centro de datos, la otra zona sigue sirviendo.

{{< ilustra id="ud01-region-zona" alt="Una región contiene varias zonas de disponibilidad, que son edificios separados. La red virtual abarca toda la región, pero cada subred vive en una sola zona. Si cae una zona, la otra sigue." pie="La VPC ocupa la región; cada subred, una sola zona." >}}

> [!NOTE]
> El Learner Lab de AWS Academy trabaja en `us-east-1` (y permite `us-west-2`). En una empresa española elegirías `eu-south-2` o `eu-west-3` por latencia y por protección de datos. La red se diseña igual en todas.

## 2. La VPC y su rango de direcciones

Una **VPC** (*Virtual Private Cloud*) es una red aislada lógicamente dentro de la nube del proveedor. Al crearla eliges su **bloque CIDR** principal:

- Debe estar dentro de los rangos privados de la RFC 1918: `10.0.0.0/8`, `172.16.0.0/12` o `192.168.0.0/16`.
- En AWS, el tamaño va de `/16` (65 536 direcciones) a `/28` (16 direcciones).
- **No debe solaparse** con ninguna red con la que tengas que conectarte algún día: la oficina, otras VPC, la VPN. Este es el error de diseño más caro, porque cambiarlo obliga a rehacer la red.

### 2.1 Repaso exprés de CIDR

| Prefijo | Direcciones | Uso típico |
|---|--:|---|
| `/16` | 65 536 | Una VPC completa |
| `/20` | 4 096 | Subred grande (contenedores) |
| `/24` | 256 | Subred de una capa en una zona |
| `/28` | 16 | Subred mínima (puntos de enlace, cortafuegos) |

`cidrsubnet("10.20.0.0/16", 8, 10)` toma el `/16`, añade 8 bits (queda un `/24`) y elige la subred número 10: `10.20.10.0/24`. OpenTofu usa esta función para calcular las subredes sin errores de dedo.

### 2.2 El plan de direcciones de TaquillaAlacant

| Red | Rango | Motivo |
|---|---|---|
| VPC producción | `10.20.0.0/16` | Sitio de sobra para crecer |
| VPC servicios compartidos | `10.30.0.0/16` | Se emparejará con producción (UD05): no pueden solaparse |
| Oficina de Alicante | `192.168.50.0/24` | Red existente del router de la oficina |
| Clientes VPN | `10.99.0.0/24` | Fuera de todo lo anterior |

El tercer octeto dice la capa y la zona: `0–9` pública, `10–19` aplicación, `20–29` datos; el último dígito, la zona (`0` = a, `1` = b). Basta con ver `10.20.11.37` para saber que es un servidor de aplicación de la zona b.

## 3. Subredes

Una **subred** es un trozo del rango de la VPC en una zona de disponibilidad. Que sea «pública» o «privada» **no es una propiedad de la subred**: depende solo de su **tabla de rutas**.

| Tipo | Ruta por defecto (`0.0.0.0/0`) | Qué se pone |
|---|---|---|
| **Pública** | A la puerta de enlace a Internet | Balanceadores, NAT, bastiones |
| **Privada con salida** | A una NAT | Servidores de aplicación |
| **Aislada** | Ninguna | Bases de datos |

### 3.1 Direcciones reservadas

AWS reserva **5 direcciones** de cada subred. En `10.20.10.0/24`:

| Dirección | Uso |
|---|---|
| `10.20.10.0` | Dirección de red |
| `10.20.10.1` | Router de la VPC |
| `10.20.10.2` | Servidor DNS de la VPC (en realidad, base de la VPC + 2) |
| `10.20.10.3` | Reservada para el futuro |
| `10.20.10.255` | Difusión (la VPC no admite *broadcast*, pero se reserva) |

Un `/24` deja, por tanto, **251** direcciones útiles, y un `/28`, solo **11**.

{{< ilustra id="ud01-reservadas" alt="En una subred 10.20.10.0/24 hay 256 direcciones. Cinco no se pueden usar: la .0 es la red, la .1 el router, la .2 el DNS, la .3 está guardada y la .255 es la última. Quedan 251." pie="256 direcciones menos 5 reservadas: 251." >}}

## 4. Tablas de rutas y puertas de enlace

Cada subred está asociada a **una tabla de rutas**. Toda tabla tiene una ruta `local` que no se puede borrar: todo el rango de la VPC es alcanzable desde cualquier subred. El resto lo decides tú:

| Destino | Objetivo | Significado |
|---|---|---|
| `10.20.0.0/16` | `local` | Tráfico interno de la VPC |
| `0.0.0.0/0` | `igw-…` | Internet, a través de la **puerta de enlace a Internet** |
| `0.0.0.0/0` | `nat-…` | Internet solo de salida, a través de una **NAT** (UD03) |
| `10.30.0.0/16` | `pcx-…` | Otra VPC por **emparejamiento** (UD05) |
| `192.168.50.0/24` | `eni-…` o `vgw-…` | La oficina, por **VPN** (UD06) |
| `pl-…` | `vpce-…` | S3 por un **punto de enlace de pasarela** (UD05) |

Se aplica siempre la ruta **más específica** (prefijo más largo), como en cualquier router.

La **puerta de enlace a Internet** (IGW) es un componente redundante y sin límite de ancho de banda que hace dos cosas: encamina el tráfico entre la VPC e Internet y traduce la IP privada de cada instancia a su IP pública. Una instancia solo es accesible desde Internet si se cumplen **tres condiciones**: tiene IP pública, su subred tiene ruta a la IGW y los filtros dejan pasar el tráfico.

```mermaid
flowchart LR
    I((Internet)) <--> IGW[Puerta de enlace<br/>a Internet]
    subgraph VPC["VPC 10.20.0.0/16"]
      subgraph P["Pública 10.20.0.0/24"]
        ALB[Balanceador]
      end
      subgraph A["Aplicación 10.20.10.0/24"]
        W[Servidor web]
      end
      subgraph D["Datos 10.20.20.0/24"]
        DB[(Base de datos)]
      end
    end
    IGW <--> ALB --> W --> DB
```

## 5. Filtrar el tráfico: grupos de seguridad y ACL de red

AWS ofrece dos filtros que trabajan juntos:

| | **Grupo de seguridad** (SG) | **ACL de red** (NACL) |
|---|---|---|
| Se aplica a | Cada interfaz de red (instancia, balanceador…) | Toda la subred |
| Estado | **Con estado**: la respuesta pasa sola | **Sin estado**: hay que permitir también la vuelta |
| Reglas | Solo de **permitir** | De **permitir** y de **denegar** |
| Orden | Se evalúan todas | Por número, de menor a mayor; la primera que coincide gana |
| Origen | IP, rango, lista de prefijos **u otro grupo de seguridad** | Solo rangos IP |
| Por defecto | Niega toda la entrada, permite toda la salida | La ACL por defecto lo permite todo |

{{< ilustra id="ud01-sg-acl" alt="La ACL está en la puerta de la subred y no recuerda: hay que permitir la ida y la vuelta. El grupo de seguridad rodea cada servidor y sí recuerda: si dejó entrar la petición, la respuesta sale sola." pie="El grupo de seguridad recuerda la conexión; la ACL no." >}}

### 5.1 Grupos de seguridad por función

La buena práctica es crear un grupo por **función** y encadenarlos: el servidor web no acepta tráfico «de la subred pública», sino «del grupo de seguridad del balanceador». Si mañana el balanceador cambia de IP o se añade otro, la regla sigue siendo correcta.

| Grupo | Entrada permitida | Desde |
|---|---|---|
| `sg-alb` | TCP 80, 443 | `0.0.0.0/0` |
| `sg-web` | TCP 80 | `sg-alb` |
| `sg-db` | TCP 5432 | `sg-web` |

### 5.2 ACL de red como segunda barrera

Las ACL sirven para **negar** cosas a nivel de subred (un rango atacante, que la capa de datos no hable nunca con Internet). Al ser sin estado, la respuesta a una conexión entrante sale hacia un **puerto efímero** del cliente (`1024–65535`), y hay que permitirlo:

| Nº | Dirección | Protocolo | Puertos | Origen / destino | Acción |
|--:|---|---|---|---|---|
| 100 | Entrada | TCP | 5432 | `10.20.10.0/23` | Permitir |
| 110 | Entrada | TCP | 1024–65535 | `10.20.0.0/16` | Permitir |
| 100 | Salida | TCP | 1024–65535 | `10.20.10.0/23` | Permitir |
| `*` | Ambas | Todo | Todo | `0.0.0.0/0` | Denegar |

> [!WARNING]
> Una ACL mal hecha corta el tráfico **sin dejar rastro** en el grupo de seguridad: la instancia parece bien configurada y no responde. Cuando algo no conecta, revisa en este orden: ruta → ACL → grupo de seguridad → cortafuegos del sistema operativo → servicio escuchando.

{{< sabias titulo="La red de la nube no tiene difusión" fuente="AWS · Amazon VPC FAQs" url="https://aws.amazon.com/vpc/faqs/" >}}
En una VPC no hay *broadcast* ni *multicast* (salvo con Transit Gateway). Las peticiones ARP las responde el propio hipervisor, que sabe en todo momento qué IP tiene cada interfaz. Por eso no puedes «escuchar» el tráfico de otra máquina poniendo tu tarjeta en modo promiscuo: para inspeccionarlo hace falta un servicio específico (UD07 y UD08).
{{< /sabias >}}

## 6. La red como código

Hacer la VPC en la consola enseña cada pieza, pero es lento y no se puede repetir con exactitud. Con **OpenTofu** (la bifurcación libre de Terraform, gestionada por la Linux Foundation) la red se describe en ficheros `.tf`, se revisa en Git y se reconstruye igual en minutos:

```hcl
module "red" {
  source = "../modulos/red"
  nombre = "ta-${var.alumno}-prod"
  cidr   = "10.20.0.0/16"
  zonas  = 2
}

resource "aws_security_group" "web" {
  name   = "ta-${var.alumno}-sg-web"
  vpc_id = module.red.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "web_desde_alb" {
  security_group_id            = aws_security_group.web.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}
```

- `tofu plan` enseña **qué va a cambiar** antes de tocar nada: es la revisión de la red.
- Las reglas se escriben como recursos sueltos (`aws_vpc_security_group_ingress_rule`), que se pueden añadir y quitar de uno en uno sin recrear el grupo.
- El código del módulo `red/` se reutiliza en todas las unidades del curso.

{{< caso titulo="Capital One, 2019: una regla demasiado amplia" fuente="Wikipedia · 2019 Capital One data breach" url="https://en.wikipedia.org/wiki/2019_Capital_One_data_breach" >}}
Una atacante robó datos de más de 100 millones de clientes del banco Capital One. El origen fue un cortafuegos de aplicaciones web mal configurado que permitía hacer peticiones a servicios internos de la nube, y unos permisos demasiado amplios. La lección para el diseño de red: **mínimo privilegio también en los flujos**. Cada regla que permite más de lo necesario es una puerta que alguien puede encontrar.
{{< /caso >}}

## Autoevaluación

{{< quiz >}}
- q: "¿Qué hace que una subred sea «pública» en AWS?"
  options: ["Que su rango sea público", "Que su tabla de rutas tenga una ruta por defecto hacia la puerta de enlace a Internet", "Marcarla como pública al crearla", "Que tenga un grupo de seguridad abierto"]
  answer: 1
  explain: "Público o privado depende solo de la tabla de rutas asociada."
- q: "¿Cuántas direcciones puedes asignar en una subred /28 de AWS?"
  options: ["16", "14", "11", "8"]
  answer: 2
  explain: "16 direcciones menos las 5 que reserva AWS."
- q: "El servidor web solo debe aceptar tráfico del balanceador. ¿Cuál es la mejor regla?"
  options: ["TCP 80 desde 0.0.0.0/0", "TCP 80 desde la subred pública", "TCP 80 desde el grupo de seguridad del balanceador", "Todo el tráfico desde la VPC"]
  answer: 2
  explain: "Referenciar el grupo de seguridad sigue siendo correcto aunque cambien las IP del balanceador."
- q: "Abres el puerto 5432 de entrada en la ACL de la capa de datos y nada conecta. ¿Qué falta?"
  options: ["Nada, la ACL tiene estado", "Permitir en la salida los puertos efímeros hacia la capa de aplicación", "Reiniciar la base de datos", "Una IP pública"]
  answer: 1
  explain: "Las ACL no tienen estado: la respuesta necesita su propia regla de salida."
- q: "¿Por qué la VPC de servicios compartidos no puede usar 10.20.0.0/16?"
  options: ["Porque está reservado", "Porque se solaparía con producción y no se podrían emparejar", "Porque es demasiado grande", "Sí puede"]
  answer: 1
  explain: "Dos redes que deben comunicarse no pueden compartir rango."
{{< /quiz >}}

## Vídeos y recursos para aprender desde cero

{{< recurso tipo="Docs" titulo="¿Qué es Amazon VPC?" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/userguide/what-is-amazon-vpc.html" desc="Guía oficial en español: VPC, subredes, rutas y puertas de enlace." >}}
{{< recurso tipo="Docs" titulo="Comparación de grupos de seguridad y ACL de red" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/userguide/infrastructure-security.html" desc="Cuándo usar cada filtro y cómo se combinan." >}}
{{< recurso tipo="Interactivo" titulo="Calculadora de subredes" autor="subnet-calculator" url="https://www.davidc.net/sites/default/subnets/subnets.html" desc="Divide un rango visualmente y comprueba tu plan de direcciones." >}}
{{< recurso tipo="Docs" titulo="Proveedor AWS de OpenTofu" autor="OpenTofu" url="https://search.opentofu.org/provider/hashicorp/aws/latest" desc="Referencia de todos los recursos de red." >}}

> [!TIP]
> **Ponte a prueba.** ¿Has terminado la unidad? Intenta ganar la medalla en el [juego](/ud01-redes-virtuales/ud01-juego/): quiz, parejas y caza de errores.

## Referencias

- AWS. *Amazon VPC User Guide*: <https://docs.aws.amazon.com/vpc/latest/userguide/>
- RFC 1918. *Address Allocation for Private Internets*.
- OpenTofu. *Documentación*: <https://opentofu.org/docs/>
