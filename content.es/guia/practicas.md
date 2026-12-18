---
title: "Cómo son las prácticas"
weight: 6
bookToc: true
---

# Cómo son las prácticas y cómo se evalúan

Cada unidad tiene una página de **prácticas**. Son la parte principal del módulo: los criterios de evaluación se demuestran **haciendo** (desplegando redes, rompiendo la conectividad a propósito y encontrando por qué), no memorizando definiciones.

## 1. Tipos de práctica

| Tipo | Qué es | Cómo se trabaja |
|---|---|---|
| **Guiada** | Se presenta el procedimiento paso a paso. Su objetivo es aprender la técnica. | En clase. Se comprueba al final de la sesión con la lista de comprobación. |
| **Autónoma** | Un problema parecido sin el procedimiento. Su objetivo es aplicar la técnica. | Individual. Se entrega y se evalúa. |
| **Reto** | Un problema abierto o con una dificultad extra. Exige analizar y decidir. | Opcional o para subir nota. Se defiende oralmente. |
| **Proyecto** | La tarea de la red de TaquillaAlacant de la unidad. | Individual o por parejas. Forma parte del proyecto final. |

La dificultad se indica con tres puntos: ●○○ básico, ●●○ intermedio y ●●● avanzado.

## 2. Estructura de una práctica

{{< practica num="X.Y" tipo="Guiada" duracion="Tiempo orientativo" nivel="2" ra="RAx: criterios" entorno="Software y versión" entrega="Qué hay que entregar" >}}

1. **Objetivo.** Qué competencia se desarrolla.
2. **Contexto.** La situación profesional que se plantea.
3. **Desarrollo** (guiadas) o **Enunciado** (autónomas y retos).
4. **Comprobación.** Pruebas que demuestran que el resultado es correcto.
5. **Errores habituales.** Problemas frecuentes y cómo diagnosticarlos.
6. **Ampliación.** Una variación para aplicar lo aprendido por tu cuenta.

> [!TIP]
> Lee la **Comprobación** antes de empezar: te dice exactamente qué tienes que conseguir.

## 3. Repositorio de entregas

Todo va en un único repositorio Git **privado** por alumno, `red-taquilla-<tu-usuario>`, con acceso de lectura para la profesora:

- Una carpeta por unidad (`ud01/` a `ud08/`) con el código de OpenTofu, los scripts, el informe en Markdown y las evidencias de cada práctica.
- La carpeta `red/` con el módulo de red del proyecto, que va creciendo unidad a unidad.

## 4. Normas para las entregas

- Los informes se escriben en **Markdown** y se leen bien en GitHub.
- Las evidencias son **texto de la terminal** (`orden > evidencias/fichero.txt 2>&1`) o capturas donde se vean la orden y la salida.
- **Ningún secreto** en un repositorio: contraseñas, tokens, claves privadas y ficheros de estado de OpenTofu se quedan fuera (`.gitignore`). Un secreto subido una vez se considera filtrado aunque lo borres después.
- El código de OpenTofu debe pasar `tofu fmt -check` y `tofu validate`, y cada carpeta debe explicar en su `README` cómo desplegar, comprobar y destruir.
- Cada práctica termina con la **limpieza**: incluye la salida de `tofu destroy` o de las órdenes de borrado.

## 5. Rúbrica de las prácticas entregables

| Criterio | Peso | Excelente (10) | Adecuado (6-8) | Insuficiente (0-4) |
|---|--:|---|---|---|
| **Funciona** | 40 % | Se despliega con `tofu apply` sin pasos manuales y hace lo pedido | Funciona con pequeños ajustes | No funciona o no hace lo pedido |
| **Comprobación** | 20 % | Evidencias completas (`dig`, `traceroute`, `curl`, `tcpdump`…), incluida una prueba de fallo y su recuperación | Faltan algunas evidencias | Sin evidencias |
| **Buenas prácticas** | 20 % | Sin secretos, reglas mínimas (nada abierto a `0.0.0.0/0` sin motivo), etiquetas y módulos reutilizables | Alguna mala práctica menor | Secretos en claro o permisos excesivos |
| **Documentación** | 10 % | README claro: requisitos, uso, verificación y vuelta atrás | Incompleta | Sin documentación |
| **Defensa** | 10 % | Explica cada decisión y responde a cambios en directo | Explica con dudas | No sabe explicar lo entregado |

## 6. Evaluación del módulo

| Instrumento | Peso | RA |
|---|--:|---|
| Pruebas teórico-prácticas por unidad (8) | 30 % | RA1-RA4 |
| Prácticas autónomas, retos e informes | 25 % | RA1-RA4 |
| **Proyecto: la red de TaquillaAlacant** (tareas de cada unidad y práctica final) | 45 % | RA1-RA4 |

Para aprobar se necesita al menos un 5 en cada RA. Las prácticas guiadas no se califican, pero lo que trabajan **entra en las pruebas**.
