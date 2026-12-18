---
title: "UD01 · Prácticas"
weight: 2
bookToc: true
---

# UD01 · Prácticas

{{< ra "RA1:a,b" >}}

| Práctica | Tipo | Nivel | Horas | CE principales |
|---|---|---|--:|---|
| [1.1 El plan de direcciones](#práctica-11--el-plan-de-direcciones) | Guiada | ●○○ | 1 | RA1: a |
| [1.2 Una VPC a mano en la consola](#práctica-12--una-vpc-a-mano-en-la-consola) | Guiada | ●○○ | 2 | RA1: a |
| [1.3 La misma VPC con OpenTofu](#práctica-13--la-misma-vpc-con-opentofu) | Guiada | ●●○ | 1,5 | RA1: a · RA4: d |
| [1.4 Reglas por función](#práctica-14--reglas-por-función) | Guiada | ●●○ | 2 | RA1: b · RA4: a |
| [Tarea del proyecto · La red de producción](#tarea-del-proyecto--la-red-de-producción) | Proyecto | ●●○ | 0,5 | RA1: a, b |
| **Total** | | | **7 h** | |

## Preparación

Inicia el laboratorio (**Start Lab**), espera a que el punto se ponga verde y copia las credenciales de **AWS Details** en `~/.aws/credentials` de `red-lab`, como se explica en el [entorno de trabajo](/guia/entorno/). Comprueba:

```bash
aws sts get-caller-identity
aws ec2 describe-availability-zones --query 'AvailabilityZones[].ZoneName' --output text
mkdir -p ~/red-taquilla-$USER && cd ~/red-taquilla-$USER && git init
```

---

## Práctica 1.1 · El plan de direcciones

{{< practica num="1.1" tipo="Guiada" duracion="1 h" nivel="1" ra="RA1: a" entorno="Papel o editor · ipcalc" entrega="sí" >}}

#### Objetivo

Diseñar el direccionamiento de las redes de TaquillaAlacant sin solapamientos y con sitio para crecer.

#### Desarrollo

{{% steps %}}

1. **Instala `ipcalc`** en `red-lab` (`sudo apt install -y ipcalc`) y comprueba el rango de la VPC:

    ```bash
    ipcalc 10.20.0.0/16
    ipcalc 10.20.10.0/24
    ```

2. **Completa la tabla** en `ud01/plan.md` de tu repositorio, con todas las subredes de la VPC de producción en dos zonas: nombre, capa, zona, CIDR, primera y última dirección útil (recuerda las 5 reservadas) y número de direcciones útiles.

3. **Tercera zona.** La empresa quiere poder añadir una zona `c` el año que viene. ¿Qué rangos tendría cada capa? Compruébalo con `cidrsubnet` en la consola de OpenTofu:

    ```bash
    tofu console
    > cidrsubnet("10.20.0.0/16", 8, 12)
    ```

4. **Detecta solapamientos.** Un compañero propone `10.20.128.0/17` para la VPC de servicios compartidos y `192.168.0.0/16` para la VPN. Explica qué problema causa cada propuesta con las redes del plan.

5. **Contenedores.** Si el año que viene se despliegan contenedores que necesitan una IP por contenedor (unas 1500), ¿qué tamaño de subred reservarías y en qué parte del `/16` sin romper el plan?

{{% /steps %}}

#### Comprobación

- [ ] La tabla tiene 6 subredes en dos zonas y 3 más previstas para la zona c.
- [ ] Ninguna red del plan se solapa con otra (compruébalo con `ipcalc` o `python3 -c "import ipaddress; ..."`).
- [ ] Las dos propuestas del paso 4 están razonadas.

#### Ampliación

Escribe un script en Python con el módulo `ipaddress` que reciba la lista de redes del plan y avise si dos se solapan (`red1.overlaps(red2)`).

---

## Práctica 1.2 · Una VPC a mano en la consola

{{< practica num="1.2" tipo="Guiada" duracion="2 h" nivel="1" ra="RA1: a" entorno="Consola de AWS · Learner Lab" entrega="sí" >}}

#### Objetivo

Crear pieza a pieza una VPC con una subred pública y una privada, y comprobar qué hace a cada una «pública».

#### Desarrollo

{{% steps %}}

1. **La VPC.** En **VPC → Your VPCs → Create VPC**, elige **VPC only**, nombre `ta-<alumno>-manual`, CIDR `10.21.0.0/16`. Edita después sus opciones y activa **DNS hostnames**.

    > [!NOTE]
    > Usa `10.21.0.0/16` y no el rango de producción: esta VPC es de pruebas y la borrarás al terminar.

2. **Dos subredes** en `us-east-1a`: `ta-<alumno>-manual-publica` (`10.21.0.0/24`) y `ta-<alumno>-manual-privada` (`10.21.10.0/24`).

3. **Puerta de enlace a Internet.** Crea `ta-<alumno>-manual-igw` y **asóciala** a la VPC (*Actions → Attach to VPC*).

4. **Tabla de rutas pública.** Crea `ta-<alumno>-manual-rt-publica`, añade `0.0.0.0/0 → igw-…` y asóciala a la subred pública. La privada se queda con la tabla principal, que solo tiene la ruta `local`.

5. **Dos instancias.** Lanza dos `t3.micro` con la AMI de Debian 13, el par de claves `vockey` y un grupo de seguridad `ta-<alumno>-sg-prueba` que permita SSH desde **tu IP** (*My IP*) y todo el tráfico ICMP desde `10.21.0.0/16`:

    - `publica-1` en la subred pública, **con** IP pública.
    - `privada-1` en la subred privada, **sin** IP pública.

6. **Comprueba los caminos.** Desde `red-lab`:

    ```bash
    chmod 600 ~/labsuser.pem
    ssh -i ~/labsuser.pem admin@<IP-pública-de-publica-1>
    # ya dentro de publica-1:
    ping -c3 <IP-privada-de-privada-1>
    ip route
    curl -s http://169.254.169.254/ ; echo   # ¿qué ocurre? (pista: IMDSv2)
    ```

7. **El experimento clave.** Quita la asociación de la subred pública con su tabla de rutas. ¿Sigue funcionando tu SSH? Vuelve a asociarla. Ahora asocia la subred **privada** a la tabla pública y dale una IP elástica temporal a `privada-1` (*Elastic IPs → Allocate → Associate*): ¿puedes entrar por SSH? Libera la IP elástica después 💶.

{{% /steps %}}

#### Comprobación

- [ ] Captura del mapa de recursos de la VPC (pestaña **Resource map**) con las dos subredes, sus tablas y la IGW.
- [ ] Explicación, en tus palabras, de las tres condiciones para que una instancia sea accesible desde Internet, con lo que observaste en el paso 7.

#### Errores habituales

- **`Connection timed out` por SSH.** Falta la ruta a la IGW, la IP pública o la regla de tu IP en el grupo de seguridad (tu IP puede cambiar si vas del instituto a casa).
- **`Permission denied (publickey)`.** El usuario de las AMI de Debian es `admin`, no `ubuntu` ni `ec2-user`.

#### Limpieza

Termina las dos instancias, libera la IP elástica si te queda alguna y borra la VPC `ta-<alumno>-manual` (*Delete VPC* borra también sus subredes, tablas e IGW).

---

## Práctica 1.3 · La misma VPC con OpenTofu

{{< practica num="1.3" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA1: a · RA4: d" entorno="OpenTofu · AWS CLI" entrega="sí" >}}

#### Objetivo

Describir como código la VPC de producción con sus tres capas en dos zonas, desplegarla y comprobar que coincide con el plan.

#### Desarrollo

{{% steps %}}

1. **Estructura del repositorio.**

    ```text
    red-taquilla-<alumno>/
    ├── modulos/red/main.tf
    └── ud01/
        ├── versiones.tf
        ├── main.tf
        └── seguridad.tf      (práctica 1.4)
    ```

    {{< descarga "recursos/taquilla-red/base/versiones.tf" >}}
    {{< descarga "recursos/taquilla-red/modulos/red/main.tf" >}}
    {{< descarga "recursos/taquilla-red/ud01/main.tf" >}}

    Añade un `.gitignore` con `.terraform/`, `*.tfstate*` y `*.tfvars`.

2. **Lee el módulo** antes de usarlo: ¿cómo calcula los CIDR? ¿Por qué `map_public_ip_on_launch` es `false` en todas las subredes? ¿Qué tabla recibe cada capa?

3. **Despliega.**

    ```bash
    cd ud01
    export TF_VAR_alumno=<alumno>
    tofu init
    tofu plan -out red.plan     # cuenta los recursos que va a crear
    tofu apply red.plan
    tofu output subredes
    ```

4. **Comprueba con la CLI** que la red coincide con tu plan de la práctica 1.1:

    ```bash
    VPC=$(tofu output -raw vpc_id)
    aws ec2 describe-subnets --filters Name=vpc-id,Values=$VPC \
      --query 'Subnets[].[Tags[?Key==`Name`]|[0].Value,CidrBlock,AvailabilityZone,AvailableIpAddressCount]' \
      --output table
    aws ec2 describe-route-tables --filters Name=vpc-id,Values=$VPC \
      --query 'RouteTables[].[Tags[?Key==`Name`]|[0].Value,Routes[].DestinationCidrBlock|join(`,`,@)]' --output table
    ```

5. **Deriva.** Añade a mano, en la consola, una ruta cualquiera a la tabla de datos (por ejemplo, `0.0.0.0/0` a la IGW). Ejecuta `tofu plan`: OpenTofu detecta el cambio y propone deshacerlo. Aplica para volver al estado descrito en el código.

6. **Sube el código** (sin el estado) a tu repositorio.

{{% /steps %}}

#### Comprobación

- [ ] `tofu plan` justo después de aplicar dice `No changes`.
- [ ] La tabla de la CLI muestra 6 subredes con 251 direcciones libres cada una.
- [ ] La tabla de datos no tiene ninguna ruta además de `local`.

#### Errores habituales

- **`No valid credential sources found`.** Las credenciales del laboratorio caducan cuando se para la sesión: vuelve a copiarlas.
- **`UnauthorizedOperation` al crear algo.** El Learner Lab limita algunos servicios y tipos de instancia; revisa el mensaje y el [entorno de trabajo](/guia/entorno/).

---

## Práctica 1.4 · Reglas por función

{{< practica num="1.4" tipo="Guiada" duracion="2 h" nivel="2" ra="RA1: b · RA4: a" entorno="OpenTofu · SSH · bash" entrega="sí" >}}

#### Objetivo

Crear los grupos de seguridad del balanceador, la web y la base de datos encadenados entre sí, y una ACL de red que aísle la capa de datos, comprobando qué pasa y qué no.

#### Desarrollo

{{% steps %}}

1. **La matriz de flujos.** Antes de escribir reglas, rellena en `ud01/flujos.md` qué conexiones necesita la aplicación: origen, destino, protocolo, puerto y motivo. Todo lo que no esté en la matriz se prohíbe.

    | Origen | Destino | Protocolo/puerto | Motivo |
    |---|---|---|---|
    | Internet | Balanceador | TCP 80, 443 | Público de la web |
    | Balanceador | Web | TCP 80 | Reenvío de peticiones |
    | Web | Base de datos | TCP 5432 | Consultas |
    | Web | Internet | TCP 443 | Actualizaciones (por la NAT, UD03) |

2. **Las reglas como código.**

    {{< descarga "recursos/taquilla-red/ud01/seguridad.tf" >}}

    Compara cada regla con tu matriz. ¿Por qué la regla de la web usa `referenced_security_group_id` y no un CIDR? ¿Por qué se han quitado las reglas de salida por defecto?

3. **Aplica** (`tofu apply`) y lanza tres instancias de prueba `t3.micro` con Debian 13 y el par `vockey`: `alb-prueba` en una subred pública con IP pública y `sg-alb`, `web-1` en la de aplicación con `sg-web` y `db-1` en la de datos con `sg-db`. Para poder entrar temporalmente, añade a mano en la consola: entrada SSH desde tu IP en `sg-alb`, salida SSH de `sg-alb` hacia `sg-web` y `sg-db`, y entrada SSH desde `sg-alb` en `sg-web` y `sg-db` (en la UD03 eliminarás el SSH para siempre). Entra con reenvío del agente para saltar de una a otra:

    ```bash
    ssh-add ~/labsuser.pem
    ssh -A admin@<IP-pública-de-alb-prueba>
    ssh admin@<IP-privada-de-web-1>
    ```

4. **Pon servicios a escuchar.** Las subredes privadas aún no tienen salida a Internet, así que usa lo que ya trae la imagen:

    ```bash
    sudo python3 -m http.server 80 &      # en web-1
    sudo python3 -m http.server 5432 &    # en db-1
    ```

5. **Prueba la matriz.** Esta función intenta abrir una conexión TCP durante 3 segundos:

    ```bash
    prueba() { timeout 3 bash -c "</dev/tcp/$1/$2" 2>/dev/null && echo "$1:$2 abierto" || echo "$1:$2 sin respuesta o rechazado"; }
    ```

    Pruébala desde cada máquina y anota en una tabla el resultado de alb→web:80, alb→db:5432, web→db:5432, web→web:8080 y db→web:80. Solo deben funcionar las conexiones de la matriz.

6. **Filtrado frente a cerrado.** Desde `alb-prueba`, `bash -c "</dev/tcp/<ip-web-1>/80"` con el servidor parado devuelve enseguida `Connection refused` (el paquete llega y no hay nadie escuchando), mientras que un puerto que el grupo de seguridad no permite **se queda esperando** hasta el `timeout` (el paquete se descarta sin respuesta). Así distinguen los escáneres de puertos un puerto `closed` de uno `filtered`.

7. **La ACL como red de seguridad.** Simula un error grave: abre `sg-db` a `0.0.0.0/0` en el puerto 5432 y añade a `sg-alb` una salida al 5432 hacia `0.0.0.0/0`. Repite la prueba desde `alb-prueba` a `db-1`. La ACL de la capa de datos la frena aunque los dos grupos de seguridad estén mal. Deshaz el error.

{{% /steps %}}

#### Comprobación

- [ ] Tabla de pruebas con el resultado esperado y el obtenido de cada conexión.
- [ ] La ACL frena el error del paso 7.
- [ ] `ud01/flujos.md` y `ud01/seguridad.tf` en el repositorio.

#### Errores habituales

- **Todo falla tras aplicar la ACL.** Te has olvidado de la regla de salida a puertos efímeros: la ACL no tiene estado.
- **No conecta aunque las reglas estén bien.** El servicio no escucha (`ss -tlnp`) o te falta la regla de **salida** en el grupo de origen: estos grupos no tienen la salida abierta por defecto.

#### Limpieza

Termina las tres instancias y borra las reglas SSH manuales. Puedes destruir la red con `tofu destroy` y volver a crearla en la siguiente sesión en dos minutos.

---

## Tarea del proyecto · La red de producción

{{< practica num="P1" tipo="Proyecto" duracion="0,5 h" nivel="2" ra="RA1: a, b" entorno="Repositorio red-taquilla-<alumno>" entrega="sí" >}}

Deja en `ud01/` de tu repositorio:

1. `plan.md` con el plan de direcciones completo (prácticas 1.1 y la zona c prevista).
2. `flujos.md` con la matriz de flujos.
3. El código OpenTofu de la VPC, los grupos de seguridad y la ACL, que pase `tofu fmt -check` y `tofu validate`.
4. Un diagrama (Mermaid en el propio Markdown) de la red de producción con capas, zonas y filtros.

| Criterio | Peso |
|---|--:|
| Plan sin solapamientos y con crecimiento previsto | 30 % |
| Reglas mínimas, encadenadas por grupo y coherentes con la matriz | 40 % |
| Código limpio, validado y sin estado ni credenciales en Git | 20 % |
| Diagrama claro | 10 % |
