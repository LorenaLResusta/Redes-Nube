---
title: "UD04 · Prácticas"
weight: 2
bookToc: true
---

# UD04 · Prácticas

{{< ra "RA2:a,c" >}}

| Práctica | Tipo | Nivel | Horas | CE principales |
|---|---|---|--:|---|
| [4.1 Un balanceador con reglas](#práctica-41--un-balanceador-con-reglas) | Guiada | ●○○ | 2 | RA2: a |
| [4.2 Autoescalado bajo carga](#práctica-42--autoescalado-bajo-carga) | Guiada | ●●○ | 2 | RA2: a |
| [4.3 Escalado vertical y balanceador de red con IP fija](#práctica-43--escalado-vertical-y-balanceador-de-red-con-ip-fija) | Guiada | ●●○ | 1,5 | RA2: a |
| [4.4 CloudFront delante del balanceador](#práctica-44--cloudfront-delante-del-balanceador) | Guiada | ●●○ | 2 | RA2: c |
| [Tarea del proyecto · Preparados para las Hogueras](#tarea-del-proyecto--preparados-para-las-hogueras) | Proyecto | ●●● | 0,5 | RA2: a, c |
| **Total** | | | **8 h** | |

## Preparación

Necesitas la red de la UD01, sus grupos de seguridad y **salida a Internet** de la capa de aplicación (la instancia NAT de la UD03, que es la opción barata). Los servidores web instalan nginx al arrancar: sin salida, nunca estarán sanos.

```bash
cd ud01 && tofu apply          # red + grupos de seguridad
# arranca nat-a y comprueba que rt-app tiene 0.0.0.0/0 hacia su interfaz
sudo apt install -y apache2-utils    # ab, para las pruebas de carga
```

---

## Práctica 4.1 · Un balanceador con reglas

{{< practica num="4.1" tipo="Guiada" duracion="2 h" nivel="1" ra="RA2: a" entorno="OpenTofu · Application Load Balancer · curl" entrega="sí" >}}

#### Objetivo

Publicar la web con un balanceador de aplicación en dos zonas, con reglas que respondan, redirijan o reenvíen según la ruta, y comprobar qué hace cuando un servidor falla.

#### Desarrollo

{{% steps %}}

1. **El código.** Copia en `ud01/` el fichero del balanceador y el *user data* de los servidores (el `.tf` lo lee con `filebase64`):

    {{< descarga "recursos/taquilla-red/ud04/web-escalable.tf" >}}
    {{< descarga "recursos/taquilla-red/base/web.sh" >}}

    Antes de aplicar, localiza: el oyente, las dos reglas y su prioridad, el grupo de destino y su comprobación de estado, y en qué subredes vive cada pieza.

2. **Aplica** y espera a que los destinos estén sanos:

    ```bash
    tofu apply
    TG=$(aws elbv2 describe-target-groups --names ta-$TF_VAR_alumno-tg-web --query 'TargetGroups[0].TargetGroupArn' --output text)
    watch -n5 "aws elbv2 describe-target-health --target-group-arn $TG --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State]' --output text"
    ```

3. **El reparto.**

    ```bash
    URL=$(tofu output -raw url_alb)
    for i in $(seq 1 10); do curl -s $URL/ | grep -o 'i-[0-9a-f]*'; done | sort | uniq -c
    ```

4. **Las reglas.**

    ```bash
    curl -si $URL/admin/panel | head -1         # 403 sin tocar los servidores
    curl -si $URL/venta/abono | grep -i '^location'
    curl -si $URL/entradas/ | head -1
    ```

5. **Añade una regla por cabecera.** En el código, una regla de prioridad 30 que, si la petición trae la cabecera `X-Canal: taquilla-fisica`, devuelva una respuesta fija `200` con el texto «Canal de taquilla». Pruébala con `curl -H 'X-Canal: taquilla-fisica' $URL/`.

6. **Un servidor enferma.** Entra en un servidor con Session Manager y borra `/var/www/html/salud`. Mide cuánto tarda en salir del grupo (estado `unhealthy`) y comprueba que el reparto del paso 3 ya solo da un identificador. ¿Qué hace el grupo de autoescalado con él poco después?

7. **¿Quién soy?** En un servidor, `sudo tail -f /var/log/nginx/access.log` mientras haces peticiones. La IP de origen es la del **balanceador**. Configura nginx para registrar también `$http_x_forwarded_for` y comprueba que aparece tu IP real.

{{% /steps %}}

#### Comprobación

- [ ] El reparto alterna entre servidores de las dos zonas.
- [ ] Las tres reglas (`/admin`, `/venta`, cabecera) responden como se espera.
- [ ] Tiempo medido de salida del servidor enfermo, comparado con *intervalo × umbral*.

#### Errores habituales

- **Los destinos siguen `unhealthy` para siempre.** Los servidores no tienen salida a Internet y nginx no llegó a instalarse, o `sg-web` no admite el puerto 80 desde `sg-alb`.
- **`502 Bad Gateway`.** El grupo de destino está vacío o todos los servidores están caídos.

---

## Práctica 4.2 · Autoescalado bajo carga

{{< practica num="4.2" tipo="Guiada" duracion="2 h" nivel="2" ra="RA2: a" entorno="Auto Scaling · CloudWatch · ab" entrega="sí" >}}

#### Objetivo

Comprobar cómo el grupo de autoescalado añade servidores cuando sube la carga y los quita cuando baja, y añadir una acción programada para un evento conocido.

#### Desarrollo

{{% steps %}}

1. **Lee la política** del código: seguimiento de objetivo con la CPU media al 50 %. ¿Qué alarmas de CloudWatch ha creado sola? (`aws cloudwatch describe-alarms --query 'MetricAlarms[].AlarmName'`).

2. **Genera carga de CPU.** Los servidores web son tan ligeros que `ab` apenas los despierta, así que simula una aplicación pesada en todos los servidores del grupo a la vez, con Run Command:

    ```bash
    aws ssm send-command --document-name AWS-RunShellScript \
      --targets Key=tag:aws:autoscaling:groupName,Values=ta-$TF_VAR_alumno-asg-web \
      --parameters 'commands=["for i in $(seq $(nproc)); do timeout 900 sh -c \"while :; do :; done\" & done"]'
    ```

    Al mismo tiempo, lanza tráfico real desde `red-lab`: `ab -n 20000 -c 50 $URL/`.

3. **Observa el escalado.**

    ```bash
    watch -n15 "aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names ta-$TF_VAR_alumno-asg-web \
      --query 'AutoScalingGroups[0].Instances[].[InstanceId,AvailabilityZone,LifecycleState,HealthStatus]' --output table"
    ```

    Anota la hora en que la CPU supera el 50 %, la hora en que salta la alarma y la hora en que la nueva instancia está sana en el balanceador. ¿Cuántos minutos pasan en total? ¿Por qué?

4. **Vuelta a la calma.** Cuando acaba la carga (15 minutos), el grupo reduce instancias. ¿Cuánto tarda en reducir comparado con lo que tardó en crecer? ¿Por qué AWS es más prudente al reducir?

5. **La venta de las Hogueras.** Crea una acción programada que suba el mínimo a 4 a una hora concreta (dentro de 10 minutos) y otra que lo baje a 2 una hora después:

    ```bash
    aws autoscaling put-scheduled-update-group-action --auto-scaling-group-name ta-$TF_VAR_alumno-asg-web \
      --scheduled-action-name hogueras-inicio --start-time "$(date -u -d '+10 min' +%Y-%m-%dT%H:%M:00Z)" \
      --min-size 4 --desired-capacity 4
    ```

6. **Política alternativa.** Cambia en el código la métrica a `ALBRequestCountPerTarget` con objetivo de 500 peticiones por servidor (necesitas `resource_label`). ¿Por qué esta métrica representa mejor la carga de una web que la CPU?

{{% /steps %}}

#### Comprobación

- [ ] Captura del grupo con 3 o 4 instancias durante la carga y su historial de actividad.
- [ ] Línea de tiempo del escalado (carga → alarma → instancia sana) con su explicación.
- [ ] La acción programada se ejecutó a su hora.

#### Errores habituales

- **El grupo no crece.** La alarma necesita varios periodos seguidos por encima del objetivo: espera. Si la CPU no sube, comprueba que Run Command se ejecutó (`aws ssm list-command-invocations`).
- **Crece hasta 4 y se queda ahí.** Es el máximo que has puesto: el laboratorio limita las instancias simultáneas.

---

## Práctica 4.3 · Escalado vertical y balanceador de red con IP fija

{{< practica num="4.3" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA2: a" entorno="Plantillas de lanzamiento · Network Load Balancer · IP elásticas" entrega="sí" >}}

#### Objetivo

Cambiar el tamaño de los servidores sin cortar el servicio y publicar un servicio interno con un balanceador de red que tenga una IP pública fija por zona.

#### Desarrollo

{{% steps %}}

1. **Escalado vertical sin parada.** Cambia `tipo_instancia` a `t3.small` y aplica. La plantilla de lanzamiento crea una versión nueva, pero las instancias en marcha no cambian. Lanza una **sustitución progresiva**:

    ```bash
    aws autoscaling start-instance-refresh --auto-scaling-group-name ta-$TF_VAR_alumno-asg-web
    ```

    Mientras dura, deja este bucle en otra terminal y cuenta los errores:

    ```bash
    while :; do curl -s -o /dev/null -w '%{http_code}\n' $URL/; sleep 0.5; done | uniq -c
    ```

2. **Vertical en una sola instancia.** Compáralo con el método clásico en `db-1`: para la instancia, cambia el tipo (*Instance settings → Change instance type*) y arráncala. ¿Cuánto tiempo estuvo sin servicio? ¿Mantuvo su IP privada?

3. **El servicio de la pasarela de pago.** Un banco solo acepta llamadas desde IP conocidas y, a la vez, quiere poder llamar a TaquillaAlacant a una IP fija. Reserva **dos IP elásticas** y crea un balanceador de red:

    ```hcl
    resource "aws_eip" "nlb" {
      count  = 2
      domain = "vpc"
    }

    resource "aws_lb" "pagos" {
      name               = "ta-${var.alumno}-nlb"
      load_balancer_type = "network"
      security_groups    = [aws_security_group.alb.id]
      dynamic "subnet_mapping" {
        for_each = module.red.subredes["publica"]
        content {
          subnet_id     = subnet_mapping.value
          allocation_id = aws_eip.nlb[subnet_mapping.key].id
        }
      }
    }
    ```

    Añade un grupo de destino TCP 80 con el ASG como origen (`aws_autoscaling_attachment`) y un oyente TCP 80.

4. **Comprueba** que el nombre DNS del NLB resuelve **exactamente** a tus dos IP elásticas, y que el del ALB resuelve a IP que no controlas (repite `dig +short` del ALB al día siguiente).

5. **Capa 4 frente a capa 7.** Prueba `curl $NLB/admin/panel`. ¿Por qué ahora sí llega a los servidores?

{{% /steps %}}

#### Comprobación

- [ ] El bucle del paso 1 no muestra errores (o muy pocos) durante la sustitución.
- [ ] Tiempo sin servicio del cambio vertical de `db-1`.
- [ ] El NLB resuelve a tus dos IP elásticas.

#### Limpieza

Borra el NLB y **libera las dos IP elásticas** 💶. Vuelve a `t3.micro`.

---

## Práctica 4.4 · CloudFront delante del balanceador

{{< practica num="4.4" tipo="Guiada" duracion="2 h" nivel="2" ra="RA2: c" entorno="CloudFront · ALB · curl" entrega="sí" >}}

#### Objetivo

Configurar una distribución de CloudFront con el balanceador como origen, comportamientos distintos para el contenido estático y el dinámico, y cerrar el acceso directo al origen.

#### Desarrollo

{{% steps %}}

1. **La distribución.** En **CloudFront → Create distribution**:

    | Parámetro | Valor |
    |---|---|
    | Origen | El nombre DNS de tu ALB |
    | Protocolo hacia el origen | **HTTP only**, puerto 80 |
    | Cabecera personalizada hacia el origen | `X-Origen-Taquilla` = una cadena aleatoria (`openssl rand -hex 16`) |
    | Política de protocolo del cliente | **Redirect HTTP to HTTPS** |
    | Comportamiento por defecto | Política de caché `CachingDisabled`, petición al origen `AllViewer` |
    | Clase de precio | Solo Norteamérica y Europa |
    | WAF | No, por ahora (UD07) |

    El despliegue tarda unos minutos. Anota el nombre `dxxxx.cloudfront.net`: es el **punto de enlace** de la CDN.

2. **Un comportamiento para los carteles.** Añade el comportamiento `/carteles/*` con la política `CachingOptimized`.

3. **¿Acierto o fallo?**

    ```bash
    CF=https://dxxxx.cloudfront.net
    for i in 1 2 3; do curl -sI $CF/carteles/ | grep -iE '^(x-cache|age|x-amz-cf-pop)'; echo; done
    for i in 1 2 3; do curl -sI $CF/ | grep -iE '^(x-cache|age)'; echo; done
    ```

    `x-amz-cf-pop` dice qué ubicación perimetral te ha respondido. ¿Qué servidor aparece en la página de carteles en cada petición? ¿Y en la portada?

4. **El origen manda.** En los servidores, haz que nginx envíe `Cache-Control: max-age=30` en `/carteles/` (añade `location /carteles/ { add_header Cache-Control "max-age=30"; }` en el sitio por defecto y recarga). Lanza una sustitución del grupo o aplícalo con Run Command. Comprueba que ahora `Age` nunca pasa de 30.

5. **Invalidación.**

    ```bash
    aws cloudfront create-invalidation --distribution-id <ID> --paths '/carteles/*'
    ```

6. **Cierra el origen.**
    - En `sg-alb`, sustituye las reglas `0.0.0.0/0` del puerto 80 por la lista de prefijos gestionada de CloudFront:

        ```bash
        aws ec2 describe-managed-prefix-lists --filters Name=prefix-list-name,Values=com.amazonaws.global.cloudfront.origin-facing \
          --query 'PrefixLists[0].PrefixListId' --output text
        ```

    - Cambia la acción por defecto del oyente del ALB a una respuesta fija `403`, y añade una regla de prioridad 1 que reenvíe a `tg-web` solo si llega la cabecera `X-Origen-Taquilla` con tu valor secreto.

    Comprueba que `curl $URL/` (directo al ALB) ya no responde y que `curl $CF/` sí.

{{% /steps %}}

#### Comprobación

- [ ] `/carteles/` devuelve `Hit from cloudfront` a partir de la segunda petición y la portada siempre `Miss`.
- [ ] `Age` respeta el `max-age` del origen.
- [ ] El ALB rechaza las peticiones directas y CloudFront sigue funcionando.

#### Errores habituales

- **`502` o `504` desde CloudFront.** Has puesto HTTPS hacia el origen y el ALB no tiene certificado, o el grupo de seguridad del ALB aún no admite la lista de prefijos.
- **La lista de prefijos no cabe en el grupo.** Cuenta como muchas reglas: quita antes las reglas `0.0.0.0/0`.

#### Limpieza

Una distribución sin tráfico apenas cuesta, pero desactívala y bórrala al terminar el módulo.

---

## Tarea del proyecto · Preparados para las Hogueras

{{< practica num="P4" tipo="Proyecto" duracion="0,5 h" nivel="3" ra="RA2: a, c" entorno="Repositorio red-taquilla-<alumno>" entrega="sí" >}}

En `ud04/` de tu repositorio:

1. El código del ALB, el grupo de autoescalado con seguimiento por peticiones y una acción programada para la venta, y la distribución de CloudFront (`aws_cloudfront_distribution`) con los dos comportamientos y la cabecera secreta (como variable sensible, **nunca** escrita en el código).
2. `carga.md`: la prueba de carga con `ab` (peticiones por segundo, latencia p95, errores) con 2 servidores, con 4 y con CloudFront delante, y tus conclusiones.

| Criterio | Peso |
|---|--:|
| Balanceador, reglas y escalado completos desde código | 35 % |
| CDN con comportamientos correctos y origen cerrado | 35 % |
| Prueba de carga medida y explicada | 30 % |
