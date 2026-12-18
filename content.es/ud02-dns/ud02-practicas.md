---
title: "UD02 · Prácticas"
weight: 2
bookToc: true
---

# UD02 · Prácticas

{{< ra "RA1:c" "RA2:b" >}}

| Práctica | Tipo | Nivel | Horas | CE principales |
|---|---|---|--:|---|
| [2.1 La zona privada taquilla.internal](#práctica-21--la-zona-privada-taquillainternal) | Guiada | ●○○ | 1,5 | RA1: c |
| [2.2 Zona pública, subzona y delegación](#práctica-22--zona-pública-subzona-y-delegación) | Guiada | ●●○ | 1,5 | RA2: b |
| [2.3 Reparto ponderado y comprobaciones de estado](#práctica-23--reparto-ponderado-y-comprobaciones-de-estado) | Guiada | ●●○ | 1,5 | RA2: b |
| [Tarea del proyecto · Los nombres de TaquillaAlacant](#tarea-del-proyecto--los-nombres-de-taquillaalacant) | Proyecto | ●●○ | 0,5 | RA1: c · RA2: b |
| **Total** | | | **5 h** | |

## Preparación

Vuelve a desplegar la red de la UD01 si la destruiste (`cd ud01 && tofu apply`) y crea la carpeta `ud02/` en tu repositorio. Necesitarás un bastión temporal para entrar en las instancias privadas: una `t3.micro` en una subred pública con IP pública y SSH abierto solo a tu IP. En la UD03 lo sustituirás por un acceso sin puertos abiertos.

> [!NOTE]
> En el Learner Lab **no se pueden registrar dominios**, pero sí crear zonas alojadas. Usarás un dominio inventado, `taquilla-<alumno>.es`, y preguntarás directamente a los servidores de Route 53 con `dig @servidor`. Funciona exactamente igual que con un dominio real; solo falta el último paso, que es apuntar el registrador a esos servidores.

---

## Práctica 2.1 · La zona privada taquilla.internal

{{< practica num="2.1" tipo="Guiada" duracion="1,5 h" nivel="1" ra="RA1: c" entorno="Route 53 · OpenTofu · dig" entrega="sí" >}}

#### Objetivo

Crear una zona privada enlazada a la VPC de producción con registros de varios tipos y comprobar que solo se resuelve desde dentro.

#### Desarrollo

{{% steps %}}

1. **El código.** Copia en la carpeta de la UD01 (usa el mismo `module.red`):

    {{< descarga "recursos/taquilla-red/ud02/dns.tf" >}}

    Identifica en el fichero: el enlace de la zona con la VPC, un registro `A`, un `CNAME`, un `TXT` con pares clave-valor, un `SRV` y el conjunto de opciones DHCP.

2. **Aplica** y lanza `db-1` en la subred de datos de la zona a con IP privada **fija** `10.20.20.10` (en la consola: *Network settings → Advanced → Primary IP*).

3. **Resuelve desde dentro.** Entra en el bastión y, desde él, en cualquier instancia de la VPC:

    ```bash
    cat /etc/resolv.conf                 # ¿qué servidor y qué dominio de búsqueda hay?
    dig +short db.taquilla.internal
    dig +short bd.taquilla.internal      # sigue el CNAME
    dig +short TXT _config.taquilla.internal
    dig +short SRV _postgresql._tcp.taquilla.internal
    ping -c2 db                          # gracias al dominio de búsqueda
    dig @169.254.169.253 db.taquilla.internal +short
    ```

    > [!NOTE]
    > Las instancias que ya estaban encendidas reciben las nuevas opciones DHCP al renovar la concesión. Si `/etc/resolv.conf` no cambia, reinicia la instancia.

4. **Resuelve desde fuera.** Desde `red-lab`, `dig db.taquilla.internal`. ¿Qué responde? ¿Por qué esto es una ventaja de seguridad?

5. **Horizonte dividido.** Crea en la zona privada un registro `www.taquilla-<alumno>.es`… ¿Se puede? Prueba en su lugar a crear una segunda zona privada llamada `taquilla-<alumno>.es` con `www A 10.20.10.50` y asóciala a la VPC. En la práctica 2.2 crearás la pública con el mismo nombre y comprobarás que cada lado ve su respuesta.

6. **TTL en acción.** Cambia la IP del registro `db` a `10.20.20.11` y consulta varias veces con `dig db.taquilla.internal` mirando la columna del TTL. ¿Cuánto tarda en verse el cambio?

{{% /steps %}}

#### Comprobación

- [ ] Las salidas de `dig` del paso 3 resuelven todos los registros desde dentro de la VPC.
- [ ] Desde `red-lab` el nombre no existe (`NXDOMAIN`).
- [ ] Explicas qué papel tienen `enableDnsSupport`, `enableDnsHostnames` y las opciones DHCP.

#### Errores habituales

- **`SERVFAIL` o sin respuesta dentro de la VPC.** La zona no está asociada a esa VPC o la VPC tiene desactivado el soporte DNS.
- **`ping db` no funciona.** La instancia aún no ha renovado DHCP.

---

## Práctica 2.2 · Zona pública, subzona y delegación

{{< practica num="2.2" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA2: b" entorno="Route 53 · AWS CLI · dig" entrega="sí" >}}

#### Objetivo

Crear una zona pública con una subzona delegada y seguir la cadena de delegación pregunta a pregunta, como haría un resolvedor.

#### Desarrollo

{{% steps %}}

1. **Zona padre.** Con la CLI (fíjate en el `caller-reference`, que debe ser único):

    ```bash
    DOM=taquilla-$TF_VAR_alumno.es
    aws route53 create-hosted-zone --name $DOM --caller-reference $(date +%s) \
      --query 'DelegationSet.NameServers' --output text
    ZP=$(aws route53 list-hosted-zones-by-name --dns-name $DOM \
      --query 'HostedZones[?Config.PrivateZone==`false`]|[0].Id' --output text)
    ```

    Anota los cuatro servidores de nombres. Observa sus dominios de primer nivel.

2. **Registros de la padre.** Crea `www` (A a una IP de documentación, `192.0.2.10`), un `MX` y un `CAA`. Puedes hacerlo en la consola o con un fichero JSON de cambios:

    ```json
    {"Changes":[{"Action":"UPSERT","ResourceRecordSet":{
      "Name":"www.taquilla-<alumno>.es","Type":"A","TTL":300,
      "ResourceRecords":[{"Value":"192.0.2.10"}]}}]}
    ```

    ```bash
    aws route53 change-resource-record-sets --hosted-zone-id $ZP --change-batch file://www.json
    ```

3. **Subzona.** Crea otra zona pública `ventas.$DOM`, anota sus servidores y añade en ella `www A 192.0.2.20`.

4. **Delegación.** En la zona **padre**, crea un registro `NS` llamado `ventas` con los cuatro servidores de la subzona.

5. **Sigue la cadena** como un resolvedor:

    ```bash
    NSP=<uno de los servidores de la padre>
    NSS=<uno de los servidores de la subzona>
    dig @$NSP www.$DOM +norecurse              # respuesta autoritativa (flag aa)
    dig @$NSP www.ventas.$DOM +norecurse       # sin respuesta: una REFERENCIA en AUTHORITY
    dig @$NSS www.ventas.$DOM +norecurse       # la respuesta, desde la subzona
    ```

    Explica la diferencia entre la segunda y la tercera salida (secciones `ANSWER` y `AUTHORITY`, flag `aa`).

6. **Rompe la delegación.** Cambia en la padre el `NS` de `ventas` por un servidor de otra zona (por ejemplo, uno de la padre). Vuelve a seguir la cadena. ¿Qué devuelve ahora? Déjala bien.

7. **Horizonte dividido.** Desde una instancia de la VPC, `dig +short www.$DOM`; desde `red-lab`, `dig +short @$NSP www.$DOM`. Cada lado recibe su respuesta.

{{% /steps %}}

#### Comprobación

- [ ] Salidas de `dig` del paso 5 comentadas: referencia frente a respuesta autoritativa.
- [ ] Explicación del fallo provocado en el paso 6.
- [ ] Captura de las dos respuestas distintas del paso 7.

#### Limpieza

Una zona alojada cuesta 0,50 $ al mes 💶 aunque no se use. Las borrarás al final de la práctica 2.3 (primero hay que borrar todos sus registros salvo `SOA` y `NS`).

---

## Práctica 2.3 · Reparto ponderado y comprobaciones de estado

{{< practica num="2.3" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA2: b" entorno="Route 53 · EC2 · curl" entrega="sí" >}}

#### Objetivo

Repartir las visitas entre dos servidores con registros ponderados y comprobar que Route 53 deja de enviar tráfico al que se cae.

#### Desarrollo

{{% steps %}}

1. **Dos servidores web** en las subredes públicas de las zonas a y b, con IP pública, un grupo de seguridad que permita HTTP desde `0.0.0.0/0` y este *user data*:

    {{< descarga "recursos/taquilla-red/base/web.sh" >}}

    Comprueba que `curl http://<ip>/salud` responde en los dos.

2. **Comprobaciones de estado.** En **Route 53 → Health checks**, crea `ta-<alumno>-hc-web-a` y `-web-b`: protocolo HTTP, IP del servidor, ruta `/salud`, intervalo estándar (30 s) y umbral de fallo 3. En el grupo de seguridad de los servidores, permite HTTP desde los rangos de Route 53 (o, para la práctica, desde todo Internet, como ya está).

3. **Registros ponderados.** En la zona padre, dos registros `A` con el **mismo nombre** `entradas.$DOM`, política **Weighted**, TTL 10, pesos 70 y 30, cada uno con su IP y su comprobación de estado.

4. **Mide el reparto.**

    ```bash
    for i in $(seq 1 100); do dig +short @$NSP entradas.$DOM; done | sort | uniq -c
    ```

    ¿Se parece al 70/30?

5. **Tira un servidor.** Para nginx en el servidor de peso 70 (`sudo systemctl stop nginx`). Observa la comprobación en la consola: pasa a **Unhealthy** en algo más de un minuto. Repite la medición del paso 4.

6. **Reflexión.** ¿Por qué con un TTL de 3600 los clientes seguirían yendo al servidor caído? ¿Qué ventaja tendrá el balanceador de la UD04 frente a este reparto por DNS?

{{% /steps %}}

#### Comprobación

- [ ] El reparto inicial se acerca al 70/30 y, tras la caída, el 100 % de las respuestas apunta al servidor sano.
- [ ] Captura de la comprobación de estado en *Unhealthy* con el motivo del fallo.

#### Limpieza

Borra las comprobaciones de estado (cuestan desde 0,50 $ al mes cada una 💶), los registros y las dos zonas públicas, y termina los dos servidores.

---

## Tarea del proyecto · Los nombres de TaquillaAlacant

{{< practica num="P2" tipo="Proyecto" duracion="0,5 h" nivel="2" ra="RA1: c · RA2: b" entorno="Repositorio red-taquilla-<alumno>" entrega="sí" >}}

En `ud02/` de tu repositorio:

1. `dns.tf` con la zona privada, sus registros y las opciones DHCP, y otro fichero `publica.tf` que cree con OpenTofu la zona pública, la subzona `ventas` y su delegación (pista: `aws_route53_zone.ventas.name_servers` alimenta el registro `NS` de la padre, sin copiar nada a mano).
2. `nombres.md` con la tabla de nombres de la empresa (nombre, tipo, valor, TTL, zona y motivo) y las salidas de `dig` que demuestran que funcionan.

| Criterio | Peso |
|---|--:|
| Zona privada enlazada y registros correctos | 35 % |
| Delegación generada por código, sin valores copiados a mano | 35 % |
| TTL razonados y documentación con pruebas | 30 % |
