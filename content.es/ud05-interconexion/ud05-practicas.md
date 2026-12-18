---
title: "UD05 · Prácticas"
weight: 2
bookToc: true
---

# UD05 · Prácticas

{{< ra "RA1:d" "RA3:a" "RA4:a" >}}

| Práctica | Tipo | Nivel | Horas | CE principales |
|---|---|---|--:|---|
| [5.1 Emparejar producción y servicios compartidos](#práctica-51--emparejar-producción-y-servicios-compartidos) | Guiada | ●●○ | 1,5 | RA3: a · RA1: d |
| [5.2 S3 sin salir de la red](#práctica-52--s3-sin-salir-de-la-red) | Guiada | ●●○ | 1,5 | RA1: d · RA4: a |
| [5.3 Puntos de enlace de interfaz](#práctica-53--puntos-de-enlace-de-interfaz) | Guiada | ●●○ | 1 | RA1: d |
| [5.4 Reto: tres VPC en estrella](#práctica-54--reto-tres-vpc-en-estrella) | Reto | ●●● | 1 | RA3: a |
| [Tarea del proyecto · Servicios compartidos y copias privadas](#tarea-del-proyecto--servicios-compartidos-y-copias-privadas) | Proyecto | ●●○ | 0,5 | RA1: d · RA3: a · RA4: a |
| **Total** | | | **5,5 h** | |

## Preparación

Despliega la red de producción con sus grupos de seguridad y la instancia NAT. Usarás dos servidores web en la capa de aplicación (los del grupo de autoescalado con `min_size = 1`, o dos instancias sueltas con `web.sh`).

---

## Práctica 5.1 · Emparejar producción y servicios compartidos

{{< practica num="5.1" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA3: a · RA1: d" entorno="OpenTofu · VPC peering · Prometheus node exporter" entrega="sí" >}}

#### Objetivo

Crear la VPC de servicios compartidos, emparejarla con producción y permitir solo el tráfico de monitorización, referenciando grupos de seguridad de la otra VPC.

#### Desarrollo

{{% steps %}}

1. **El código.** Copia en `ud01/`:

    {{< descarga "recursos/taquilla-red/ud05/compartida.tf" >}}

    Antes de aplicar, responde: ¿qué tablas de rutas reciben la ruta hacia el otro lado? ¿Por qué la capa pública de producción no la recibe? ¿Qué permite la opción `allow_remote_vpc_dns_resolution`?

2. **Aplica** y comprueba el estado del emparejamiento:

    ```bash
    aws ec2 describe-vpc-peering-connections \
      --query 'VpcPeeringConnections[].[VpcPeeringConnectionId,Status.Code,RequesterVpcInfo.CidrBlock,AccepterVpcInfo.CidrBlock]' --output table
    ```

3. **El servidor de monitorización.** Lanza `monitor-1` en la subred de aplicación de la VPC compartida, con `sg-monitor` y el perfil `LabInstanceProfile`. (Esta VPC no tiene NAT: entra en ella con un punto de enlace de Instance Connect o espera a la práctica 5.3.)

4. **El exportador.** En los servidores web de producción, instala `prometheus-node-exporter` (`sudo apt install -y prometheus-node-exporter`), que publica métricas en el puerto 9100.

5. **Prueba el camino.** Desde `monitor-1`:

    ```bash
    curl -s http://<ip-privada-web-1>:9100/metrics | grep ^node_load
    timeout 3 bash -c "</dev/tcp/<ip-privada-web-1>/80" || echo "80 bloqueado, como debe"
    traceroute -n <ip-privada-web-1>      # ¿cuántos saltos ves?
    ```

6. **No hay tránsito.** Desde `monitor-1`, intenta salir a Internet (`curl -s https://checkip.amazonaws.com`). Producción tiene NAT y hay emparejamiento: ¿por qué no puede usarla la VPC compartida? Añade, si quieres, la ruta `0.0.0.0/0 → pcx-…` en la VPC compartida y comprueba que tampoco funciona.

7. **Solapamiento.** Intenta (en la consola) emparejar producción con la VPC de pruebas `10.21.0.0/16` de la UD01 cambiada a `10.20.0.0/16`. ¿Qué error da?

{{% /steps %}}

#### Comprobación

- [ ] `monitor-1` lee las métricas del puerto 9100 y no llega al 80.
- [ ] Explicas con tus palabras por qué falla el paso 6.
- [ ] Las reglas de seguridad referencian grupos de la otra VPC, no rangos IP.

#### Errores habituales

- **Funciona en un sentido y no en el otro.** Falta la ruta de vuelta en la VPC del otro lado: el emparejamiento necesita rutas **en las dos**.
- **El grupo de la otra VPC no aparece al crear la regla.** Hay que escribir su identificador; la consola no siempre lo sugiere.

---

## Práctica 5.2 · S3 sin salir de la red

{{< practica num="5.2" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA1: d · RA4: a" entorno="S3 · punto de enlace de pasarela · políticas" entrega="sí" >}}

#### Objetivo

Hacer que las copias de seguridad lleguen a S3 por un punto de enlace de pasarela, limitar qué buckets se pueden usar por él y que el bucket solo acepte peticiones que lleguen por ese camino.

#### Desarrollo

{{% steps %}}

1. **El bucket de copias.**

    ```bash
    B=ta-$TF_VAR_alumno-copias-$(date +%s)
    aws s3 mb s3://$B && echo $B
    ```

2. **Antes del punto de enlace.** Desde `web-1`, sube un fichero y mira por dónde sale:

    ```bash
    dd if=/dev/urandom of=/tmp/copia.bin bs=1M count=50
    aws s3 cp /tmp/copia.bin s3://<bucket>/
    ip route get $(dig +short s3.amazonaws.com | head -1)
    ```

    El tráfico ha pasado por tu NAT (míralo con `tcpdump` en `nat-a`).

3. **El punto de enlace de pasarela.**

    ```hcl
    resource "aws_vpc_endpoint" "s3" {
      vpc_id            = module.red.vpc_id
      service_name      = "com.amazonaws.${var.region}.s3"
      vpc_endpoint_type = "Gateway"
      route_table_ids   = [module.red.tablas.app, module.red.tablas.datos]
      policy            = file("${path.module}/politica-punto-enlace.json")
    }
    ```

    {{< descarga "recursos/taquilla-red/ud05/politica-punto-enlace.json" >}}

    Sustituye `ALUMNO` por tu usuario y aplica. Mira la tabla `rt-app`: ¿qué ruta nueva aparece y hacia qué destino (`pl-…`)?

    ```bash
    aws ec2 describe-prefix-lists --query 'PrefixLists[?contains(PrefixListName,`s3`)]'
    ```

4. **Repite la subida.** Ahora `tcpdump` en `nat-a` no ve nada: el tráfico va directo. Incluso la capa de **datos**, que no tiene salida a Internet, puede subir copias.

5. **La política del punto de enlace en acción.** Desde `web-1`, intenta listar un bucket público que no sea tuyo (por ejemplo, `aws s3 ls s3://noaa-ghcn-pds/ --no-sign-request | head`). Se deniega: por este camino solo se llega a los buckets `ta-<alumno>-*`. Es la defensa contra la **exfiltración** de datos.

6. **La política del bucket.** Aplica al bucket esta política, con tu bucket, el identificador del punto de enlace y tu cuenta:

    {{< descarga "recursos/taquilla-red/ud05/politica-bucket.json" >}}

    ```bash
    aws s3api put-bucket-policy --bucket $B --policy file://politica-bucket.json
    ```

    Comprueba: desde `web-1` (por el punto de enlace) puedes subir y bajar; desde `red-lab` con las credenciales del laboratorio, también, gracias a la excepción del rol `voclabs`. Quita la excepción en una copia del fichero y entiende por qué la dejamos: sin ella, ni tú podrías gestionar el bucket fuera de la VPC.

{{% /steps %}}

#### Comprobación

- [ ] Captura de la ruta `pl-… → vpce-…` en las tablas de aplicación y datos.
- [ ] El acceso a un bucket ajeno por el punto de enlace se deniega.
- [ ] Una copia desde la capa de datos (sin Internet) llega al bucket.

#### Limpieza

Vacía y borra el bucket (`aws s3 rb s3://$B --force`). El punto de enlace de pasarela es gratuito: puedes dejarlo en el código del proyecto.

---

## Práctica 5.3 · Puntos de enlace de interfaz

{{< practica num="5.3" tipo="Guiada" duracion="1 h" nivel="2" ra="RA1: d" entorno="PrivateLink · Session Manager · DNS privado" entrega="sí" >}}

#### Objetivo

Administrar con Session Manager la VPC compartida, que no tiene NAT, creando los puntos de enlace de interfaz necesarios y comprobando cómo cambia la resolución DNS.

#### Desarrollo

{{% steps %}}

1. **Un grupo para los puntos de enlace** en la VPC compartida, `sg-vpce`, que admita TCP 443 desde `10.30.0.0/16`.

2. **Tres puntos de enlace** de interfaz 💶, en **una sola subred** de aplicación para ahorrar, con el DNS privado activado:

    ```hcl
    resource "aws_vpc_endpoint" "ssm" {
      for_each            = toset(["ssm", "ssmmessages", "ec2messages"])
      vpc_id              = module.compartida.vpc_id
      service_name        = "com.amazonaws.${var.region}.${each.key}"
      vpc_endpoint_type   = "Interface"
      subnet_ids          = [module.compartida.subredes["app"][0]]
      security_group_ids  = [aws_security_group.vpce.id]
      private_dns_enabled = true
    }
    ```

3. **La resolución cambia.** Desde `monitor-1` (por Instance Connect) y desde `red-lab`:

    ```bash
    dig +short ssm.us-east-1.amazonaws.com
    ```

    Dentro de la VPC, el nombre público resuelve a una IP **privada** de tu subred.

4. **El agente se conecta.** Instala el agente en `monitor-1` (con un paquete `.deb` copiado por S3 a través de un punto de enlace de pasarela en la VPC compartida, o con la AMI de Amazon Linux 2023, que ya lo trae). Comprueba con `aws ssm describe-instance-information` que aparece y entra con `aws ssm start-session`.

5. **Comparativa de costes.** Calcula al mes: tres puntos de enlace en dos zonas frente a una NAT gestionada en la VPC compartida. ¿Cuándo compensa cada opción?

{{% /steps %}}

#### Comprobación

- [ ] `dig` devuelve una IP privada dentro de la VPC y una pública fuera.
- [ ] Sesión abierta con Session Manager en una VPC sin salida a Internet.
- [ ] Cálculo de costes razonado.

#### Limpieza

Borra los tres puntos de enlace de interfaz al terminar 💶 (cuestan por hora aunque no se usen).

---

## Práctica 5.4 · Reto: tres VPC en estrella

{{< practica num="5.4" tipo="Reto" duracion="1 h" nivel="3" ra="RA3: a" entorno="Transit Gateway o emparejamientos · OpenTofu" entrega="sí" >}}

TaquillaAlacant añade una VPC de **pruebas** (`10.40.0.0/16`). Las reglas de la empresa:

- Producción y pruebas pueden llegar a servicios compartidos.
- Producción y pruebas **no** pueden hablar entre sí, nunca.
- Dentro de un año habrá también una VPC por cada festival grande (unas 8).

Entrega en `ud05/estrella.md`:

1. Dos diseños: malla de emparejamientos y Transit Gateway con **dos tablas de rutas** (una para los entornos, otra para compartida). Dibuja cada uno con Mermaid, con las rutas de cada tabla.
2. Cuántos emparejamientos y rutas necesitaría cada diseño con 11 VPC, y su coste mensual aproximado.
3. Despliega el diseño que puedas en el laboratorio: el Transit Gateway si tu cuenta lo permite 💶 (bórralo en cuanto termines), o los dos emparejamientos necesarios si no. Demuestra con pruebas de conexión que pruebas **no** llega a producción.

| Criterio | Peso |
|---|--:|
| Los dos diseños cumplen las reglas de aislamiento | 40 % |
| Cálculo de escala y coste | 30 % |
| Despliegue probado | 30 % |

---

## Tarea del proyecto · Servicios compartidos y copias privadas

{{< practica num="P5" tipo="Proyecto" duracion="0,5 h" nivel="2" ra="RA1: d · RA3: a · RA4: a" entorno="Repositorio red-taquilla-<alumno>" entrega="sí" >}}

En `ud05/` de tu repositorio:

1. El código de la VPC compartida, el emparejamiento, el punto de enlace de S3 con su política y el bucket de copias con su política (`aws_s3_bucket_policy`), generados sin copiar identificadores a mano.
2. `accesos.md`: tabla de **quién llega a qué y por dónde** (origen, destino, camino, control que lo permite y control que impide el resto).

| Criterio | Peso |
|---|--:|
| Emparejamiento con rutas y reglas mínimas | 35 % |
| Políticas de punto de enlace y de bucket coherentes y probadas | 40 % |
| Tabla de accesos completa | 25 % |
