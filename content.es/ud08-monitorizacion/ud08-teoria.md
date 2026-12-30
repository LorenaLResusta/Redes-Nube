---
title: "UD08 · Teoría"
weight: 1
bookToc: true
---

# UD08 · Monitorización y automatización

## Resumen del tema

Monitorizar una red en la nube es responder a tres preguntas: **¿funciona?** (salud y conectividad), **¿quién habla con quién?** (flujos y accesos) y **¿quién ha cambiado qué?** (auditoría). El proveedor da las piezas: registros de flujo, métricas, alarmas y el registro de cada llamada a la API. Y como la red es código, también se puede **auditar con código**, en cada cambio y sin esperar a que alguien se acuerde.

{{< ra "RA4:d,e" "RA1:e" >}}

> [!TIP]
> **Desde cero.** Piensa en el aparcamiento de un centro comercial. Las cámaras de la barrera anotan cada coche que entra y sale, con la hora y la matrícula, pero no lo que lleva dentro (**registros de flujo**). Los paneles «quedan 12 plazas» son las **métricas**, y la sirena cuando se llena es la **alarma**. El libro de mantenimiento, donde cada operario firma lo que ha tocado, es **CloudTrail**.

### Objetivos de aprendizaje

- Registrar y analizar el tráfico de la red con registros de flujo y consultas.
- Monitorizar la salud y la conectividad de los recursos de red con métricas y alarmas.
- Auditar los cambios y la configuración de la red de forma automática.

---

## 1. Registros de flujo

Un **registro de flujo** (*VPC Flow Log*) guarda un resumen de cada conversación IP que pasa por una VPC, una subred o una interfaz, cada 1 o 10 minutos:

```text
2 123456789012 eni-0a1b2c3d 203.0.113.7 10.20.0.15 51432 443 6 12 4210 1765000000 1765000060 ACCEPT OK
2 123456789012 eni-0a1b2c3d 198.51.100.9 10.20.10.37 40022 22 6 1 60 1765000000 1765000060 REJECT OK
```

| Campo | Ejemplo | Para qué |
|---|---|---|
| `srcaddr`, `dstaddr` | `198.51.100.9 → 10.20.10.37` | Quién con quién |
| `srcport`, `dstport`, `protocol` | `40022 → 22`, `6` (TCP) | Qué servicio |
| `packets`, `bytes` | `1`, `60` | Volumen (y coste) |
| `action` | `ACCEPT` / `REJECT` | Si lo dejaron pasar los grupos de seguridad y las ACL |
| Campos opcionales | `vpc-id`, `subnet-id`, `tcp-flags`, `pkt-srcaddr`, `flow-direction`, `traffic-path` | Más contexto (el origen real tras una NAT, por dónde salió) |

- Destinos: **S3** (barato, en Parquet, para analizar con **Athena**), **CloudWatch Logs** (para alarmas y búsquedas rápidas) o Firehose.
- **No** guardan el contenido de los paquetes ni las consultas al resolvedor DNS (para eso están los registros de consultas de Route 53 Resolver).
- El segundo ejemplo, repetido miles de veces desde muchas IP, es un **escaneo**: los registros lo muestran aunque el grupo de seguridad lo haya parado.

{{< ilustra id="ud08-flujo" alt="Un registro de flujo dice quién habló con quién, por qué puerto y si se aceptó o se rechazó. No guarda el contenido de la conversación." pie="Es la factura del teléfono: dice a quién se llamó, no lo que se dijo." >}}

### 1.1 Ver el contenido: réplica de tráfico

**VPC Traffic Mirroring** copia los paquetes **completos** de una interfaz hacia un sensor (Suricata, Zeek, un analizador comercial) por un túnel VXLAN. Es el equivalente al puerto espejo de un conmutador físico. Se usa de forma selectiva, porque duplica el tráfico.

## 2. Análisis de la configuración

| Herramienta | Pregunta que responde | Ejemplo |
|---|---|---|
| **Reachability Analyzer** | ¿Puede A llegar a B? ¿Qué lo impide? | «¿Llega el ALB a `web-1` por el 80?» → muestra cada salto o el componente que bloquea |
| **Network Access Analyzer** | ¿Qué caminos existen que no deberían? | «¿Hay alguna ruta desde Internet hasta la capa de datos?» |
| **AWS Config** | ¿Cumple cada recurso una regla, y desde cuándo no? | «Ningún grupo de seguridad con el 22 abierto a `0.0.0.0/0`» |

Estas herramientas analizan la **configuración** (rutas, grupos, ACL), sin enviar paquetes. Son la forma de demostrar a un auditor que la capa de datos es inalcanzable.

## 3. Métricas y alarmas de red

**CloudWatch** recoge métricas de cada servicio. Las más útiles para la red:

| Servicio | Métrica | Alarma típica |
|---|---|---|
| ALB | `UnHealthyHostCount`, `HTTPCode_ELB_5XX_Count`, `TargetResponseTime` | Algún servidor enfermo; errores 5xx; latencia p95 > 1 s |
| NAT gestionada | `ErrorPortAllocation`, `PacketsDropCount`, `BytesOutToDestination` | Se agotan los puertos de traducción; picos de coste |
| Site-to-Site VPN | `TunnelState`, `TunnelDataIn/Out` | Un túnel caído |
| Route 53 | `HealthCheckStatus` (solo en `us-east-1`) | La web no responde desde fuera |
| CloudFront | `5xxErrorRate`, `CacheHitRate` | Errores del origen; la caché deja de funcionar |
| EC2 (agente) | CPU, red, `StatusCheckFailed` | Instancia NAT, VPN o cortafuegos caída |
| Registros | **Filtros de métricas** sobre CloudWatch Logs | Más de 100 `REJECT` por minuto en los registros de flujo |

Una **alarma** compara una métrica con un umbral durante varios periodos y cambia de estado (`OK`, `ALARM`, `INSUFFICIENT_DATA`). Al cambiar, publica en un tema de **SNS**, que avisa por correo, SMS o a otro programa (Mattermost, una función que bloquea una IP…).

> [!IMPORTANT]
> Una buena alarma avisa de algo que **requiere acción**. Si salta cada día sin consecuencias, la gente deja de leerla, y la que importa pasará desapercibida.

## 4. Auditoría de cambios: CloudTrail

**CloudTrail** registra cada llamada a la API de AWS: quién (usuario o rol), cuándo, desde qué IP, qué acción (`AuthorizeSecurityGroupIngress`, `CreateRoute`, `DeleteFlowLogs`…) y con qué parámetros. Es la respuesta a «¿quién abrió el puerto 22 el viernes a las 23:00?». Los últimos 90 días se consultan gratis en el **historial de eventos**; para guardarlos más tiempo se crea un *trail* hacia S3.

## 5. Automatizar la seguridad de la red

El currículo pide autorización, autenticación y auditoría **mediante automatización**. En este curso has usado las cuatro formas:

| Forma | Ejemplo del curso | Ventaja |
|---|---|---|
| **Plantillas declarativas** | OpenTofu: la red, los grupos, las políticas | Revisión en Git, `plan` antes de aplicar, se detecta la deriva |
| **Línea de órdenes** | `aws ec2 describe-security-group-rules …` | Comprobaciones rápidas y scripts |
| **API / SDK** | El script de auditoría con **boto3** | Lógica a medida, se integra en la CI |
| **Servicios de cumplimiento** | AWS Config, Security Hub | Evaluación continua y gestionada |

Lo ideal es combinarlas: el código de la red pasa por un **pipeline** que ejecuta `tofu plan`, un analizador de seguridad de plantillas (Trivy, Checkov) y el script de auditoría, y no se aplica si hay hallazgos graves.

{{< sabias titulo="Los registros de flujo nacieron en los routers" fuente="Wikipedia · NetFlow" url="https://es.wikipedia.org/wiki/NetFlow" >}}
La idea de resumir cada conversación en una línea (origen, destino, puertos, bytes) la popularizó Cisco con **NetFlow** en 1996, y después se estandarizó como **IPFIX** (RFC 7011). Los registros de flujo de la nube son exactamente lo mismo, pero generados por el hipervisor en lugar de por un router, y por eso no se puede «saltar» la captura.
{{< /sabias >}}

{{< caso titulo="Target, 2013: las alarmas sonaron y nadie actuó" fuente="Wikipedia · Target data breach" url="https://en.wikipedia.org/wiki/2013_Target_data_breach" >}}
Los atacantes robaron los datos de unos 40 millones de tarjetas de la cadena Target entrando por la red de un proveedor de climatización. El sistema de detección de la empresa **generó alertas** cuando se instaló el *malware* y cuando empezaron a salir datos, pero el equipo que las recibía no las investigó a tiempo. Monitorizar no es solo tener alarmas: es que cada alarma tenga un **responsable** y un **procedimiento**.
{{< /caso >}}

## Autoevaluación

{{< quiz >}}
- q: "¿Qué NO aparece en un registro de flujo de la VPC?"
  options: ["La IP de origen", "El puerto de destino", "El contenido de la petición HTTP", "Si se aceptó o rechazó"]
  answer: 2
  explain: "Los registros de flujo resumen la conversación; para el contenido hace falta réplica de tráfico."
- q: "Quieres demostrar que no existe ningún camino desde Internet hasta la capa de datos. ¿Qué usas?"
  options: ["CloudTrail", "Network Access Analyzer", "Una alarma de CPU", "CloudFront"]
  answer: 1
  explain: "Network Access Analyzer busca caminos que no deberían existir analizando la configuración."
- q: "Alguien abrió el puerto 22 de un grupo el viernes por la noche. ¿Dónde averiguas quién fue?"
  options: ["En los registros de flujo", "En CloudTrail", "En las métricas del ALB", "En Route 53"]
  answer: 1
  explain: "CloudTrail registra cada llamada a la API con su autor."
- q: "¿Qué alarma te avisa de que un servidor web del balanceador está fallando?"
  options: ["HTTPCode_ELB_5XX_Count > 0 durante 1 día", "UnHealthyHostCount >= 1 durante 2 periodos", "CacheHitRate", "BytesOutToDestination"]
  answer: 1
  explain: "UnHealthyHostCount cuenta los destinos que no pasan la comprobación de estado."
- q: "¿Qué ventaja tiene ejecutar la auditoría en un pipeline frente a revisarla a mano cada mes?"
  options: ["Ninguna", "Detecta el problema en el mismo cambio que lo introduce y puede impedir que se aplique", "Es más bonita", "No necesita permisos"]
  answer: 1
  explain: "La automatización revisa cada cambio, siempre igual, y puede bloquear los que incumplen la política."
{{< /quiz >}}

## Vídeos y recursos para aprender desde cero

{{< recurso tipo="Docs" titulo="Registros de flujo de VPC" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/userguide/flow-logs.html" desc="Campos, destinos y ejemplos de registros." >}}
{{< recurso tipo="Docs" titulo="Consultar registros de flujo con Athena" autor="AWS" url="https://docs.aws.amazon.com/es_es/athena/latest/ug/vpc-flow-logs.html" desc="Tablas, particiones y consultas de ejemplo." >}}
{{< recurso tipo="Docs" titulo="Reachability Analyzer" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/reachability/what-is-reachability-analyzer.html" desc="Comprobar la conectividad entre dos recursos sin enviar paquetes." >}}
{{< recurso tipo="Docs" titulo="Alarmas de CloudWatch" autor="AWS" url="https://docs.aws.amazon.com/es_es/AmazonCloudWatch/latest/monitoring/AlarmThatSendsEmail.html" desc="Umbrales, periodos y notificaciones con SNS." >}}
{{< recurso tipo="Docs" titulo="Boto3: cliente de EC2" autor="AWS" url="https://boto3.amazonaws.com/v1/documentation/api/latest/reference/services/ec2.html" desc="Todas las operaciones de red desde Python." >}}

> [!TIP]
> **Ponte a prueba.** ¿Has terminado la unidad? Intenta ganar la medalla en el [juego](/ud08-monitorizacion/ud08-juego/): quiz, parejas y caza de errores.

## Referencias

- AWS. *Logging IP traffic using VPC Flow Logs*.
- RFC 7011. *Specification of the IP Flow Information Export (IPFIX) Protocol*.
- AWS. *AWS CloudTrail User Guide*.
