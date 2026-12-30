---
title: "UD07 · Teoría"
weight: 1
bookToc: true
---

# UD07 · Seguridad perimetral

## Resumen del tema

Los grupos de seguridad y las ACL de la UD01 deciden **quién puede hablar con quién** por IP y puerto. Pero un ataque de inyección SQL llega por el puerto 443, desde una IP cualquiera, a un servidor que debe aceptarlo: para verlo hay que **mirar dentro** del tráfico. La seguridad perimetral en la nube combina varias capas de inspección, cada una especializada, colocadas en el camino del tráfico con el **enrutamiento**.

{{< ra "RA2:f" "RA4:a,b,c" "RA1:e" >}}

> [!TIP]
> **Desde cero.** En un concierto hay varios controles: la valla que solo deja pasar por las puertas (grupos de seguridad), el control de entradas que mira si el código QR es válido (cortafuegos), el registro de bolsos que busca objetos prohibidos (WAF) y el personal de seguridad que vigila comportamientos sospechosos dentro (IPS). Ninguno basta solo; juntos, sí.

### Objetivos de aprendizaje

- Diseñar la defensa en capas de una red en la nube.
- Insertar cortafuegos en la topología mediante el enrutamiento, propios o de terceros.
- Proteger las aplicaciones web frente a amenazas de capa 7 con WAF e IPS.
- Escribir políticas de seguridad que identifiquen los accesos por origen y destino.

---

## 1. Defensa en capas

| Capa | Qué ve | Herramienta en AWS | Alternativa libre |
|---|---|---|---|
| Perímetro global | Volumen, origen geográfico | AWS Shield, CloudFront | — |
| Aplicación web (capa 7) | URL, cabeceras, cuerpo, *bots* | **AWS WAF** | **ModSecurity + OWASP CRS**, Coraza |
| Red con estado (capas 3–7) | Flujos, dominios, firmas | **AWS Network Firewall**, cortafuegos de terceros con **Gateway Load Balancer** | **nftables**, **Suricata**, OPNsense |
| Subred | IP y puertos, sin estado | ACL de red | — |
| Interfaz | IP, puertos y grupos | Grupos de seguridad | — |
| Sistema operativo | Procesos, puertos locales | — | nftables en cada servidor |

Principios: **denegar por defecto**, **mínimo privilegio** en cada flujo, **registrar** lo que se bloquea y lo que se permite en los puntos críticos, y que ninguna capa dependa de que la anterior funcione.

{{< ilustra id="ud07-capas" alt="La petición pasa varias defensas seguidas: protección contra avalanchas, filtro de aplicación, grupo de seguridad y el propio servidor. Lo que se le escapa a una lo puede parar la siguiente." pie="Ninguna capa es perfecta; por eso hay varias." >}}

## 2. Insertar un cortafuegos con el enrutamiento

En la nube no hay cables que pasen por un cortafuegos: el tráfico pasa por donde dicen las **tablas de rutas**. Para que todo lo que entra de Internet se inspeccione antes de llegar a las subredes públicas, AWS permite asociar una tabla de rutas **a la propia puerta de enlace a Internet** (*ingress routing* o asociación de borde):

```mermaid
flowchart LR
    I((Internet)) --> IGW[IGW<br/>tabla de borde]
    IGW -->|"10.20.0.0/24 → fw"| FW[Cortafuegos<br/>subred de inspección]
    FW --> ALB[Balanceador<br/>subredes públicas]
    ALB -->|"0.0.0.0/0 → fw"| FW
    FW -->|"0.0.0.0/0 → IGW"| IGW
```

| Tabla | Asociada a | Ruta clave |
|---|---|---|
| **De borde** | La IGW | `10.20.0.0/24` y `10.20.1.0/24` → interfaz del cortafuegos |
| **Pública** | Subredes del balanceador | `0.0.0.0/0` → interfaz del cortafuegos |
| **De inspección** | Subred del cortafuegos | `0.0.0.0/0` → IGW |

El tráfico debe ser **simétrico**: si la ida pasa por el cortafuegos y la vuelta no, un cortafuegos con estado descarta las respuestas. Con varias zonas se pone **un cortafuegos por zona** y cada subred apunta al de la suya.

### 2.1 Opciones para el cortafuegos

| | **Network Firewall** | **Dispositivo de terceros + GWLB** | **Instancia propia** (nftables/Suricata) |
|---|---|---|---|
| Qué es | Servicio gestionado (motor de Suricata) | Fortinet, Palo Alto, Check Point… detrás de un Gateway Load Balancer (protocolo GENEVE) | Debian con nftables y Suricata |
| Escala y alta disponibilidad | Automáticas | Las da el GWLB | Las que montes |
| Reglas | Con estado (dominios, firmas Suricata) y sin estado | Las del fabricante | Las tuyas |
| Coste | ~0,395 $/h por punto de enlace + 0,065 $/GB 💶 | Licencias + instancias | La instancia |

La «integración de soluciones de terceros» que pide el currículo es justo la segunda columna: el **Gateway Load Balancer** reparte el tráfico entre varios dispositivos del fabricante y los hace transparentes para la red. Lo que aprendes con nftables y Suricata es lo que hacen esos productos por dentro.

## 3. WAF: el cortafuegos de aplicaciones web

Un **WAF** analiza peticiones HTTP completas y bloquea las que coinciden con patrones de ataque. Se coloca delante del balanceador o de la CDN.

| Elemento de AWS WAF | Qué es |
|---|---|
| **ACL web** | El conjunto de reglas, asociado a un ALB, a CloudFront o a una API |
| **Grupos de reglas gestionados** | Reglas mantenidas por AWS o por terceros: `CommonRuleSet` (OWASP), `SQLiRuleSet`, `KnownBadInputs`, `AmazonIpReputationList`, `BotControl` |
| **Regla basada en frecuencia** | Bloquea las IP que superan *n* peticiones en una ventana (contra *bots* y fuerza bruta) |
| **Coincidencia geográfica, de IP, de cadenas** | Reglas propias |
| **Acción** | `Allow`, `Block`, `Count` (solo contar: para probar), `CAPTCHA`, `Challenge` |
| Coste | ~5 $ al mes por ACL + 1 $ por regla + 0,60 $ por millón de peticiones 💶 |

La alternativa libre es **ModSecurity** (o su sucesor **Coraza**) con el **OWASP Core Rule Set** (CRS). CRS funciona por **puntuación de anomalías**: cada regla que salta suma puntos y, si la petición supera el umbral (5 por defecto), se bloquea. El **nivel de paranoia** (1 a 4) activa reglas más estrictas a cambio de más falsos positivos.

> [!IMPORTANT]
> Un WAF nuevo se pone primero en **modo de detección** (`Count` o `DetectionOnly`) unos días, se revisan los registros y se corrigen los falsos positivos con exclusiones. Pasarlo a bloqueo el primer día es la forma más rápida de tirar la web de venta.

## 4. IDS e IPS

| | **IDS** (detección) | **IPS** (prevención) |
|---|---|---|
| Dónde | Recibe una **copia** del tráfico (espejo) | Está **en el camino** del tráfico |
| Qué hace | Alerta | Alerta y **descarta** |
| Riesgo | Llega tarde | Si falla o se equivoca, corta tráfico legítimo |
| En la nube | *VPC Traffic Mirroring* hacia el sensor | En el cortafuegos de inspección (NFQUEUE) |

{{< ilustra id="ids-ips" alt="El IDS recibe una copia del tráfico y avisa, pero el ataque llega. El IPS está en medio del camino y lo bloquea; si se equivoca, también corta tráfico bueno." pie="El IDS mira desde un lado y avisa; el IPS está en medio y corta." >}}

**Suricata** es un IDS/IPS libre que analiza protocolos (HTTP, TLS, DNS…) y aplica **firmas**:

```text
drop http any any -> $HOME_NET any (msg:"Escáner sqlmap"; http.user_agent; content:"sqlmap"; nocase; sid:9000002; rev:1;)
```

En modo IPS, nftables le entrega los paquetes con `queue num 0`, Suricata decide y los devuelve aceptados o descartados. Los conjuntos de reglas libres (ET Open) se actualizan a diario con `suricata-update`. Con TLS, Suricata no ve el contenido, pero sí el nombre del servidor (SNI), los certificados y los metadatos.

## 5. La política de seguridad de la red

Todo lo anterior se ordena en una **política** escrita que dice qué accesos se permiten **por origen y destino**:

| Origen | Destino | Servicio | Control | Registro |
|---|---|---|---|---|
| Internet | CloudFront | HTTPS | WAF (`CommonRuleSet`, frecuencia 1000/5 min) | Registros del WAF |
| CloudFront | ALB | HTTP | Lista de prefijos + cabecera secreta | Registros del ALB |
| ALB | Web | HTTP 80 | `sg-web` ← `sg-alb` | Registros de flujo |
| Oficina | Web, BD | HTTP, 5432 | IPsec + `sg-web`, `sg-db` | Registros de flujo |
| Cualquiera | Cualquiera | Todo lo demás | **Denegado** | Cortafuegos |

Cada fila se puede comprobar, y cada cambio de la red se revisa contra la tabla.

{{< sabias titulo="El OWASP Top 10 empezó como una lista de un voluntario" fuente="OWASP · Top 10" url="https://owasp.org/www-project-top-ten/" >}}
OWASP (*Open Worldwide Application Security Project*) es una fundación sin ánimo de lucro creada en 2001. Su lista de los diez riesgos más graves de las aplicaciones web se publicó por primera vez en 2003 y hoy la citan normas como PCI DSS, que deben cumplir todas las webs que aceptan tarjetas. El Core Rule Set que usarás en el WAF es otro de sus proyectos.
{{< /sabias >}}

{{< caso titulo="Equifax, 2017: un parche que no se aplicó" fuente="Wikipedia · 2017 Equifax data breach" url="https://en.wikipedia.org/wiki/2017_Equifax_data_breach" >}}
Los atacantes entraron en Equifax aprovechando una vulnerabilidad de Apache Struts publicada dos meses antes, y robaron datos de unos 147 millones de personas. Durante **76 días** sacaron información sin que nadie lo notara, en parte porque un certificado caducado había dejado **ciego** al sistema de inspección del tráfico. Un WAF con reglas actualizadas habría frenado la explotación, y un IPS funcionando habría visto la salida de datos. Las capas solo protegen si están **vivas y vigiladas**.
{{< /caso >}}

## Autoevaluación

{{< quiz >}}
- q: "¿Qué permite que todo el tráfico que entra por la IGW pase por un cortafuegos antes de llegar al balanceador?"
  options: ["Un grupo de seguridad", "Una tabla de rutas asociada a la IGW (enrutamiento de entrada)", "Una ACL de red", "Un registro DNS"]
  answer: 1
  explain: "La asociación de borde dirige el tráfico de entrada hacia la interfaz del cortafuegos."
- q: "La ida pasa por el cortafuegos y la vuelta sale directa por la IGW. ¿Qué ocurre?"
  options: ["Nada", "El cortafuegos con estado no ve las respuestas y las conexiones fallan", "Va más rápido", "Se cifra"]
  answer: 1
  explain: "La inspección con estado exige tráfico simétrico."
- q: "Vas a activar un WAF en la web de venta. ¿Cómo empiezas?"
  options: ["En bloqueo con paranoia 4", "En modo de detección, revisando falsos positivos antes de bloquear", "Sin reglas", "Solo con reglas geográficas"]
  answer: 1
  explain: "Primero se mide (Count/DetectionOnly) y se ajusta; después se bloquea."
- q: "¿Qué diferencia a un IPS de un IDS?"
  options: ["Ninguna", "El IPS está en el camino y puede descartar; el IDS solo alerta sobre una copia", "El IDS es más moderno", "El IPS solo funciona en la nube"]
  answer: 1
  explain: "El IPS actúa en línea; el IDS observa una copia del tráfico."
- q: "¿Qué servicio de AWS se usa para insertar cortafuegos de fabricantes de forma transparente y escalable?"
  options: ["Route 53", "Gateway Load Balancer", "CloudFront", "Transit Gateway"]
  answer: 1
  explain: "El GWLB reparte el tráfico entre dispositivos de terceros y los hace transparentes para la red."
{{< /quiz >}}

## Vídeos y recursos para aprender desde cero

{{< recurso tipo="Docs" titulo="Enrutamiento de entrada y dispositivos de red" autor="AWS" url="https://docs.aws.amazon.com/es_es/vpc/latest/userguide/gateway-route-tables.html" desc="Tablas de rutas de puerta de enlace para insertar cortafuegos." >}}
{{< recurso tipo="Docs" titulo="AWS WAF" autor="AWS" url="https://docs.aws.amazon.com/es_es/waf/latest/developerguide/waf-chapter.html" desc="ACL web, grupos de reglas gestionados y reglas de frecuencia." >}}
{{< recurso tipo="Docs" titulo="OWASP Core Rule Set" autor="OWASP" url="https://coreruleset.org/docs/" desc="Puntuación de anomalías, niveles de paranoia y exclusiones." >}}
{{< recurso tipo="Docs" titulo="Documentación de Suricata" autor="OISF" url="https://docs.suricata.io/en/latest/" desc="Modo IPS con NFQUEUE, reglas y suricata-update." >}}
{{< recurso tipo="Docs" titulo="OWASP Top 10 (en español)" autor="OWASP" url="https://owasp.org/Top10/es/" desc="Los riesgos que el WAF intenta frenar." >}}

> [!TIP]
> **Ponte a prueba.** ¿Has terminado la unidad? Intenta ganar la medalla en el [juego](/ud07-seguridad-perimetral/ud07-juego/): quiz, parejas y caza de errores.

## Referencias

- AWS. *Deployment models for AWS Network Firewall*.
- AWS. *Gateway Load Balancer User Guide*.
- NIST SP 800-41 Rev. 1. *Guidelines on Firewalls and Firewall Policy*.
