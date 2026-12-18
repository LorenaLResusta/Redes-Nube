---
title: "UD07 · Prácticas"
weight: 2
bookToc: true
---

# UD07 · Prácticas

{{< ra "RA2:f" "RA4:a,b,c" "RA1:e" >}}

| Práctica | Tipo | Nivel | Horas | CE principales |
|---|---|---|--:|---|
| [7.1 Cortafuegos de inspección en el camino](#práctica-71--cortafuegos-de-inspección-en-el-camino) | Guiada | ●●● | 2 | RA4: b · RA2: f · RA1: e |
| [7.2 Un WAF delante de la web](#práctica-72--un-waf-delante-de-la-web) | Guiada | ●●○ | 2 | RA4: c |
| [7.3 IPS con Suricata](#práctica-73--ips-con-suricata) | Guiada | ●●○ | 1,5 | RA4: c |
| [7.4 La política de seguridad de la red](#práctica-74--la-política-de-seguridad-de-la-red) | Autónoma | ●●○ | 0,5 | RA4: a, b |
| [Tarea del proyecto · Capas de inspección](#tarea-del-proyecto--capas-de-inspección) | Proyecto | ●●● | 0,5 | RA2: f · RA4: b, c |
| **Total** | | | **6,5 h** | |

> [!WARNING]
> **Solo atacas lo tuyo.** Las pruebas de ataque de esta unidad (inyecciones, escáneres, ráfagas de peticiones) se lanzan **únicamente contra tus propios recursos** del laboratorio. Lanzarlas contra sistemas ajenos sin autorización es delito (art. 197 bis del Código Penal) y va contra las condiciones de uso del proveedor.

## Preparación

Despliega la red de producción, la instancia NAT, el balanceador y el grupo de autoescalado de la UD04 con `min_size = 1` para ahorrar.

---

## Práctica 7.1 · Cortafuegos de inspección en el camino

{{< practica num="7.1" tipo="Guiada" duracion="2 h" nivel="3" ra="RA4: b · RA2: f · RA1: e" entorno="EC2 · enrutamiento de entrada · nftables" entrega="sí" >}}

#### Objetivo

Insertar un cortafuegos con estado entre Internet y el balanceador usando el enrutamiento de entrada de la IGW, con reglas que limitan ráfagas, bloquean direcciones y registran lo descartado.

#### Desarrollo

{{% steps %}}

1. **La subred de inspección.** Crea `ta-<alumno>-inspeccion-a` (`10.20.5.0/28`, zona a) y su tabla `rt-inspeccion` con `0.0.0.0/0 → IGW`.

2. **El cortafuegos `fw-a`**: Debian 13, `t3.small`, en la subred de inspección, con IP pública (para instalar paquetes), un grupo `sg-fw` que admita todo el tráfico (el filtrado lo hace nftables) y la comprobación de origen/destino **desactivada**. Instala las reglas:

    {{< descarga "recursos/taquilla-red/ud07/inspeccion.nft" >}}

    ```bash
    echo 'net.ipv4.ip_forward = 1' | sudo tee /etc/sysctl.d/90-fw.conf && sudo sysctl --system
    sudo apt install -y nftables
    sudo cp inspeccion.nft /etc/nftables.conf && sudo nft -c -f /etc/nftables.conf && sudo systemctl enable --now nftables
    ```

    Lee las reglas: ¿qué hace el conjunto `bloqueadas` con `timeout 1h`? ¿Y la regla que usa `rafagas`?

3. **Las rutas de la inspección.** Anota primero las rutas actuales para poder deshacerlo.
    - Crea la tabla `rt-borde` con dos rutas, `10.20.0.0/24 → interfaz de fw-a` y `10.20.1.0/24 → interfaz de fw-a`, y asóciala **a la IGW** (*Edge associations*).
    - En `rt-publica`, cambia `0.0.0.0/0` para que apunte a la interfaz de `fw-a` en lugar de a la IGW.

    > [!NOTE]
    > Todo el tráfico de entrada y salida de las subredes públicas pasa ahora por **una** instancia de la zona a: en producción pondrías un cortafuegos por zona.

4. **Comprueba que la web sigue funcionando** (`curl $URL/`) y mira los contadores:

    ```bash
    sudo nft list chain inet inspeccion reenvio
    sudo journalctl -k -f -g 'fw-'
    ```

5. **Ráfagas.** Desde `red-lab`, `ab -n 3000 -c 100 $URL/`. Observa en el registro las líneas `fw-rafaga` y cuántas peticiones han fallado en `ab`.

6. **Bloqueo inmediato.** Bloquea tu propia IP durante 2 minutos y comprueba que dejas de llegar a la web:

    ```bash
    sudo nft add element inet inspeccion bloqueadas '{ <tu-ip-pública> timeout 2m }'
    sudo nft list set inet inspeccion bloqueadas
    ```

7. **El cortafuegos cae.** Para `fw-a`. ¿Qué le pasa a la web? Es el precio de un cortafuegos en el camino sin alta disponibilidad. Arráncalo de nuevo.

{{% /steps %}}

#### Comprobación

- [ ] Captura de la asociación de borde de la IGW y de las tres tablas de rutas.
- [ ] Los contadores de nftables suben al usar la web y el registro muestra ráfagas y bloqueos.
- [ ] Explicación de por qué el tráfico es simétrico con estas rutas.

#### Errores habituales

- **La web deja de responder al cambiar las rutas.** La comprobación de origen/destino de `fw-a` sigue activa o falta `ip_forward`.
- **Las comprobaciones del balanceador fallan.** No afecta: van por dentro de la VPC (ruta `local`), no por el cortafuegos.

#### Limpieza

Deshaz las rutas (`rt-publica` de nuevo a la IGW y quita la asociación de borde) antes de parar `fw-a`, o te quedarás sin web.

---

## Práctica 7.2 · Un WAF delante de la web

{{< practica num="7.2" tipo="Guiada" duracion="2 h" nivel="2" ra="RA4: c" entorno="AWS WAF o ModSecurity + OWASP CRS · curl" entrega="sí" >}}

#### Objetivo

Proteger la web frente a ataques de capa 7 con reglas gestionadas, una regla de frecuencia contra los *bots* y un periodo de detección antes de bloquear.

#### Desarrollo

{{% steps %}}

1. **Elige la variante.**
    - **AWS WAF** (si tu laboratorio lo permite 💶): crea una ACL web `ta-<alumno>-waf` para tu ALB (o tu distribución de CloudFront).
    - **Libre**: ModSecurity con el OWASP CRS en contenedores, en `red-lab` o en una instancia:

        {{< descarga "recursos/taquilla-red/ud07/waf/compose.yaml" >}}
        {{< descarga "recursos/taquilla-red/ud07/waf/html/index.html" >}}

        ```bash
        mkdir -p ~/waf/html && cd ~/waf     # compose.yaml aquí e index.html en html/
        docker compose up -d && sleep 10
        URL=http://localhost:8080
        ```

2. **Reglas.** Con AWS WAF: añade los grupos gestionados `AWSManagedRulesCommonRuleSet`, `AWSManagedRulesSQLiRuleSet` y `AWSManagedRulesKnownBadInputsRuleSet`, todos en **Count**, y una regla basada en frecuencia de 100 peticiones por IP en 1 minuto, también en *Count*. Con ModSecurity, cambia `MODSEC_RULE_ENGINE` a `DetectionOnly` y reinicia.

3. **Ataca tu web** (solo la tuya):

    ```bash
    for u in "/" "/buscar?q=Hogueras" "/buscar?q=1'%20OR%20'1'='1" \
             "/buscar?q=<script>alert(1)</script>" "/../../etc/passwd"; do
      printf '%-45s ' "$u"; curl -s -o /dev/null -w '%{http_code}\n' --path-as-is "$URL$u"
    done
    curl -s -o /dev/null -w 'Escáner: %{http_code}\n' -A "Nikto" $URL/
    ```

    En modo detección todo pasa, pero queda **registrado**. Busca cada intento en los registros (en AWS WAF: *Sampled requests* o CloudWatch; con ModSecurity: `docker compose logs waf | grep -o '"ruleId":"[0-9]*"' | sort | uniq -c`) y anota qué regla lo detectó.

4. **Falsos positivos.** Un cliente busca el grupo «AC/DC» o el recinto «Plaza de Toros d'Alacant». Prueba esas búsquedas: ¿salta alguna regla? Si es así, escribe una **exclusión** limitada a ese parámetro (en CRS, una regla `SecRuleUpdateTargetById`; en AWS WAF, una regla con *scope-down*).

5. **A bloquear.** Pasa los grupos a **Block** (`MODSEC_RULE_ENGINE: "On"`) y repite el paso 3. Los ataques deben devolver **403** y la portada y la búsqueda normal, 200 o 404.

6. **Bots de reventa.** Con la regla de frecuencia en *Block*, lanza `ab -n 500 -c 20 "$URL/buscar?q=entradas"` y comprueba cuándo empiezan los 403. Con ModSecurity no hay frecuencia por IP: compara con la regla `fw-rafaga` de la práctica 7.1.

7. **Paranoia.** Sube `PARANOIA` y `BLOCKING_PARANOIA` a 3, reinicia y repite las búsquedas legítimas. ¿Cuántas se bloquean ahora?

{{% /steps %}}

#### Comprobación

- [ ] Tabla con cada ataque, la regla que lo detectó y el resultado en detección y en bloqueo.
- [ ] Una exclusión justificada para un falso positivo.
- [ ] Captura de los 403 por frecuencia (AWS WAF) o de los descartes por ráfaga (nftables).

#### Limpieza

Con AWS WAF, desasocia y borra la ACL web y sus reglas al terminar 💶. Con ModSecurity, `docker compose down`.

---

## Práctica 7.3 · IPS con Suricata

{{< practica num="7.3" tipo="Guiada" duracion="1,5 h" nivel="2" ra="RA4: c" entorno="Suricata · nftables NFQUEUE · fw-a" entrega="sí" >}}

#### Objetivo

Convertir el cortafuegos de inspección en un IPS que analiza el tráfico web con firmas públicas y propias, alerta y descarta.

#### Desarrollo

{{% steps %}}

1. **Instala Suricata** en `fw-a` y las reglas libres de Emerging Threats:

    ```bash
    sudo apt install -y suricata jq
    sudo suricata-update            # descarga ET Open en /var/lib/suricata/rules/suricata.rules
    ```

2. **Tus reglas.**

    {{< descarga "recursos/taquilla-red/ud07/taquilla.rules" >}}

    Copia el fichero a `/var/lib/suricata/rules/` y añádelo en `/etc/suricata/suricata.yaml` bajo `rule-files:`. Define allí `HOME_NET: "[10.20.0.0/16]"`. Comprueba la configuración:

    ```bash
    sudo suricata -T -c /etc/suricata/suricata.yaml && echo correcto
    ```

3. **Modo IPS.** Suricata debe recibir los paquetes **en línea**. En `/etc/default/suricata` pon `LISTENMODE=nfqueue`, y añade a `inspeccion.nft`, dentro de la tabla `inet inspeccion`, una cadena **posterior** a la de filtrado (prioridad 10):

    ```text
    chain ips {
      type filter hook forward priority 10; policy accept;
      tcp dport { 80, 443 } queue num 0 bypass
      tcp sport { 80, 443 } queue num 0 bypass
    }
    ```

    Lo que la cadena `reenvio` descarta (bloqueadas, ráfagas) ya no llega a Suricata; lo que acepta pasa después por esta cadena y Suricata decide. `bypass` deja pasar el tráfico si Suricata no está en marcha (preferimos la web abierta a la web caída). Recarga nftables y reinicia Suricata.

4. **Provoca alertas** desde `red-lab` contra tu web:

    ```bash
    curl -s -o /dev/null $URL/admin/panel
    curl -s -o /dev/null -A "sqlmap/1.8" "$URL/entradas/?id=1"
    for i in $(seq 1 30); do curl -s -o /dev/null $URL/entradas/; done
    curl -s -o /dev/null http://testmynids.org/uid/index.html   # desde fw-a: firma de prueba de ET
    ```

5. **Lee las alertas.**

    ```bash
    sudo tail -n 20 /var/log/suricata/fast.log
    sudo jq -c 'select(.event_type=="alert") | [.timestamp,.src_ip,.alert.signature,.alert.action]' /var/log/suricata/eve.json | tail
    ```

    ¿Qué petición se ha **descartado** y cuál solo ha generado una alerta? ¿Por qué el `curl` con `sqlmap` no recibe respuesta?

6. **¿Y con HTTPS?** Si tu web usa CloudFront con HTTPS, el tráfico entre CloudFront y el ALB es HTTP y Suricata lo ve. Explica qué vería Suricata si el ALB tuviera certificado y CloudFront se conectara por HTTPS.

{{% /steps %}}

#### Comprobación

- [ ] Las tres reglas propias aparecen en `fast.log` con su `sid`.
- [ ] La petición con `sqlmap` queda descartada (`"action":"blocked"` en `eve.json`).
- [ ] Explicación del paso 6.

#### Errores habituales

- **Suricata arranca pero no ve nada.** No está en modo `nfqueue` o la cadena `ips` no se ha cargado (`sudo nft list chain inet inspeccion ips`).
- **La web deja de funcionar al arrancar Suricata.** Falta `bypass` y Suricata tarda en cargar las reglas.

---

## Práctica 7.4 · La política de seguridad de la red

{{< practica num="7.4" tipo="Autónoma" duracion="0,5 h" nivel="2" ra="RA4: a, b" entorno="Documento" entrega="sí" >}}

Escribe en `ud07/politica.md` la política de seguridad de la red de TaquillaAlacant tal como está al final de esta unidad:

1. La **matriz de flujos** completa (origen, destino, servicio, control que lo permite, registro) desde Internet, la oficina, el teletrabajo, la VPC compartida y entre capas.
2. Qué capa protege contra cada amenaza: escaneo de puertos, inyección SQL, XSS, *bots* de reventa, denegación de servicio, acceso a la base de datos desde Internet, salida de datos a buckets ajenos.
3. Qué haría falta para pasar a producción (alta disponibilidad del cortafuegos, Network Firewall o un dispositivo de terceros con GWLB) y cuánto costaría al mes.

---

## Tarea del proyecto · Capas de inspección

{{< practica num="P7" tipo="Proyecto" duracion="0,5 h" nivel="3" ra="RA2: f · RA4: b, c" entorno="Repositorio red-taquilla-<alumno>" entrega="sí" >}}

En `ud07/` de tu repositorio:

1. Código OpenTofu de la subred de inspección, `fw-a` (con su *user data* que instala nftables y Suricata) y las tablas de rutas, incluida la asociación de borde (`aws_route_table_association` con `gateway_id`).
2. La configuración del WAF (`aws_wafv2_web_acl` o el `compose.yaml` con tus exclusiones).
3. `ataques.md`: informe de los ataques lanzados contra tu web, qué capa los paró y con qué regla, con las evidencias.

| Criterio | Peso |
|---|--:|
| Inspección insertada por código con tráfico simétrico | 35 % |
| WAF e IPS con reglas ajustadas y probadas | 40 % |
| Informe de ataques con evidencias | 25 % |
