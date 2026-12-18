---
title: "UD03 · Prácticas"
weight: 2
bookToc: true
---

# UD03 · Prácticas

{{< ra "RA2:d,e,f" >}}

| Práctica | Tipo | Nivel | Horas | CE principales |
|---|---|---|--:|---|
| [3.1 IP fijas internas y externas](#práctica-31--ip-fijas-internas-y-externas) | Guiada | ●○○ | 1 | RA2: e |
| [3.2 La pasarela NAT gestionada](#práctica-32--la-pasarela-nat-gestionada) | Guiada | ●○○ | 1 | RA2: d |
| [3.3 Tu propia NAT con nftables](#práctica-33--tu-propia-nat-con-nftables) | Guiada | ●●○ | 1,5 | RA2: d |
| [3.4 Administrar sin puertos abiertos](#práctica-34--administrar-sin-puertos-abiertos) | Guiada | ●●○ | 1 | RA2: f |
| [Tarea del proyecto · Salida y administración](#tarea-del-proyecto--salida-y-administración) | Proyecto | ●●○ | 0,5 | RA2: d, e, f |
| **Total** | | | **5 h** | |

## Preparación

Despliega la red de la UD01 (`cd ud01 && tofu apply`). Comprueba que el perfil de instancia del laboratorio existe; lo usarás para que las instancias puedan hablar con Systems Manager:

```bash
aws iam get-instance-profile --instance-profile-name LabInstanceProfile --query 'InstanceProfile.Roles[].RoleName'
```

---

## Práctica 3.1 · IP fijas internas y externas

{{< practica num="3.1" tipo="Guiada" duracion="1 h" nivel="1" ra="RA2: e" entorno="EC2 · interfaces de red · IP elásticas" entrega="sí" >}}

#### Objetivo

Reservar direcciones IP estáticas internas y externas y comprobar qué ocurre con cada tipo de dirección al parar, arrancar y sustituir una instancia.

#### Desarrollo

{{% steps %}}

1. **Reserva de CIDR.** Reserva en la subred de datos de la zona a el trozo `10.20.20.0/28` para direcciones asignadas a mano:

    ```bash
    SUB=$(aws ec2 describe-subnets --filters Name=tag:Name,Values=ta-$TF_VAR_alumno-prod-datos-a \
      --query 'Subnets[0].SubnetId' --output text)
    aws ec2 create-subnet-cidr-reservation --subnet-id $SUB \
      --cidr 10.20.20.0/28 --reservation-type explicit --description "IP fijas de servicios"
    ```

    Lanza una instancia en esa subred sin elegir IP: ¿qué dirección recibe? Termínala.

2. **Interfaz con IP fija.** Crea una ENI `ta-<alumno>-eni-db` en esa subred con IP `10.20.20.10` y el grupo `sg-db`. Lanza `db-1` adjuntándole esa interfaz como principal.

3. **Una IP que sobrevive a la instancia.** La interfaz principal de una instancia no se puede separar, pero una secundaria sí. Lanza `db-2` en la misma subred. Crea una **segunda** ENI con IP `10.20.20.11`, adjúntala a `db-1`, comprueba que el sistema la configura (`ip -br addr`), sepárala y adjúntala a `db-2`. Desde otra instancia, `ping 10.20.20.11` sigue respondiendo: la IP ha pasado a otra máquina sin tocar ningún registro DNS.

4. **IP pública frente a elástica.** Lanza `pub-1` en una subred pública con IP pública automática. Anota la IP, para la instancia, arráncala y vuelve a mirarla. Ahora reserva una **IP elástica**, asóciala a `pub-1`, para y arranca: ¿cambia?

5. **El coste de las IP.** Lista todas las IPv4 públicas de tu cuenta y calcula su coste mensual:

    ```bash
    aws ec2 describe-addresses --query 'Addresses[].[PublicIp,AssociationId]' --output table
    aws ec2 describe-network-interfaces \
      --query 'NetworkInterfaces[?Association.PublicIp].[Association.PublicIp,Description]' --output table
    ```

{{% /steps %}}

#### Comprobación

- [ ] Tabla con cada tipo de dirección y lo que ocurrió al parar y arrancar.
- [ ] Prueba de que la IP `10.20.20.11` pasó de `db-1` a `db-2`.
- [ ] Cálculo del coste de las IP públicas de tu cuenta.

#### Limpieza

Termina `pub-1` y `db-2`, **libera la IP elástica** 💶 y borra la ENI secundaria. Deja `db-1` con su IP fija `10.20.20.10`, que es la del registro `db.taquilla.internal`.

---

## Práctica 3.2 · La pasarela NAT gestionada

{{< practica num="3.2" tipo="Guiada" duracion="1 h" nivel="1" ra="RA2: d" entorno="OpenTofu · NAT gateway · curl" entrega="sí" >}}

#### Objetivo

Dar salida a Internet a la capa de aplicación con una pasarela NAT gestionada y comprobar que todas las instancias salen con la misma IP pública.

#### Desarrollo

{{% steps %}}

1. **Activa la NAT** en el módulo: en `ud01/main.tf`, cambia `nat = "ninguno"` por `nat = "gestionado"`. Ejecuta `tofu plan` y lee qué recursos añade (IP elástica, NAT y una ruta). Aplica. La NAT tarda un par de minutos en estar disponible 💶.

2. **Dos servidores privados** `web-1` y `web-2` en las subredes de aplicación de las zonas a y b, sin IP pública, con `sg-web` y el perfil `LabInstanceProfile`. Entra en ellos a través del bastión de la UD02.

3. **¿Con qué IP salgo?**

    ```bash
    curl -s https://checkip.amazonaws.com    # en web-1 y en web-2
    ```

    Compara con la IP elástica de la NAT. ¿Por qué `web-2`, en la zona b, sale por una NAT de la zona a? ¿Qué pasaría si cayera la zona a?

4. **Desde fuera no se entra.** Intenta conectar desde `red-lab` a la IP pública de la NAT en el puerto 80. ¿Qué ocurre?

5. **Métricas.** Genera tráfico desde `web-1` (`sudo apt-get update && sudo apt-get download linux-image-amd64` o varias veces `curl -o /dev/null https://deb.debian.org/debian/dists/trixie/main/Contents-amd64.gz`) y mira en CloudWatch las métricas de la NAT `BytesOutToDestination` y `ActiveConnectionCount`. Calcula cuánto costaría procesar 1 TB al mes con la tarifa de la teoría.

{{% /steps %}}

#### Comprobación

- [ ] Los dos servidores devuelven la IP elástica de la NAT.
- [ ] Respuesta razonada a la pregunta de la caída de la zona a.
- [ ] Captura de las métricas y cálculo del coste.

#### Limpieza

Vuelve a poner `nat = "ninguno"` y aplica: **la NAT gestionada es lo más caro de esta unidad** 💶. No la dejes encendida entre sesiones.

---

## Práctica 3.3 · Tu propia NAT con nftables

{{< practica num="3.3" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA2: d" entorno="Debian 13 · nftables · tcpdump" entrega="sí" >}}

#### Objetivo

Montar una instancia NAT que, además de traducir direcciones, filtre qué puede salir y registre lo que descarta.

#### Desarrollo

{{% steps %}}

1. **Lee el script** antes de usarlo: ¿qué activa `ip_forward`? ¿Qué hace `masquerade`? ¿Qué puertos pueden salir y por qué los demás se descartan?

    {{< descarga "recursos/taquilla-red/ud03/nat-instancia.sh" >}}

2. **Lanza `nat-a`**: Debian 13, `t3.micro`, subred pública de la zona a, IP pública automática, un grupo `sg-nat` que permita **todo el tráfico desde `10.20.0.0/16`** y nada desde Internet, perfil `LabInstanceProfile` y el script como *user data*.

3. **Desactiva la comprobación de origen/destino**:

    ```bash
    aws ec2 modify-instance-attribute --instance-id <id-nat-a> --no-source-dest-check
    ```

4. **La ruta.** En la tabla `rt-app`, añade `0.0.0.0/0` hacia la **interfaz** de `nat-a` (si quedó la ruta de la NAT gestionada, sustitúyela).

5. **Prueba** desde `web-1`:

    ```bash
    curl -s https://checkip.amazonaws.com     # la IP pública de nat-a
    sudo apt-get update                        # sale por 80/443
    timeout 5 bash -c "</dev/tcp/1.1.1.1/22" || echo "SSH saliente bloqueado"
    ```

6. **Mira la traducción** en `nat-a` mientras repites el `curl`:

    ```bash
    sudo tcpdump -ni any 'tcp port 443' -c 8
    sudo nft list ruleset
    sudo journalctl -k -g nat-descartado -n 5
    sudo conntrack -L 2>/dev/null | head || sudo cat /proc/net/nf_conntrack | head
    ```

    En `tcpdump` verás cada paquete dos veces: con el origen `10.20.10.x` al entrar y con el origen de `nat-a` al salir.

7. **Lista de destinos permitidos (reto corto).** Cambia la regla para que el puerto 443 solo pueda salir hacia los servidores de Debian y de la pasarela de pago (usa un *set* de nftables con las IP de `deb.debian.org`, por ejemplo). ¿Qué problema tiene filtrar por IP destinos que usan CDN?

{{% /steps %}}

#### Comprobación

- [ ] `web-1` sale con la IP de `nat-a` y el SSH saliente queda bloqueado y registrado.
- [ ] Captura de `tcpdump` con la traducción de la dirección de origen.
- [ ] Tabla comparativa NAT gestionada / instancia NAT para TaquillaAlacant (coste, disponibilidad, filtrado, mantenimiento) con tu recomendación.

#### Errores habituales

- **No sale nada y el contador de la regla `masquerade` está a cero.** Falta desactivar la comprobación de origen/destino o la ruta apunta a otra cosa.
- **Funciona `ping` pero no `curl`.** Mira el registro de descartados: el puerto no está en la lista de permitidos.

---

## Práctica 3.4 · Administrar sin puertos abiertos

{{< practica num="3.4" tipo="Guiada" duracion="1 h" nivel="2" ra="RA2: f" entorno="Systems Manager · Session Manager · EC2 Instance Connect Endpoint" entrega="sí" >}}

#### Objetivo

Eliminar el bastión y todas las reglas SSH, y administrar los servidores privados con un canal que no expone ningún puerto, controlado y auditado con IAM.

#### Desarrollo

{{% steps %}}

1. **El agente.** Las AMI de Debian no traen el agente de Systems Manager. Instálalo en `web-1` (sale a Internet por tu NAT):

    ```bash
    curl -fsSLo /tmp/ssm.deb https://s3.amazonaws.com/ec2-downloads-windows/SSMAgent/latest/debian_amd64/amazon-ssm-agent.deb
    sudo apt install -y /tmp/ssm.deb && systemctl status amazon-ssm-agent --no-pager
    ```

    Para las siguientes instancias, añade esas dos líneas a su *user data*.

2. **¿Lo ve Systems Manager?** Desde `red-lab`:

    ```bash
    aws ssm describe-instance-information --query 'InstanceInformationList[].[InstanceId,PingStatus,PlatformName]' --output table
    ```

3. **Entra sin SSH.**

    ```bash
    aws ssm start-session --target <id-web-1>
    ```

    Ya dentro: `whoami`, `ss -tlnp`. ¿Qué conexión mantiene abierta el agente y hacia dónde?

4. **Reenvío de puertos.** Llega desde `red-lab` al servidor web privado como si estuviera en tu equipo:

    ```bash
    aws ssm start-session --target <id-web-1> \
      --document-name AWS-StartPortForwardingSession \
      --parameters '{"portNumber":["80"],"localPortNumber":["8080"]}'
    # en otra terminal:
    curl -s http://localhost:8080/
    ```

5. **Cierra todo.** Borra las reglas SSH manuales de los grupos de seguridad y termina el bastión. Comprueba que sigues entrando con Session Manager.

6. **Auditoría.** En **Systems Manager → Session Manager → Session history** localiza tus sesiones: quién, cuándo, desde dónde.

7. **Alternativa: EC2 Instance Connect Endpoint.** Si en tu laboratorio Session Manager no está disponible, crea un punto de enlace de Instance Connect en una subred de aplicación (gratuito) y entra con:

    ```bash
    aws ec2-instance-connect ssh --instance-id <id-web-1> --connection-type eice --os-user admin
    ```

    En este caso, `sg-web` necesita permitir el 22 **solo desde el grupo del punto de enlace**.

{{% /steps %}}

#### Comprobación

- [ ] Ningún grupo de seguridad de la VPC tiene el puerto 22 abierto a una IP (compruébalo con la consulta de abajo).
- [ ] Captura de una sesión y del reenvío de puertos funcionando.

```bash
aws ec2 describe-security-group-rules \
  --query 'SecurityGroupRules[?FromPort==`22` && CidrIpv4!=null].[GroupId,CidrIpv4]' --output table
```

#### Errores habituales

- **La instancia no aparece en Systems Manager.** Le falta el perfil `LabInstanceProfile`, el agente o salida HTTPS (por la NAT o, en la UD05, por puntos de enlace).
- **`SessionManagerPlugin is not found`.** Instala el plugin en `red-lab` como indica el [entorno de trabajo](/guia/entorno/).

---

## Tarea del proyecto · Salida y administración

{{< practica num="P3" tipo="Proyecto" duracion="0,5 h" nivel="2" ra="RA2: d, e, f" entorno="Repositorio red-taquilla-<alumno>" entrega="sí" >}}

En `ud03/` de tu repositorio:

1. Una ampliación del módulo `red/` que admita `nat = "instancia"` y cree la instancia NAT con su script, la comprobación de origen/destino desactivada y la ruta hacia su interfaz.
2. `direcciones.md`: qué recursos de TaquillaAlacant tienen IP pública, cuáles IP privada fija y cuáles automática, con el coste mensual de las IPv4 públicas.
3. `nat.md`: la comparativa de la práctica 3.3 y la recomendación para producción y para el laboratorio.

| Criterio | Peso |
|---|--:|
| La NAT por instancia se crea entera desde código | 40 % |
| Direccionamiento justificado y mínimo de IP públicas | 30 % |
| Comparativa con costes reales y recomendación razonada | 30 % |
