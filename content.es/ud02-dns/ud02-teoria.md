---
title: "UD02 · Teoría"
weight: 1
bookToc: true
---

# UD02 · DNS en la nube

## Resumen del tema

El DNS es la guía telefónica de la red, y en la nube tiene un papel aún mayor: las IP de los servidores cambian cada vez que el escalado automático crea o destruye uno, y los balanceadores ni siquiera tienen una IP fija. Lo único estable es el **nombre**. Además, el DNS puede decidir **a qué servidor** mandar a cada cliente y dejar de anunciar los que fallan.

{{< ra "RA1:c" "RA2:b" >}}

> [!TIP]
> **Desde cero.** Cuando escribes una dirección en el navegador, tu equipo pregunta a un **resolvedor** (el de tu proveedor o el de la VPC). Si no lo sabe, el resolvedor pregunta a los servidores raíz, que le mandan a los de `.es`, que le mandan a los servidores **autoritativos** de tu dominio, que son los que de verdad conocen la respuesta. Route 53 es, sobre todo, un servidor autoritativo gestionado.

### Objetivos de aprendizaje

- Explicar cómo resuelve nombres una instancia dentro de una VPC.
- Crear zonas privadas enlazadas a redes virtuales y zonas públicas con subzonas delegadas.
- Elegir el tipo de registro adecuado, incluidos los alias de recursos de la nube.
- Repartir el tráfico con políticas de enrutamiento y comprobaciones de estado.

---

## 1. Repaso exprés de DNS

| Registro | Contiene | Ejemplo |
|---|---|---|
| `A` / `AAAA` | Dirección IPv4 / IPv6 | `db.taquilla.internal A 10.20.20.15` |
| `CNAME` | Otro nombre (alias clásico) | `bd CNAME db.taquilla.internal` |
| `MX` | Servidor de correo y prioridad | `10 correo.taquilla…` |
| `TXT` | Texto libre, a menudo pares clave-valor | `"v=spf1 include:… -all"` |
| `SRV` | Servicio, puerto y peso | `_ldap._tcp 0 5 389 dc1` |
| `CAA` | Qué autoridades pueden emitir certificados | `0 issue "letsencrypt.org"` |
| `NS` | Servidores autoritativos de la zona o de una subzona | `ventas NS ns-12.awsdns-…` |
| `SOA` | Datos de la zona (serie, tiempos de caché negativa) | Lo crea Route 53 |

Cada registro tiene un **TTL** (*time to live*): los segundos que los resolvedores pueden guardarlo en caché. Un TTL alto ahorra consultas; uno bajo (60 s) permite cambiar de servidor rápido. **Baja el TTL unos días antes de una migración**, no el mismo día.

## 2. El DNS dentro de la VPC

Cada VPC trae un resolvedor gratuito, **Route 53 Resolver**, en dos direcciones:

- La base de la VPC **+ 2**: `10.20.0.2` en producción.
- `169.254.169.253`, la misma en todas las VPC.

Responde con este orden: primero las **zonas privadas** asociadas a la VPC, después las reglas de reenvío (si hay), y por último Internet. Necesita dos opciones de la VPC activadas: `enableDnsSupport` (que el resolvedor funcione) y `enableDnsHostnames` (que las instancias reciban nombres como `ip-10-20-10-37.ec2.internal`).

El **conjunto de opciones DHCP** de la VPC dice a las instancias qué servidores DNS usar y qué **dominio de búsqueda** añadir. Con `domain-name = taquilla.internal`, un servidor puede escribir `ping db` en lugar del nombre completo.

## 3. Zonas públicas y privadas

| | **Zona pública** | **Zona privada** |
|---|---|---|
| Quién la ve | Todo Internet | Solo las VPC **asociadas** |
| Uso | `www`, el correo, las verificaciones | Bases de datos, servicios internos, nombres de administración |
| Nombre | Un dominio registrado (o una subzona suya) | Cualquiera; mejor uno que no exista en Internet (`.internal`) |
| Coste | 0,50 $ al mes por zona + consultas | Igual |

El mismo nombre puede existir en una zona pública y en una privada a la vez (**horizonte dividido**, *split-horizon*): `api.taquilla…` resuelve a la IP pública desde fuera y a la privada desde dentro de la VPC.

{{< ilustra id="ud02-dns-doble" alt="El mismo nombre, taquilla.example, se resuelve de dos maneras. Desde internet, la zona pública devuelve la dirección pública. Desde dentro de la red, la zona privada devuelve la dirección interna." pie="El mismo nombre y dos respuestas, según desde dónde se pregunte." >}}

> [!NOTE]
> `.internal` está reservado desde 2024 para uso privado, así que nunca chocará con un dominio real. Evita inventarte dominios como `taquilla.local` (lo usa mDNS) o `taquilla.com` (alguien puede registrarlo).

## 4. Subzonas y delegación

Una **subzona** es una parte del dominio que se administra aparte: `ventas.taquilla…` puede tener su propia zona, gestionada por el equipo de ventas o incluso por otra cuenta o proveedor. La zona padre la **delega** con un registro `NS` que apunta a los servidores de la subzona:

```mermaid
flowchart LR
    R[Resolvedor] -->|"1. www.ventas.taquilla… ?"| P[Zona padre<br/>taquilla…]
    P -->|"2. Pregunta a ns-12, ns-777… (NS)"| R
    R -->|"3. www.ventas.taquilla… ?"| S[Subzona<br/>ventas.taquilla…]
    S -->|"4. A 34.x.x.x"| R
```

Si el `NS` de la padre no coincide con los servidores reales de la subzona, la delegación está **rota** (*lame delegation*) y el nombre deja de resolver para todo el mundo.

## 5. Alias: el registro propio de la nube

Un `CNAME` no puede estar en la cima de la zona (`taquilla…` a secas, porque ahí ya están `SOA` y `NS`). Route 53 añade el **alias**: un registro `A`/`AAAA` que apunta a un recurso de AWS (balanceador, CloudFront, bucket S3, otro registro) y se resuelve a sus IP en el momento.

| | `CNAME` | Alias |
|---|---|---|
| En la cima de la zona | No | Sí |
| Consultas | Se cobran | Gratis hacia recursos de AWS |
| Sigue los cambios de IP del recurso | Sí (otra consulta) | Sí (transparente) |
| Fuera de Route 53 | Estándar | Solo existe en Route 53 |

## 6. Políticas de enrutamiento y comprobaciones de estado

| Política | Responde… | Uso |
|---|---|---|
| **Simple** | Siempre lo mismo | Un único recurso |
| **Ponderada** | Según pesos (70/30) | Despliegues canario, repartos |
| **Conmutación por error** | El principal; si cae, el secundario | Web de emergencia |
| **Latencia** | La región más rápida para el cliente | Servicios en varias regiones |
| **Geolocalización** | Según el país del cliente | Contenido o normativa por país |
| **Respuesta multivalor** | Hasta 8 IP sanas al azar | Reparto sencillo sin balanceador |

Una **comprobación de estado** (*health check*) pide cada 30 o 10 segundos una URL (`/salud`) desde varios puntos del mundo. Si falla, Route 53 deja de dar ese registro. Las comprobaciones también generan métricas en CloudWatch para crear alarmas (UD08).

{{< ilustra id="ud02-ponderado" alt="Enrutamiento ponderado: de cada diez preguntas al DNS, nueve reciben la dirección de la web actual y una la de la nueva. Si la nueva falla la comprobación, deja de darse." pie="El DNS reparte respuestas: sirve para probar una versión con pocos usuarios." >}}

{{< sabias titulo="¿Por qué se llama Route 53?" fuente="AWS · Amazon Route 53 FAQs" url="https://aws.amazon.com/route53/faqs/" >}}
El nombre juega con dos ideas: el **puerto 53**, por el que viajan las consultas DNS, y las carreteras americanas como la mítica *Route 66*. Route 53 es además uno de los pocos servicios de AWS con un compromiso de disponibilidad del **100 %**: cada zona se reparte entre cuatro servidores de nombres en dominios de primer nivel distintos (`.com`, `.net`, `.org`, `.co.uk`) para que la caída de uno no la deje sin respuesta.
{{< /sabias >}}

## 7. DNS híbrido

Cuando la oficina y la VPC se conecten por VPN (UD06), cada lado querrá resolver los nombres del otro. Route 53 Resolver lo hace con **puntos de enlace**:

- **De entrada**: dos IP dentro de la VPC a las que el DNS de la oficina reenvía las consultas de `taquilla.internal`.
- **De salida** con **reglas de reenvío**: las consultas de `oficina.lan` desde la VPC se envían al DNS de la oficina.

Cuestan unos 0,125 $ por hora y por interfaz 💶, así que en el laboratorio basta con entender el esquema; la alternativa libre es un pequeño servidor `unbound` o `dnsmasq` en una instancia.

{{< caso titulo="Facebook desaparece de Internet seis horas (2021)" fuente="Wikipedia · 2021 Facebook outage" url="https://en.wikipedia.org/wiki/2021_Facebook_outage" >}}
El 4 de octubre de 2021, un cambio de configuración retiró las rutas BGP hacia los servidores DNS de Facebook. Los servidores seguían encendidos, pero nadie en el mundo podía llegar a ellos: Facebook, Instagram y WhatsApp dejaron de resolver. Peor aún, las herramientas internas también dependían de ese DNS, y los técnicos tuvieron que ir en persona a los centros de datos. Dos lecciones: el DNS es un **punto único de fallo** si no se reparte bien, y las herramientas de recuperación no deben depender de lo que intentan arreglar.
{{< /caso >}}

## Autoevaluación

{{< quiz >}}
- q: "¿En qué dirección está el resolvedor DNS de una VPC 10.20.0.0/16?"
  options: ["10.20.0.1", "10.20.0.2", "10.20.255.255", "8.8.8.8"]
  answer: 1
  explain: "El resolvedor de la VPC está en la base del rango más 2 (y en 169.254.169.253)."
- q: "Quieres que la cima de tu dominio apunte a un balanceador de AWS. ¿Qué registro usas?"
  options: ["CNAME", "Alias A", "MX", "TXT"]
  answer: 1
  explain: "Un CNAME no puede estar en la cima; el alias sí, y sus consultas son gratuitas."
- q: "Una zona privada taquilla.internal no responde desde una instancia. ¿Qué compruebas primero?"
  options: ["El TTL", "Que la zona esté asociada a la VPC de la instancia y que enableDnsSupport esté activo", "Que la instancia tenga IP pública", "El registro SOA"]
  answer: 1
  explain: "Las zonas privadas solo responden en las VPC asociadas y con el resolvedor activo."
- q: "¿Qué ocurre si el registro NS de delegación en la zona padre no coincide con los servidores de la subzona?"
  options: ["Nada", "La subzona deja de resolver (delegación rota)", "Se usa el SOA", "Route 53 lo corrige solo"]
  answer: 1
  explain: "Los resolvedores siguen la delegación de la padre; si apunta a servidores que no conocen la subzona, no hay respuesta."
- q: "Vas a cambiar mañana la IP de un servicio con TTL de 86 400 s. ¿Qué deberías haber hecho?"
  options: ["Nada", "Bajar el TTL unos días antes", "Subir el TTL", "Borrar el registro"]
  answer: 1
  explain: "Los resolvedores pueden guardar la respuesta vieja hasta un día; el TTL se baja con antelación."
{{< /quiz >}}

## Vídeos y recursos para aprender desde cero

{{< recurso tipo="Docs" titulo="¿Qué es Amazon Route 53?" autor="AWS" url="https://docs.aws.amazon.com/es_es/Route53/latest/DeveloperGuide/Welcome.html" desc="Guía oficial en español: zonas, registros y comprobaciones de estado." >}}
{{< recurso tipo="Docs" titulo="DNS en la VPC" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/userguide/vpc-dns.html" desc="El resolvedor, los atributos DNS y las opciones DHCP." >}}
{{< recurso tipo="Interactivo" titulo="How DNS Works" autor="DNSimple" url="https://howdns.works/" desc="Cómic que explica la resolución paso a paso." >}}
{{< recurso tipo="Docs" titulo="Zona .internal (ICANN)" autor="ICANN" url="https://www.icann.org/en/board-activities-and-meetings/materials/approved-resolutions-special-meeting-of-the-icann-board-29-07-2024-en" desc="Resolución que reserva .internal para redes privadas." >}}

> [!TIP]
> **Ponte a prueba.** ¿Has terminado la unidad? Intenta ganar la medalla en el [juego](/ud02-dns/ud02-juego/): quiz, parejas y caza de errores.

## Referencias

- AWS. *Amazon Route 53 Developer Guide*.
- RFC 1034 y RFC 1035. *Domain Names*.
- Cloudflare. *Understanding How Facebook Disappeared from the Internet* (2021).
