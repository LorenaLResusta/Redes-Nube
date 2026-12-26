---
title: "UD02. DNS en la nube"
weight: 20
---

# UD02 · DNS en la nube

Nadie se aprende direcciones IP: los clientes escriben `www.taquilla…` y los servidores buscan `db.taquilla.internal`. En esta unidad montas el DNS de TaquillaAlacant con **Route 53**: una zona **privada** que solo existe dentro de la VPC, una zona **pública** con una **subzona delegada**, y registros que reparten el tráfico y dejan de responder con un servidor caído.

{{< ra "RA1:c" "RA2:b" >}}

| Página | Contenido |
|---|---|
| [Teoría](/ud02-dns/ud02-teoria/) | Repaso de DNS, el resolvedor de la VPC, zonas públicas y privadas, subzonas y delegación, tipos de registro y alias, políticas de enrutamiento y comprobaciones de estado, DNS híbrido (2 h) |
| [Prácticas](/ud02-dns/ud02-practicas/) | Zona privada enlazada a la VPC, zona pública con subzona delegada, registros ponderados con comprobación de estado y tarea del proyecto (5 h) |
| [Juego](/ud02-dns/ud02-juego/) | Quiz, parejas y caza de errores para ganar la medalla |

**Duración:** 7 horas (2 h de teoría y 5 h de prácticas).
