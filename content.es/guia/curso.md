---
title: "El curso de especialización"
weight: 7
bookToc: true
---

# El curso de especialización en Recursos y servicios en la nube

El [Real Decreto 145/2026, de 25 de febrero](https://www.boe.es/boe/dias/2026/02/28/pdfs/BOE-A-2026-4673.pdf), establece este curso de especialización de **grado superior** (700 horas, 41 ECTS). Pueden acceder, entre otros, quienes tengan el título de Técnico Superior en **Administración de Sistemas Informáticos en Red**, **Desarrollo de Aplicaciones Multiplataforma**, **Desarrollo de Aplicaciones Web** o **Sistemas de Telecomunicaciones e Informáticos**.

## Los módulos

| Código | Módulo | Horas | Especialidad del profesorado | Apuntes |
|---|---|--:|---|---|
| 5160 | Fundamentos y configuración inicial de servicios en la nube | 70 | Sistemas y Aplicaciones Informáticas | |
| 5161 | Administración de recursos de computación en la nube | 70 | Sistemas y Aplicaciones Informáticas | |
| 5162 | Administración de bases de datos y almacenamiento en la nube | 100 | Informática | [BBDD y almacenamiento en la nube](https://lorenalresusta.github.io/BBDD-Nube/) |
| 5163 | **Administración de redes en la nube** | 70 | Informática | Estás aquí |
| 5164 | Despliegue de servicios administrados en la nube | 40 | Sistemas y Aplicaciones Informáticas | |

Las horas son las mínimas del real decreto; cada comunidad autónoma puede ampliarlas en su currículo. El curso se completa con formación en empresa.

## Cómo encajan

```mermaid
flowchart LR
    A[5160 Fundamentos<br/>cuentas, IAM, costes] --> B[5161 Computación<br/>instancias, contenedores,<br/>funciones]
    A --> C[5163 Redes<br/>VPC, DNS, balanceo,<br/>híbrido, seguridad]
    A --> D[5162 Datos<br/>almacenamiento y<br/>bases de datos]
    B --> E[5164 Servicios<br/>administrados e IaC]
    C --> E
    D --> E
```

**Fundamentos** abre la cuenta y fija identidades y costes. **Este módulo** construye la red sobre la que se apoyan la **computación** (las instancias y los contenedores viven en tus subredes), los **datos** (las bases de datos en las subredes privadas, el acceso privado a S3) y los **servicios administrados** que se despliegan con infraestructura como código.

| Lo que haces aquí | Dónde se relaciona |
|---|---|
| Subredes privadas y grupos de seguridad (UD01) | BBDD nube: bases de datos sin acceso público |
| Puntos de enlace y política de bucket (UD05) | BBDD nube: almacenamiento de objetos |
| VPN con la oficina (UD06) | BBDD nube: infraestructura de datos de nube híbrida |
| OpenTofu en todas las unidades | Metodología DevOps: entornos como código |
