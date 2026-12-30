---
title: "UD05 · Teoría"
weight: 1
bookToc: true
---

# UD05 · Interconexión y acceso privado

## Resumen del tema

Las empresas no tienen una VPC, tienen muchas: producción, pruebas, servicios compartidos, una por equipo o por cliente. Hay que conectarlas **solo donde haga falta** y sin solapar direcciones. Y aunque S3 o Systems Manager son servicios «de Internet», un servidor privado puede llegar a ellos por la red interna del proveedor, sin NAT, sin IP pública y con una política que impide sacar datos hacia buckets ajenos.

{{< ra "RA1:d" "RA3:a" "RA4:a" >}}

> [!TIP]
> **Desde cero.** Dos edificios de la misma empresa pueden comunicarse por la calle (Internet) o con una **pasarela cubierta** entre ellos (emparejamiento). Si hay diez edificios, en lugar de 45 pasarelas se construye un **vestíbulo central** al que se conectan todos (Transit Gateway). Y si dentro del edificio hay una ventanilla del banco, ya no hace falta salir a la calle para ir al banco: eso es un **punto de enlace**.

### Objetivos de aprendizaje

- Conectar redes virtuales con emparejamiento y entender sus límites.
- Diseñar topologías con concentradores de tránsito y redes compartidas.
- Acceder a servicios de la nube de forma privada con puntos de enlace.
- Limitar los accesos según su origen y su destino con políticas de punto de enlace y de recurso.

---

## 1. Emparejamiento de VPC (*peering*)

Un **emparejamiento** une dos VPC (de la misma o de distinta cuenta, de la misma o de distinta región) para que sus recursos se comuniquen por IP privadas, por la red troncal del proveedor.

| Paso | Dónde |
|---|---|
| 1. Una VPC **solicita** el emparejamiento | VPC solicitante |
| 2. La otra lo **acepta** | VPC aceptante |
| 3. Rutas hacia el rango del otro lado, apuntando a `pcx-…` | **En las dos** VPC |
| 4. Grupos de seguridad que admitan el tráfico del otro lado | En las dos |
| 5. (Opcional) Resolución DNS de nombres privados del otro lado | Opción del emparejamiento |

{{< ilustra id="ud05-no-transitivo" alt="La red A está emparejada con B, y B con C. Pero A no llega a C pasando por B: hace falta otro emparejamiento o una pasarela de tránsito." pie="A habla con B y B con C, pero A no llega a C a través de B." >}}

### 1.1 Límites que condicionan el diseño

- **Sin solapamiento**: los rangos de las dos VPC no pueden coincidir en nada.
- **No es transitivo**: si A está emparejada con B y B con C, A **no** llega a C a través de B. Hay que emparejar A con C.
- **Sin enrutamiento de borde**: A no puede usar la NAT, la VPN o la IGW de B.
- En la misma región, un grupo de seguridad puede **referenciar** un grupo de la VPC emparejada.
- El tráfico por emparejamiento es gratuito dentro de la misma zona y se paga entre zonas y entre regiones.

Con *n* VPC, una malla completa necesita *n(n−1)/2* emparejamientos: 3 VPC son 3, pero 10 VPC son 45, y cada una con sus rutas.

## 2. Concentradores de tránsito: Transit Gateway

Un **Transit Gateway** (TGW) es un router regional gestionado al que se conectan VPC, VPN y enlaces dedicados (**adjuntos**). Cada adjunto se asocia a una **tabla de rutas del TGW**, y con varias tablas se separan entornos: producción y pruebas llegan a los servicios compartidos, pero no entre sí.

```mermaid
flowchart TB
    TGW{{Transit Gateway}}
    P[VPC producción<br/>10.20.0.0/16] --- TGW
    C[VPC compartida<br/>10.30.0.0/16] --- TGW
    T[VPC pruebas<br/>10.40.0.0/16] --- TGW
    O[Oficina<br/>VPN] --- TGW
```

| | Emparejamiento | Transit Gateway |
|---|---|---|
| Topología | Malla punto a punto | Estrella |
| Transitivo | No | Sí, controlado con tablas de rutas |
| Comparte VPN y enlaces dedicados | No | Sí |
| Coste | Solo el tráfico entre zonas | ~0,05 $/h por adjunto + 0,02 $/GB 💶 |
| Cuándo | Pocas VPC | Muchas VPC o red híbrida |

En otros proveedores: Azure Virtual WAN y *hub-and-spoke* con VNet peering, Google Cloud Network Connectivity Center.

## 3. Redes compartidas

Con **AWS Resource Access Manager** (RAM), una cuenta central (el equipo de redes) crea la VPC y **comparte sus subredes** con otras cuentas. Cada equipo lanza sus recursos en esas subredes, pero no puede tocar rutas, ACL ni puertas de enlace. Ventajas: menos VPC, menos emparejamientos y un único equipo responsable de la red. En Google Cloud se llama *Shared VPC*.

## 4. Puntos de enlace: llegar a los servicios sin Internet

Sin puntos de enlace, un servidor privado que sube una copia a S3 sale por la NAT (💶 por GB) y por Internet. Con ellos, el tráfico no abandona la red del proveedor.

| | **De pasarela** (*gateway endpoint*) | **De interfaz** (*interface endpoint*, PrivateLink) |
|---|---|---|
| Servicios | Solo **S3** y **DynamoDB** | Casi todos (SSM, ECR, CloudWatch, Secrets Manager…) y servicios de terceros |
| Cómo funciona | Una **ruta** en las tablas elegidas hacia una **lista de prefijos** del servicio | Una **interfaz de red** con IP privada en cada subred elegida |
| DNS | El nombre público de siempre | Nombre DNS privado que sustituye al público dentro de la VPC |
| Filtrado | Política de punto de enlace | Política de punto de enlace + **grupo de seguridad** |
| Coste | **Gratis** | ~0,01 $/h por zona + 0,01 $/GB 💶 |

**PrivateLink** sirve también para publicar **tus** servicios a otras VPC o clientes, detrás de un balanceador de red, sin emparejar redes ni exponer rangos: el cliente solo ve una IP de su propia subred.

{{< ilustra id="ud05-endpoint" alt="Dos caminos de un servidor a S3. Sin punto de enlace, el tráfico pasa por la NAT, que se paga por giga. Con un punto de enlace va directo por dentro de la red del proveedor." pie="El punto de enlace evita salir y evita pagar la NAT." >}}

> [!NOTE]
> Para que Session Manager funcione en una subred **sin NAT** hacen falta tres puntos de enlace de interfaz: `ssm`, `ssmmessages` y `ec2messages`. Es la forma habitual de administrar subredes aisladas.

## 5. Políticas: quién puede usar qué

Los puntos de enlace añaden un punto de control **por origen y destino**:

| Política | Se aplica en | Ejemplo |
|---|---|---|
| **De punto de enlace** | El punto de enlace | «Por aquí solo se puede llegar a los buckets de TaquillaAlacant» (evita sacar datos a buckets ajenos) |
| **De recurso** (bucket) | El bucket | «Solo se aceptan peticiones que lleguen por el punto de enlace `vpce-…`» |
| **De identidad** (IAM) | El usuario o rol | «Este rol puede escribir en `copias/`» |

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "SoloDesdeLaVPC",
    "Effect": "Deny",
    "Principal": "*",
    "Action": "s3:*",
    "Resource": ["arn:aws:s3:::ta-copias-XXXX", "arn:aws:s3:::ta-copias-XXXX/*"],
    "Condition": {"StringNotEquals": {"aws:SourceVpce": "vpce-0abc123"}}
  }]
}
```

Combinadas, las dos políticas cierran el círculo: los servidores solo hablan con buckets de la empresa y los buckets de copias solo aceptan peticiones desde la red de la empresa.

> [!WARNING]
> Una denegación por `aws:SourceVpce` en el bucket también te deja **a ti** fuera desde la consola. Prueba siempre con un bucket de prácticas y deja una excepción para tu rol de administración.

{{< sabias titulo="El tráfico entre regiones no pasa por Internet" fuente="AWS · Global Infrastructure" url="https://aws.amazon.com/about-aws/global-infrastructure/global-network/" >}}
El tráfico entre regiones por emparejamiento o Transit Gateway no viaja por Internet, sino por la red privada de fibra del proveedor, que incluye cables submarinos propios o compartidos. AWS afirma que todo el tráfico entre sus centros de datos va **cifrado** en la capa física antes de salir de sus instalaciones. Por eso es más predecible en latencia que Internet.
{{< /sabias >}}

{{< caso titulo="Buckets abiertos: datos expuestos sin «hackear» nada" fuente="UpGuard · Data leaks research" url="https://www.upguard.com/breaches" >}}
Durante años, investigadores de seguridad han encontrado buckets de S3 abiertos con datos de millones de personas: censos electorales, historiales médicos, credenciales. No hubo ataque: bastaba con conocer el nombre. AWS bloquea hoy el acceso público por defecto, pero el patrón de defensa sigue siendo el mismo: **denegar todo lo que no venga de la red y de las identidades de la empresa**, con políticas de punto de enlace y de recurso como las de esta unidad.
{{< /caso >}}

## Autoevaluación

{{< quiz >}}
- q: "Producción está emparejada con compartida, y compartida con pruebas. ¿Llega producción a pruebas?"
  options: ["Sí, a través de compartida", "No: el emparejamiento no es transitivo", "Solo por DNS", "Solo con IPv6"]
  answer: 1
  explain: "Habría que emparejar producción con pruebas o usar un Transit Gateway."
- q: "¿Qué punto de enlace es gratuito y sirve para S3?"
  options: ["De interfaz", "De pasarela", "Ninguno", "PrivateLink"]
  answer: 1
  explain: "Los de pasarela (S3 y DynamoDB) son una ruta hacia una lista de prefijos y no cuestan nada."
- q: "Quieres que el bucket de copias solo acepte peticiones que lleguen por tu punto de enlace. ¿Qué usas?"
  options: ["Una ACL de red", "Una política de bucket con la condición aws:SourceVpce", "Un grupo de seguridad", "Un registro DNS"]
  answer: 1
  explain: "La política de recurso con aws:SourceVpce deniega todo lo que no llegue por ese punto de enlace."
- q: "Tienes 12 VPC que deben hablar entre ellas y con la oficina. ¿Qué eliges?"
  options: ["66 emparejamientos", "Un Transit Gateway", "Una IGW compartida", "Puntos de enlace de pasarela"]
  answer: 1
  explain: "Con muchas VPC y VPN, la estrella del Transit Gateway simplifica rutas y gestión."
- q: "¿Qué necesita Session Manager en una subred sin NAT?"
  options: ["Una IP pública", "Puntos de enlace de interfaz para ssm, ssmmessages y ec2messages", "Un emparejamiento", "Un bastión"]
  answer: 1
  explain: "El agente necesita llegar a esos tres servicios, y sin NAT solo puede hacerlo por PrivateLink."
{{< /quiz >}}

## Vídeos y recursos para aprender desde cero

{{< recurso tipo="Docs" titulo="Emparejamiento de VPC" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/peering/what-is-vpc-peering.html" desc="Funcionamiento, configuraciones admitidas y no admitidas." >}}
{{< recurso tipo="Docs" titulo="AWS PrivateLink y puntos de enlace" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/privatelink/what-is-privatelink.html" desc="Puntos de enlace de interfaz y de pasarela, y servicios propios." >}}
{{< recurso tipo="Docs" titulo="Transit Gateway" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/tgw/what-is-transit-gateway.html" desc="Adjuntos, tablas de rutas y escenarios de diseño." >}}
{{< recurso tipo="Docs" titulo="Building a Scalable and Secure Multi-VPC Network" autor="AWS Whitepapers" url="https://docs.aws.amazon.com/whitepapers/latest/building-scalable-secure-multi-vpc-network-infrastructure/welcome.html" desc="Guía de diseño con muchas VPC, en inglés." >}}

> [!TIP]
> **Ponte a prueba.** ¿Has terminado la unidad? Intenta ganar la medalla en el [juego](/ud05-interconexion/ud05-juego/): quiz, parejas y caza de errores.

## Referencias

- AWS. *Amazon VPC Peering Guide*.
- AWS. *Controlling access from VPC endpoints with bucket policies*.
- AWS. *Resource Access Manager User Guide*.
