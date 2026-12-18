---
title: "UD08 · Prácticas"
weight: 2
bookToc: true
---

# UD08 · Prácticas

{{< ra "RA4:d,e" "RA1:e" >}}

| Práctica | Tipo | Nivel | Horas | CE principales |
|---|---|---|--:|---|
| [8.1 Registros de flujo y Athena](#práctica-81--registros-de-flujo-y-athena) | Guiada | ●●○ | 1,5 | RA4: e · RA1: e |
| [8.2 Alarmas de salud y conectividad](#práctica-82--alarmas-de-salud-y-conectividad) | Guiada | ●●○ | 1,5 | RA4: e |
| [8.3 Auditoría automática con Python](#práctica-83--auditoría-automática-con-python) | Guiada | ●●○ | 1,5 | RA4: d |
| [Práctica final · La red de TaquillaAlacant desde cero](#práctica-final--la-red-de-taquillaalacant-desde-cero) | Proyecto | ●●● | 1 | RA1 – RA4 |
| **Total** | | | **5,5 h** | |

## Preparación

Despliega la red de producción con el balanceador y el grupo de autoescalado (`min_size = 1`) y la instancia NAT.

---

## Práctica 8.1 · Registros de flujo y Athena

{{< practica num="8.1" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA4: e · RA1: e" entorno="VPC Flow Logs · S3 · Athena" entrega="sí" >}}

#### Objetivo

Registrar todo el tráfico de la VPC de producción en S3 y responder con consultas SQL a preguntas de seguridad y de coste.

#### Desarrollo

{{% steps %}}

1. **El bucket y el registro de flujo.**

    ```hcl
    resource "aws_s3_bucket" "flujos" {
      bucket_prefix = "ta-${var.alumno}-flujos-"
      force_destroy = true
    }

    resource "aws_flow_log" "prod" {
      vpc_id                   = module.red.vpc_id
      traffic_type             = "ALL"
      log_destination_type     = "s3"
      log_destination          = aws_s3_bucket.flujos.arn
      max_aggregation_interval = 60
      destination_options {
        file_format                = "parquet"
        per_hour_partition         = true
        hive_compatible_partitions = true
      }
    }
    ```

    Aplica y espera unos 10 minutos a que lleguen los primeros ficheros (`aws s3 ls s3://<bucket>/ --recursive | head`).

2. **Genera tráfico de todo tipo**: visitas a la web, un `nmap -Pn -p 20-25,80,443,3389,5432 <ip-pública-de-la-NAT>` desde `red-lab` contra **tus** IP, descargas desde `web-1` por la NAT y, si la tienes, una conexión desde la oficina por la VPN.

3. **La tabla de Athena.** En **Athena**, elige un bucket para los resultados de las consultas y ejecuta la creación de la tabla (sustituye el bucket y la cuenta):

    {{< descarga "recursos/taquilla-red/ud08/flow-logs-athena.sql" >}}

4. **Responde con consultas** (las cinco del fichero y una tuya):
    1. ¿Qué IP han intentado conectar a puertos cerrados y a cuáles?
    2. ¿Qué puertos atacan más orígenes distintos desde fuera? ¿Aparece tu `nmap`?
    3. ¿Qué parejas de máquinas internas intercambian más datos?
    4. ¿Ha intentado salir a Internet algo de la capa de datos?
    5. ¿Cuántos MiB ha sacado cada servidor por la NAT? Calcula su coste con la tarifa de la UD03.
    6. **Tuya**: ¿cuántas peticiones han llegado al balanceador por hora?

5. **Reachability Analyzer.** Crea un análisis desde la IGW hasta `db-1` en el puerto 5432 y otro desde el ALB hasta un servidor web en el 80. Lee el resultado: ¿qué componente bloquea el primero? (Cada análisis cuesta 0,10 $ 💶.)

{{% /steps %}}

#### Comprobación

- [ ] Las seis consultas con su resultado y su interpretación en `ud08/flujos.md`.
- [ ] El escaneo del paso 2 aparece en los rechazos.
- [ ] Captura de los dos análisis de accesibilidad.

#### Errores habituales

- **La tabla está vacía.** Falta `MSCK REPAIR TABLE` para cargar las particiones, o la ruta `LOCATION` no coincide con la del bucket.
- **No llegan ficheros.** Los registros tardan hasta 10 minutos; comprueba en la VPC que el registro de flujo está `Active`.

---

## Práctica 8.2 · Alarmas de salud y conectividad

{{< practica num="8.2" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA4: e" entorno="CloudWatch · SNS · CloudWatch Logs" entrega="sí" >}}

#### Objetivo

Crear alarmas que avisen por correo de los problemas de la red que requieren actuar, y provocar cada uno para comprobar que avisan.

#### Desarrollo

{{% steps %}}

1. **El tema de avisos.** Crea un tema SNS `ta-<alumno>-avisos-red` y suscribe tu correo del instituto. Confirma la suscripción desde el correo.

2. **Cuatro alarmas** (en la consola o con `aws_cloudwatch_metric_alarm`):

    | Alarma | Métrica | Condición | Por qué |
    |---|---|---|---|
    | `web-servidor-enfermo` | `AWS/ApplicationELB` · `UnHealthyHostCount` (grupo `tg-web`) | ≥ 1 durante 2 periodos de 1 min | Un servidor falla la comprobación |
    | `web-errores-5xx` | `HTTPCode_ELB_5XX_Count` | > 10 en 5 min | Los clientes ven errores |
    | `nat-caida` | `AWS/EC2` · `StatusCheckFailed` de `nat-a` | ≥ 1 durante 2 min | Sin NAT, los servidores no se actualizan ni pagan |
    | `red-escaneo` | Filtro de métricas sobre los registros de flujo en CloudWatch Logs | > 100 `REJECT` por minuto | Alguien está escaneando |

    Para la cuarta, crea un **segundo** registro de flujo de la VPC hacia un grupo de CloudWatch Logs (`/taquilla/flujos`) con el rol `LabRole`, y un filtro de métricas con el patrón:

    ```text
    [version, account, eni, source, destination, srcport, destport, protocol, packets, bytes, windowstart, windowend, action="REJECT", flowlogstatus]
    ```

3. **Provoca cada alarma.**
    - Borra `/var/www/html/salud` en el servidor web (ponlo de nuevo después).
    - Para nginx en todos los servidores durante 5 minutos para generar 5xx.
    - Para `nat-a` (o usa `aws cloudwatch set-alarm-state` para simularla si no quieres tocarla).
    - Lanza un escaneo amplio con `nmap` contra **tus** IP públicas.

    Anota cuánto tarda en llegar cada correo y cuánto en volver a `OK`.

4. **Un panel.** Crea un panel de CloudWatch `ta-<alumno>-red` con las métricas del ALB (peticiones, latencia, 5xx), la NAT o `nat-a` (bytes) y el filtro de rechazos.

5. **Reflexión.** ¿Qué alarma sobraría en producción porque no lleva a ninguna acción? ¿Cuál falta? (Pista: el túnel VPN de la UD06.)

{{% /steps %}}

#### Comprobación

- [ ] Los cuatro correos recibidos, con la hora de la causa y la del aviso.
- [ ] Captura del panel durante una de las pruebas.

#### Limpieza

Las alarmas cuestan céntimos, pero los registros de CloudWatch Logs crecen: pon una retención de 3 días al grupo `/taquilla/flujos`.

---

## Práctica 8.3 · Auditoría automática con Python

{{< practica num="8.3" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA4: d" entorno="Python 3 · boto3 · AWS CLI · OpenTofu" entrega="sí" >}}

#### Objetivo

Auditar la configuración de la red con un programa que se pueda ejecutar en cualquier momento o en un pipeline, ampliarlo con una comprobación propia y corregir con código lo que encuentre.

#### Desarrollo

{{% steps %}}

1. **El script.**

    {{< descarga "recursos/taquilla-red/ud08/auditar_red.py" >}}

    Léelo: ¿qué comprueba cada función? ¿Por qué devuelve el código 1 si hay hallazgos graves?

2. **Ejecútalo** desde `red-lab`:

    ```bash
    python3 auditar_red.py
    python3 auditar_red.py --etiqueta Proyecto=TaquillaAlacant
    python3 auditar_red.py --json | jq '.[] | select(.gravedad=="ALTA")'
    echo "Código de salida: $?"
    ```

3. **Introduce errores a propósito** y comprueba que los detecta: abre el 22 a `0.0.0.0/0` en un grupo de prueba, reserva una IP elástica sin asociar y crea una VPC sin registro de flujo.

4. **Corrige con código**, no en la consola: cada hallazgo se arregla en tu código OpenTofu y se aplica. Vuelve a ejecutar el script hasta que no haya hallazgos graves.

5. **Tu comprobación.** Añade una función que revise una regla de la política de la UD07, por ejemplo:
    - que ninguna tabla de rutas de la capa de datos tenga `0.0.0.0/0`;
    - que todos los grupos de seguridad tengan descripción y etiqueta `Proyecto`;
    - que el bucket de copias tenga política con `aws:SourceVpce`.

6. **¿Quién lo hizo?** Busca en CloudTrail el evento que abrió el puerto 22 del paso 3:

    ```bash
    aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=AuthorizeSecurityGroupIngress \
      --max-results 5 --query 'Events[].[EventTime,Username,CloudTrailEvent]' --output text | head -c 1500
    ```

7. **En la CI (ampliación).** Si cursas también *Flujos de integración continua*, añade a tu repositorio un flujo que ejecute `tofu validate`, Trivy sobre el código (`trivy config .`) y el script de auditoría, y que falle si hay hallazgos graves.

{{% /steps %}}

#### Comprobación

- [ ] Salida del script antes y después de corregir.
- [ ] Tu función nueva, con una prueba de que detecta el problema.
- [ ] El evento de CloudTrail con el autor y la hora del cambio.

---

## Práctica final · La red de TaquillaAlacant desde cero

{{< practica num="PF" tipo="Proyecto" duracion="1 h" nivel="3" ra="RA1 – RA4" entorno="Repositorio red-taquilla-<alumno> · cuenta del laboratorio vacía" entrega="sí" >}}

Es la prueba de que tu red es **código** y no un conjunto de clics. Parte de una cuenta del laboratorio **sin recursos** (destruye todo antes) y, en una sesión:

1. **Despliega** desde tu repositorio, con `tofu apply`, la red completa: VPC de producción y compartida emparejadas, zona privada, NAT, balanceador y autoescalado, punto de enlace de S3, VPN hacia la oficina, inspección y registros de flujo. Mide cuánto tarda.
2. **Demuestra** que funciona con una batería de pruebas preparada (`pruebas.sh`): la web responde por CloudFront y no directamente, la capa de datos no sale a Internet, la oficina llega a la web por el túnel, los ataques del WAF devuelven 403, el script de auditoría no da hallazgos graves.
3. **Defiende** el diseño en 10 minutos ante el profesor: plan de direcciones, matriz de flujos, costes mensuales estimados con la [calculadora de AWS](https://calculator.aws/) y qué cambiarías para producción.
4. **Destruye** todo con `tofu destroy` y comprueba con el script de auditoría y la consola que no queda nada que cueste dinero.

| Criterio | Peso |
|---|--:|
| Despliegue completo desde código sin pasos manuales | 30 % |
| Batería de pruebas que demuestra cada requisito | 30 % |
| Defensa técnica y de costes | 30 % |
| Destrucción limpia | 10 % |

> [!TIP]
> Si algún servicio no está disponible en tu laboratorio, sustitúyelo por la variante libre de su unidad (instancia NAT, strongSwan, ModSecurity, Suricata) y explícalo en la defensa: saber elegir la alternativa también es parte del oficio.
