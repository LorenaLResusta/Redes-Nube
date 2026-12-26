---
title: "Redes en la nube"
weight: 1
bookToc: true
---

# Administración de redes en la nube

Apuntes y prácticas del módulo **5163 · Administración de redes en la nube**, del curso de especialización de FP de grado superior en **Recursos y servicios en la nube** ([Real Decreto 145/2026](https://www.boe.es/boe/dias/2026/02/28/pdfs/BOE-A-2026-4673.pdf)). Curso **2026/27**.

Una aplicación en la nube vive dentro de una **red que diseñas tú**: decides qué rangos de direcciones usa, qué parte es pública y qué parte privada, cómo se resuelven los nombres, cómo se reparte el tráfico entre servidores, cómo se conecta con la oficina y con otras nubes, y quién puede hablar con quién. Al terminar este módulo sabrás **desplegar, interconectar, proteger y vigilar** esa red, y hacerlo **como código**.

| Característica | Valor |
|---|---|
| **Duración** | **70 horas** (8 ECTS) · ≈ 20 h de teoría y 50 h de prácticas |
| **Resultados de aprendizaje** | 4 (RA1 a RA4). Consulta la [guía](/guia/ra-ce/) |
| **Profesorado** | Especialidad de **Informática** |
| **Entorno de laboratorio** | AWS Academy Learner Lab (VPC, EC2, ELB, Route 53, CloudFront, CloudWatch) · Debian 13 · OpenTofu · strongSwan, WireGuard y FRRouting · nftables y Suricata |
| **Proyecto común** | [La red de TaquillaAlacant](/guia/proyecto-taquilla/) |

> [!NOTE]
> Este módulo comparte empresa con [Bases de datos y almacenamiento en la nube (5162)](https://lorenalresusta.github.io/BBDD-Nube/): allí se llevaron los **datos** de TaquillaAlacant a la nube; aquí construyes la **red** por la que viajan. El [portal de FP](https://lorenalresusta.github.io/FP/) reúne todas las asignaturas.

## El hilo del módulo

```mermaid
flowchart LR
    A[Red virtual<br/>subredes y reglas<br/>UD01] --> B[Nombres<br/>DNS<br/>UD02]
    B --> C[Salida a Internet<br/>IP públicas y NAT<br/>UD03]
    C --> D[Balanceo, escalado<br/>y caché<br/>UD04]
    D --> E[Unir redes<br/>y acceso privado<br/>UD05]
    E --> F[Oficina y otras nubes<br/>VPN y BGP<br/>UD06]
    F --> G[Seguridad<br/>perimetral<br/>UD07]
    G --> H[Vigilar y<br/>automatizar<br/>UD08]
```

## Unidades didácticas

<div class="sad-cards">
  <div class="sad-card"><span class="sad-card-ra">RA1 · 10 h</span><h3>UD01 · Redes virtuales</h3><p>Planificación de direcciones, VPC y subredes por zona, tablas de rutas, puerta de enlace a Internet, grupos de seguridad y ACL de red.</p><div class="sad-card-links"><a href="ud01-redes-virtuales/ud01-teoria/">Teoría</a> · <a href="ud01-redes-virtuales/ud01-practicas/">Prácticas</a> · <a href="ud01-redes-virtuales/ud01-juego/">Juego</a></div></div>
  <div class="sad-card"><span class="sad-card-ra">RA1 · RA2 · 7 h</span><h3>UD02 · DNS en la nube</h3><p>Zonas públicas y privadas, subzonas y delegación, registros y alias, resolución dentro de la VPC y opciones DHCP.</p><div class="sad-card-links"><a href="ud02-dns/ud02-teoria/">Teoría</a> · <a href="ud02-dns/ud02-practicas/">Prácticas</a> · <a href="ud02-dns/ud02-juego/">Juego</a></div></div>
  <div class="sad-card"><span class="sad-card-ra">RA2 · 7 h</span><h3>UD03 · Direcciones públicas y NAT</h3><p>IP privadas fijas, IP elásticas, NAT gestionado frente a instancia NAT, IPv6 y acceso de administración sin abrir puertos.</p><div class="sad-card-links"><a href="ud03-direccionamiento-nat/ud03-teoria/">Teoría</a> · <a href="ud03-direccionamiento-nat/ud03-practicas/">Prácticas</a> · <a href="ud03-direccionamiento-nat/ud03-juego/">Juego</a></div></div>
  <div class="sad-card"><span class="sad-card-ra">RA2 · 11 h</span><h3>UD04 · Balanceo, escalado y caché perimetral</h3><p>Balanceadores de aplicación y de red, grupos de destino, escalado horizontal y vertical, y CDN con CloudFront.</p><div class="sad-card-links"><a href="ud04-balanceo-escalado/ud04-teoria/">Teoría</a> · <a href="ud04-balanceo-escalado/ud04-practicas/">Prácticas</a> · <a href="ud04-balanceo-escalado/ud04-juego/">Juego</a></div></div>
  <div class="sad-card"><span class="sad-card-ra">RA1 · RA3 · 8 h</span><h3>UD05 · Interconexión y acceso privado</h3><p>Emparejamiento de VPC, concentradores de tránsito, puntos de enlace y PrivateLink, políticas de punto de enlace.</p><div class="sad-card-links"><a href="ud05-interconexion/ud05-teoria/">Teoría</a> · <a href="ud05-interconexion/ud05-practicas/">Prácticas</a> · <a href="ud05-interconexion/ud05-juego/">Juego</a></div></div>
  <div class="sad-card"><span class="sad-card-ra">RA1 · RA3 · 11 h</span><h3>UD06 · Redes híbridas</h3><p>VPN de sitio a sitio con IPsec, VPN de punto a sitio con WireGuard, enlaces dedicados, BGP y rutas dinámicas.</p><div class="sad-card-links"><a href="ud06-redes-hibridas/ud06-teoria/">Teoría</a> · <a href="ud06-redes-hibridas/ud06-practicas/">Prácticas</a> · <a href="ud06-redes-hibridas/ud06-juego/">Juego</a></div></div>
  <div class="sad-card"><span class="sad-card-ra">RA2 · RA4 · 9 h</span><h3>UD07 · Seguridad perimetral</h3><p>Defensa en capas, cortafuegos de inspección, enrutamiento de entrada, WAF con reglas OWASP e IPS con Suricata.</p><div class="sad-card-links"><a href="ud07-seguridad-perimetral/ud07-teoria/">Teoría</a> · <a href="ud07-seguridad-perimetral/ud07-practicas/">Prácticas</a> · <a href="ud07-seguridad-perimetral/ud07-juego/">Juego</a></div></div>
  <div class="sad-card"><span class="sad-card-ra">RA1 · RA4 · 7 h</span><h3>UD08 · Monitorización y automatización</h3><p>Registros de flujo, análisis con Athena, alarmas de salud y conectividad, auditoría automática y práctica final.</p><div class="sad-card-links"><a href="ud08-monitorizacion/ud08-teoria/">Teoría</a> · <a href="ud08-monitorizacion/ud08-practicas/">Prácticas</a> · <a href="ud08-monitorizacion/ud08-juego/">Juego</a></div></div>
</div>

## Tu progreso

Cada unidad tiene un **juego** con tres retos: quiz, parejas y caza de errores. Complétalos para ganar su medalla y subir de nivel. Las marcas se guardan solo en este navegador.

{{< progreso >}}

## Relación entre unidades y resultados de aprendizaje

| Unidad | RA1 | RA2 | RA3 | RA4 | Horas |
|---|:-:|:-:|:-:|:-:|--:|
| UD01 Redes virtuales | ● | ○ | | ○ | 10 |
| UD02 DNS en la nube | ● | ● | | | 7 |
| UD03 Direcciones públicas y NAT | | ● | | | 7 |
| UD04 Balanceo, escalado y caché perimetral | | ● | | | 11 |
| UD05 Interconexión y acceso privado | ● | | ● | ○ | 8 |
| UD06 Redes híbridas | ● | | ● | | 11 |
| UD07 Seguridad perimetral | ○ | ● | | ● | 9 |
| UD08 Monitorización y automatización | ● | | | ● | 7 |
| **Total** | | | | | **70** |

● contribución principal · ○ contribución secundaria. El detalle por criterio está en [Resultados de aprendizaje y criterios de evaluación](/guia/ra-ce/).
