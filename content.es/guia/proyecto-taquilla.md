---
title: "Proyecto: la red de TaquillaAlacant"
weight: 5
bookToc: true
---

# Proyecto transversal: la red de TaquillaAlacant

**TaquillaAlacant** es una empresa ficticia de Alicante que vende entradas para conciertos, teatro, partidos y actos de las fiestas. En [Bases de datos y almacenamiento en la nube](https://lorenalresusta.github.io/BBDD-Nube/guia/proyecto-taquilla/) llevó sus datos a la nube. Ahora necesita una **red** a la altura: la web de venta debe aguantar los picos de las Hogueras, la oficina de la calle San Vicente tiene que seguir trabajando contra los sistemas de la nube como si estuvieran en la sala de al lado, y nadie de fuera debe poder llegar a la base de datos.

Eres la persona responsable de la **red en la nube**. Al final del módulo entregarás la red completa descrita en OpenTofu, documentada y vigilada.

## Requisitos de la empresa

| Necesidad | Qué significa para la red | Unidad |
|---|---|---|
| Separar lo público de lo privado | VPC con subredes públicas, de aplicación y de datos, en dos zonas de disponibilidad | UD01 |
| Que solo pase lo imprescindible | Grupos de seguridad por función y ACL de red por capa | UD01 |
| Llamar a cada servicio por su nombre | Zona privada `taquilla.internal` y zona pública con subzonas | UD02 |
| Que los servidores privados se actualicen sin ser accesibles | Salida a Internet por NAT; administración sin puerto 22 abierto | UD03 |
| Aguantar 20 veces más visitas en las fiestas | Balanceador, escalado automático y CDN para carteles y páginas | UD04 |
| Que monitorización y copias vivan aparte | VPC de servicios compartidos emparejada; acceso privado a S3 | UD05 |
| Que la oficina y la nube sean una sola red | VPN de sitio a sitio con BGP y VPN para el personal que teletrabaja | UD06 |
| Frenar ataques a la web | Cortafuegos de inspección, WAF e IPS | UD07 |
| Saber qué pasa y enterarse antes que los clientes | Registros de flujo, alarmas y auditoría automática | UD08 |

## El plan de direcciones

| Red | Rango | Dónde |
|---|---|---|
| VPC producción | `10.20.0.0/16` | AWS `us-east-1` |
| VPC servicios compartidos | `10.30.0.0/16` | AWS `us-east-1` |
| Oficina de Alicante | `192.168.50.0/24` | Simulada con una VPC en `us-west-2` o con `red-lab` |
| Clientes VPN (teletrabajo) | `10.99.0.0/24` | Túnel WireGuard |

Dentro de la VPC de producción, cada capa ocupa un `/24` por zona:

| Capa | Zona a | Zona b | Rutas |
|---|---|---|---|
| Pública (balanceador, NAT) | `10.20.0.0/24` | `10.20.1.0/24` | `0.0.0.0/0` → puerta de enlace a Internet |
| Aplicación (servidores web) | `10.20.10.0/24` | `10.20.11.0/24` | `0.0.0.0/0` → NAT |
| Datos (base de datos) | `10.20.20.0/24` | `10.20.21.0/24` | Sin salida a Internet |

## La red al final del módulo

```mermaid
flowchart TB
    U((Público)) --> CF[CloudFront]
    CF --> WAF{{WAF}}
    WAF --> ALB[Balanceador<br/>subredes públicas]
    ALB --> ASG[Grupo de autoescalado<br/>subredes de aplicación]
    ASG --> DB[(Datos<br/>subredes de datos)]
    ASG -- NAT --> I((Internet))
    subgraph Comp["VPC servicios compartidos"]
      MON[Monitorización]
    end
    MON <-- peering --> ASG
    ASG -. punto de enlace .-> S3[(S3)]
    OF[Oficina<br/>192.168.50.0/24] <-- IPsec + BGP --> ASG
    TT[Teletrabajo] -- WireGuard --> ASG
```

## Lo que haces en cada unidad

| Unidad | Tarea del proyecto | Entregable |
|---|---|---|
| UD01 | La VPC de producción con sus capas, rutas y reglas | Módulo OpenTofu `red/` y matriz de flujos |
| UD02 | Zona privada y zona pública con subzonas | Registros y pruebas con `dig` |
| UD03 | Salida por NAT y administración sin SSH | Comparativa de coste NAT gestionado / instancia NAT |
| UD04 | Web de venta balanceada, escalable y con CDN | Prueba de carga y cabeceras de caché |
| UD05 | VPC de servicios compartidos y acceso privado a S3 | Política de bucket limitada al punto de enlace |
| UD06 | Oficina conectada por IPsec con BGP; VPN de teletrabajo | Tabla de rutas aprendidas y prueba de caída del túnel |
| UD07 | Capas de inspección delante de la web | Informe de ataques bloqueados |
| UD08 | Registros, alarmas y auditoría automática | Práctica final: la red completa |

## Recursos del proyecto

La cabecera común de OpenTofu, el módulo de red reutilizable y la aplicación de prueba que instala cada servidor web al arrancar:

{{< descarga "recursos/taquilla-red/base/versiones.tf" >}}
{{< descarga "recursos/taquilla-red/modulos/red/main.tf" >}}
{{< descarga "recursos/taquilla-red/base/web.sh" >}}

> [!IMPORTANT]
> El proyecto se entrega en **un único repositorio Git privado** por alumno (`red-taquilla-<alumno>`), con una carpeta por unidad (`ud01/`, `ud02/`…) que contiene el código de OpenTofu, los scripts, el informe en Markdown y las capturas. El estado de OpenTofu y las credenciales **no** se suben.
