---
title: "UD07. Seguridad perimetral"
weight: 70
---

# UD07 · Seguridad perimetral

La web de TaquillaAlacant recibe a diario escaneos, intentos de inyección SQL y *bots* que intentan acaparar entradas para revenderlas. En esta unidad pones **capas de inspección** delante de la aplicación: un **cortafuegos** por el que pasa todo el tráfico de entrada gracias al **enrutamiento de entrada**, un **WAF** con las reglas de OWASP y un **IPS** que detecta y corta ataques conocidos, y escribes la **política de seguridad** que lo ordena todo.

{{< ra "RA2:f" "RA4:a,b,c" "RA1:e" >}}

| Página | Contenido |
|---|---|
| [Teoría](/ud07-seguridad-perimetral/ud07-teoria/) | Defensa en capas, cortafuegos de la nube y de terceros, enrutamiento de entrada e inserción de dispositivos, WAF y OWASP CRS, IDS e IPS, política de seguridad y matriz de flujos (2,5 h) |
| [Prácticas](/ud07-seguridad-perimetral/ud07-practicas/) | Cortafuegos de inspección con nftables, WAF, IPS con Suricata, política de seguridad de la red y tarea del proyecto (6,5 h) |
| [Juego](/ud07-seguridad-perimetral/ud07-juego/) | Quiz, parejas y caza de errores para ganar la medalla |

**Duración:** 9 horas (2,5 h de teoría y 6,5 h de prácticas).
