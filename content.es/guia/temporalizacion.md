---
title: "Temporalización"
weight: 3
bookToc: true
---

# Temporalización

El módulo tiene **70 horas** según el real decreto. Con 4 horas semanales ocupa unas **18 semanas**. Si tu comunidad autónoma le asigna más horas (la Comunitat Valenciana, por ejemplo, amplía los módulos del curso), dedícalas a los **retos** y a la **práctica final**, que están pensados para crecer.

| Unidad | RA | Teoría | Prácticas | Total | Semanas (4 h/sem) |
|---|---|--:|--:|--:|---|
| [UD01 Redes virtuales](/ud01-redes-virtuales/) | RA1 | 3 h | 7 h | 10 h | 1-3 |
| [UD02 DNS en la nube](/ud02-dns/) | RA1, RA2 | 2 h | 5 h | 7 h | 3-4 |
| [UD03 Direcciones públicas y NAT](/ud03-direccionamiento-nat/) | RA2 | 2 h | 5 h | 7 h | 5-6 |
| [UD04 Balanceo, escalado y caché perimetral](/ud04-balanceo-escalado/) | RA2 | 3 h | 8 h | 11 h | 7-9 |
| [UD05 Interconexión y acceso privado](/ud05-interconexion/) | RA1, RA3 | 2,5 h | 5,5 h | 8 h | 10-11 |
| [UD06 Redes híbridas](/ud06-redes-hibridas/) | RA1, RA3 | 3,5 h | 7,5 h | 11 h | 12-14 |
| [UD07 Seguridad perimetral](/ud07-seguridad-perimetral/) | RA2, RA4 | 2,5 h | 6,5 h | 9 h | 15-16 |
| [UD08 Monitorización y automatización](/ud08-monitorizacion/) | RA1, RA4 | 1,5 h | 5,5 h | 7 h | 17-18 |
| **Total** | | **20 h** | **50 h** | **70 h** | **18** |

## Por qué en este orden

1. **Primero la red y sus reglas** (UD01): todo lo demás vive dentro de una VPC.
2. **Después los nombres** (UD02): a partir de aquí cada recurso se llama por su nombre, no por su IP.
3. **Entrada y salida de Internet** (UD03 y UD04): cómo sale lo privado y cómo entra el público, repartido y en caché.
4. **Unir redes** (UD05 y UD06): primero dentro de la nube y luego con la oficina, con rutas dinámicas.
5. **Proteger y vigilar** (UD07 y UD08): con la topología completa, se añaden las capas de inspección, se registran los flujos y se automatiza la auditoría.

## Consejos para no agotar el crédito del laboratorio

- Las prácticas están pensadas para **crear, comprobar y destruir** en la misma sesión con OpenTofu.
- Los recursos que **cobran por hora aunque no se usen** (NAT gestionado, balanceadores, puntos de enlace de interfaz, conexiones VPN gestionadas) aparecen marcados con 💶 en las prácticas.
- Al empezar cada sesión, mira el gasto acumulado en la página del laboratorio.
