---
title: "UD04 · Teoría"
weight: 1
bookToc: true
---

# UD04 · Balanceo, escalado y caché perimetral

## Resumen del tema

Un solo servidor es un punto de fallo y tiene un techo de rendimiento. La nube permite poner **varios** servidores iguales detrás de un **balanceador de carga**, que reparte las peticiones y deja de enviarlas a los que fallan, y crear o destruir servidores automáticamente según la demanda. Por delante de todo, una **red de distribución de contenidos** (CDN) responde desde ciudades cercanas al cliente lo que no cambia en cada visita.

{{< ra "RA2:a,c" >}}

> [!TIP]
> **Desde cero.** En una taquilla con una sola ventanilla, la cola crece sin parar. Si abres más ventanillas y pones a alguien en la entrada diciendo «tú a la 3, tú a la 5», la cola avanza. Ese organizador es el **balanceador**; abrir y cerrar ventanillas según la cola es el **escalado horizontal**; poner en la ventanilla a alguien más rápido es el **escalado vertical**; y repartir folletos con el programa en la puerta para que nadie tenga que pedirlo es la **caché**.

### Objetivos de aprendizaje

- Elegir el tipo de balanceador según la capa y el protocolo.
- Configurar oyentes, reglas, grupos de destino y comprobaciones de estado.
- Escalar el cómputo horizontal y verticalmente con políticas adecuadas.
- Configurar una CDN: origen, comportamientos, caché, cabeceras y protocolo.

---

## 1. Tipos de balanceador

| | **Aplicación** (ALB) | **Red** (NLB) | **Pasarela** (GWLB) |
|---|---|---|---|
| Capa | 7 (HTTP, HTTPS, gRPC) | 4 (TCP, UDP, TLS) | 3 (paquetes IP) |
| Decide por | Ruta, nombre de host, cabeceras, método, parámetros | IP y puerto | Reparte hacia dispositivos de inspección (UD07) |
| IP | Cambian: se usa su **nombre DNS** | **Una IP fija por zona** (o una IP elástica tuya) | — |
| Ve la IP del cliente | En la cabecera `X-Forwarded-For` | Directamente | Directamente |
| Uso en TaquillaAlacant | La web | Un servicio que exige IP fija (pasarela de pago, lista blanca de un banco) | Cortafuegos de terceros |

En otros proveedores los nombres cambian, pero la idea es la misma: Azure Application Gateway y Load Balancer, Google Cloud HTTP(S) Load Balancing y Network Load Balancing, o HAProxy y nginx si lo montas tú.

{{< ilustra id="ud04-l4-l7" alt="Un balanceador de capa 4 solo ve direcciones y puertos: reparte conexiones sin mirar dentro. Uno de capa 7 lee la petición y puede mandar /api a un grupo y /fotos a otro." pie="El de capa 7 abre el sobre; el de capa 4 solo mira la dirección." >}}

## 2. Piezas de un balanceador de aplicación

```mermaid
flowchart LR
    C((Clientes)) --> L["Oyente HTTP :80<br/>(y HTTPS :443)"]
    L --> R1{"Regla 10<br/>/admin/*"} -->|403 fijo| X[Respuesta fija]
    L --> R2{"Regla 20<br/>/venta/*"} -->|301| Y[Redirección]
    L --> D{"Por defecto"} --> TG["Grupo de destino tg-web<br/>salud: GET /salud"]
    TG --> W1[web zona a]
    TG --> W2[web zona b]
```

- **Oyente** (*listener*): puerto y protocolo en los que escucha. En HTTPS, aquí va el **certificado** y la política TLS.
- **Reglas**: se evalúan por **prioridad**; cada una tiene **condiciones** (ruta, host, cabecera, IP de origen, método, parámetro de consulta) y una **acción**: reenviar a un grupo de destino (con pesos para un canario), redirigir, respuesta fija o autenticar.
- **Grupo de destino**: los servidores (instancias, IP o funciones) y su **comprobación de estado**.
- **Atributos**: retardo de baja (*deregistration delay*), sesiones persistentes (*stickiness*), tiempo de inactividad, descarte de cabeceras no válidas.

### 2.1 Comprobaciones de estado

| Parámetro | Ejemplo | Efecto |
|---|---|---|
| Ruta | `/salud` | Debe comprobar lo importante (¿llega a la base de datos?) sin ser costosa |
| Intervalo | 10 s | Cada cuánto se pregunta |
| Umbral de fallo | 2 | Fallos seguidos para sacar un servidor |
| Umbral de éxito | 2 | Aciertos seguidos para volver a meterlo |
| Código esperado | `200` | Cualquier otro cuenta como fallo |

Un servidor tarda en salir *intervalo × umbral de fallo*: con 10 s y 2, unos 20 segundos.

## 3. Escalado

| | **Vertical** (*scale up*) | **Horizontal** (*scale out*) |
|---|---|---|
| Qué cambia | El tamaño de la máquina | El número de máquinas |
| Interrupción | Hay que parar la instancia (o sustituirla) | Ninguna |
| Límite | El tipo de instancia más grande | Prácticamente ninguno |
| Requisito | Ninguno | La aplicación **no guarda estado** en el servidor |
| Ejemplo | `t3.micro` → `t3.large` | De 2 a 8 servidores |

{{< ilustra id="ud04-autoescalado" alt="Autoescalado con seguimiento de objetivo al 50 por ciento de CPU. Al abrir la venta sube la carga y se pasa de dos servidores a cinco; al terminar vuelve a dos. Nunca baja del mínimo ni pasa del máximo." pie="Los servidores siguen a la carga, siempre entre el mínimo y el máximo." >}}

### 3.1 Grupos de autoescalado

Un **grupo de autoescalado** (ASG) mantiene un número de instancias entre un **mínimo** y un **máximo**, creadas a partir de una **plantilla de lanzamiento** (AMI, tipo, grupo de seguridad, *user data*), repartidas entre las zonas de sus subredes y registradas en el grupo de destino. Si una instancia falla la comprobación del balanceador, el ASG la sustituye.

| Política | Funciona así | Cuándo |
|---|---|---|
| **Seguimiento de objetivo** | «Mantén la CPU media en el 50 %» | La más sencilla; casi siempre |
| **Por pasos** | «+1 si CPU > 60 %, +3 si > 85 %» | Picos bruscos |
| **Programada** | «El 1 de junio a las 9:00, mínimo 8» | Eventos conocidos: la venta de las Hogueras |
| **Predictiva** | Aprende de las semanas anteriores | Patrones diarios estables |

Métricas habituales: CPU media del grupo, **peticiones por destino** del balanceador (`ALBRequestCountPerTarget`) o una métrica propia (longitud de la cola de pedidos).

> [!IMPORTANT]
> Escalar horizontalmente exige servidores **sin estado**: la sesión del usuario va en una cookie firmada o en una caché compartida (Redis, DynamoDB), y los ficheros subidos en S3. Las **sesiones persistentes** del balanceador son un apaño: si cae ese servidor, el usuario pierde su carrito.

## 4. La caché perimetral: CDN

Una **CDN** guarda copias del contenido en cientos de **ubicaciones perimetrales** de todo el mundo. En AWS es **CloudFront**.

```mermaid
flowchart LR
    U((Cliente en Madrid)) --> E["Ubicación perimetral<br/>Madrid"]
    E -->|"fallo de caché"| O["Origen<br/>ALB en us-east-1"]
    E -->|"acierto: responde ya"| U
```

| Concepto | Qué es | En TaquillaAlacant |
|---|---|---|
| **Distribución** | La configuración de la CDN, con su nombre `dxxxx.cloudfront.net` (el «punto de enlace») | Una para la web |
| **Origen** (*host* de origen) | De dónde saca el contenido: un balanceador, un bucket, un servidor | El ALB |
| **Protocolo hacia el origen** | HTTP, HTTPS o el mismo que el cliente | HTTP en el laboratorio (el ALB no tiene certificado) |
| **Política de protocolo del cliente** | Permitir HTTP, redirigir a HTTPS o solo HTTPS | Redirigir a HTTPS |
| **Comportamientos** (*behaviors*) | Reglas por ruta, cada una con su caché | `/carteles/*` cacheado, `/entradas/*` sin caché |
| **Política de caché** | Qué forma la clave de caché (ruta, cabeceras, cookies, parámetros) y cuánto dura (TTL) | `CachingOptimized` / `CachingDisabled` |
| **Política de petición al origen** | Qué cabeceras, cookies y parámetros se reenvían al origen sin afectar a la clave | Reenviar el `Host` y las cookies de sesión en `/entradas/*` |
| **Invalidación** | Borrar objetos de la caché antes de que caduquen | Cuando se cambia un cartel |

El origen controla la caché con la cabecera `Cache-Control` (`max-age=300`, `no-store`, `private`). La respuesta de CloudFront incluye `X-Cache: Hit from cloudfront` o `Miss from cloudfront` y `Age` (segundos que lleva en caché).

### 4.1 Que nadie se salte la CDN

Si el balanceador sigue abierto a todo Internet, un atacante puede ir directo al origen y saltarse la CDN (y el WAF de la UD07). Dos medidas combinadas:

1. El grupo de seguridad del ALB solo admite la **lista de prefijos gestionada** de CloudFront (`com.amazonaws.global.cloudfront.origin-facing`).
2. CloudFront añade una **cabecera secreta** a cada petición al origen, y una regla del ALB rechaza las que no la traen.

{{< sabias titulo="La primera CDN nació para un problema de tráfico" fuente="Wikipedia · Akamai Technologies" url="https://es.wikipedia.org/wiki/Akamai_Technologies" >}}
En 1995, Tim Berners-Lee planteó en el MIT el reto de evitar el «World Wide Wait»: las webs se colapsaban cuando una noticia las hacía populares. El profesor Tom Leighton y su alumno Danny Lewin diseñaron algoritmos para repartir copias del contenido en servidores de todo el mundo y fundaron **Akamai** en 1998. Hoy las CDN sirven la mayor parte del tráfico web.
{{< /sabias >}}

{{< caso titulo="Ticketmaster y la venta de la gira de Taylor Swift (2022)" fuente="Wikipedia · Taylor Swift–Ticketmaster controversy" url="https://en.wikipedia.org/wiki/2022%E2%80%932023_Taylor_Swift%E2%80%93Ticketmaster_controversy" >}}
En noviembre de 2022, la preventa de entradas de *The Eras Tour* recibió unos **3500 millones de peticiones**, cuatro veces más que el máximo que había visto nunca la plataforma, en buena parte de *bots*. La web se colapsó, hubo horas de colas y se canceló la venta general. Escalar no basta: hacen falta colas virtuales, límites de peticiones por cliente y un WAF que filtre los *bots* (UD07). Es exactamente el riesgo de TaquillaAlacant el día de las Hogueras.
{{< /caso >}}

## Autoevaluación

{{< quiz >}}
- q: "Un banco exige conocer la IP fija desde la que le llamas. ¿Qué balanceador pones delante?"
  options: ["De aplicación", "De red, con una IP elástica por zona", "De pasarela", "Ninguno"]
  answer: 1
  explain: "El NLB ofrece IP estáticas por zona; las del ALB cambian."
- q: "Las peticiones a /admin/* deben recibir un 403 sin llegar a los servidores. ¿Qué configuras?"
  options: ["Un grupo de seguridad", "Una regla del oyente con respuesta fija", "Una ACL de red", "Un TTL"]
  answer: 1
  explain: "Las reglas del ALB pueden devolver respuestas fijas según la ruta."
- q: "La venta de las Hogueras empieza el 1 de junio a las 9:00. ¿Qué política de escalado añades?"
  options: ["Ninguna", "Una acción programada que suba el mínimo antes de las 9:00", "Solo seguimiento de CPU", "Escalado vertical manual"]
  answer: 1
  explain: "Si conoces el pico, escala antes; el seguimiento de objetivo reacciona con minutos de retraso."
- q: "Un cartel cambiado sigue saliendo viejo en la web durante horas. ¿Qué haces?"
  options: ["Reiniciar el ALB", "Crear una invalidación de /carteles/* en CloudFront", "Borrar la distribución", "Bajar el número de servidores"]
  answer: 1
  explain: "La invalidación elimina los objetos de la caché perimetral antes de que caduque su TTL."
- q: "¿Por qué no basta con poner CloudFront delante si el ALB acepta tráfico de todo Internet?"
  options: ["Sí basta", "Porque se puede atacar directamente el origen y saltarse la CDN y el WAF", "Porque CloudFront no admite ALB", "Porque es más caro"]
  answer: 1
  explain: "El origen debe aceptar solo tráfico de CloudFront: lista de prefijos y cabecera secreta."
{{< /quiz >}}

## Vídeos y recursos para aprender desde cero

{{< recurso tipo="Docs" titulo="¿Qué es un Application Load Balancer?" autor="AWS" url="https://docs.aws.amazon.com/es_es/elasticloadbalancing/latest/application/introduction.html" desc="Oyentes, reglas, grupos de destino y comprobaciones de estado." >}}
{{< recurso tipo="Docs" titulo="Amazon EC2 Auto Scaling" autor="AWS" url="https://docs.aws.amazon.com/es_es/autoscaling/ec2/userguide/what-is-amazon-ec2-auto-scaling.html" desc="Plantillas, grupos y políticas de escalado." >}}
{{< recurso tipo="Docs" titulo="Optimizar la caché con CloudFront" autor="AWS" url="https://docs.aws.amazon.com/es_es/AmazonCloudFront/latest/DeveloperGuide/ConfiguringCaching.html" desc="Políticas de caché, cabeceras y TTL." >}}
{{< recurso tipo="Docs" titulo="MDN: Cache-Control" autor="Mozilla" url="https://developer.mozilla.org/es/docs/Web/HTTP/Headers/Cache-Control" desc="Cómo controla el origen lo que se guarda en caché." >}}

> [!TIP]
> **Ponte a prueba.** ¿Has terminado la unidad? Intenta ganar la medalla en el [juego](/ud04-balanceo-escalado/ud04-juego/): quiz, parejas y caza de errores.

## Referencias

- AWS. *Elastic Load Balancing User Guide*.
- AWS. *Amazon CloudFront Developer Guide*.
- Kleppmann, M. *Designing Data-Intensive Applications*, cap. 1 (escalabilidad).
