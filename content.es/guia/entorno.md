---
title: "Entorno de trabajo"
weight: 4
bookToc: true
---

# Entorno de trabajo

Trabajas con **dos entornos** que se complementan:

| Entorno | Para qué | Coste |
|---|---|---|
| **AWS Academy Learner Lab** | La red real del proveedor: VPC, subredes, rutas, grupos de seguridad, IP elásticas, balanceadores, Route 53, CloudFront, puntos de enlace, registros de flujo y CloudWatch | Crédito educativo limitado por alumno |
| **Máquina local `red-lab`** (Debian 13 en VirtualBox) | Lo que en una empresa serían **equipos físicos**: el router de la oficina, los enlaces con el proveedor, BGP y OSPF, el cliente VPN | Gratis |

```mermaid
flowchart LR
    subgraph Local["Tu equipo · red-lab (Debian 13)"]
      FRR[Routers FRRouting<br/>en contenedores]
      WG[Cliente WireGuard]
      TF[OpenTofu + AWS CLI]
    end
    subgraph AWS["AWS · us-east-1 (Learner Lab)"]
      subgraph VPC1["VPC producción 10.20.0.0/16"]
        ALB[Balanceador]
        APP[Servidores web]
      end
      subgraph VPC2["VPC «oficina» 192.168.50.0/24"]
        RTR[Router de la oficina<br/>strongSwan + FRR]
      end
      CF[CloudFront]
      R53[Route 53]
    end
    TF -- API --> AWS
    WG -- túnel cifrado --> VPC1
    RTR <-- IPsec + BGP --> VPC1
    CF --> ALB
```

## 1. AWS Academy Learner Lab

La profesora te invita al curso de AWS Academy. Desde el curso abres **Modules → Learner Lab → Start Lab**; cuando el indicador se pone en verde, el enlace **AWS** abre la consola.

Lo que debes saber del laboratorio. Léelo también en el documento *Learner Lab – Foundation Services* del propio curso, porque las restricciones cambian de un año a otro:

- **Regiones**: solo **`us-east-1`** (Norte de Virginia) y **`us-west-2`** (Oregón). En un proyecto real para una empresa española elegirías una región europea (por ejemplo `eu-south-2`, España).
- **IAM muy limitado**: no puedes crear usuarios ni roles. Para EC2 usarás el perfil de instancia **`LabInstanceProfile`** y, cuando un servicio pida un rol, **`LabRole`**.
- **Servicios de red no disponibles o limitados**: algunos servicios gestionados (por ejemplo AWS Network Firewall, Transit Gateway, Client VPN, Direct Connect o el registro de dominios) pueden no estar permitidos. Por eso cada práctica que los necesita trae **una variante con software libre** sobre EC2 (nftables, Suricata, strongSwan, WireGuard, FRRouting) que funciona siempre, y la variante con el servicio gestionado para quien lo tenga disponible. Las dos cumplen los criterios de evaluación.
- **Sesiones**: cada sesión dura unas horas. Al terminar se paran las instancias EC2, pero **otros recursos siguen existiendo y consumiendo crédito** (NAT gestionado, balanceadores, puntos de enlace de interfaz, IP elásticas sin asociar, zonas de Route 53). Al reiniciar la sesión, las **credenciales cambian**.

> [!CAUTION]
> Si agotas el crédito, la cuenta se bloquea y pierdes **todo**. Cada práctica termina con un apartado de **limpieza**: hazlo siempre. Los recursos marcados con 💶 cobran por hora aunque no los uses.

### Credenciales para la línea de órdenes

En la página del laboratorio, **AWS Details → AWS CLI: Show** muestra un bloque que copias en `~/.aws/credentials` cada vez que empiezas sesión:

```ini
[default]
aws_access_key_id=ASIA...
aws_secret_access_key=...
aws_session_token=...
```

Y fija la región en `~/.aws/config`:

```ini
[default]
region = us-east-1
output = json
```

Comprueba que funciona:

```bash
aws sts get-caller-identity
aws ec2 describe-availability-zones --query 'AvailabilityZones[].ZoneName' --output text
```

> [!TIP]
> **AWS CloudShell** (icono `>_` de la consola) ya trae la CLI con las credenciales cargadas. Es lo más rápido para órdenes sueltas, pero OpenTofu y las prácticas largas van mejor desde `red-lab`.

## 2. La máquina local `red-lab`

| Parámetro | Valor |
|---|---|
| Sistema | Debian 13 (trixie), sin entorno gráfico |
| Recursos | 2 vCPU · 4 GB RAM · 30 GB de disco |
| Red | Adaptador NAT (salida a Internet) + red solo-anfitrión para administrar por SSH |

Instala las herramientas:

```bash
sudo apt update
sudo apt install -y curl unzip jq git dnsutils iproute2 tcpdump traceroute mtr-tiny \
                    nmap wireguard-tools python3-boto3 \
                    charon-systemd strongswan-swanctl libstrongswan-standard-plugins
# AWS CLI v2
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o awscliv2.zip
unzip -q awscliv2.zip && sudo ./aws/install && rm -rf aws awscliv2.zip
# Session Manager plugin (UD03), para entrar en las instancias sin abrir el puerto 22
curl -fsSL "https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb" -o smp.deb
sudo apt install -y ./smp.deb && rm smp.deb
# OpenTofu
curl -fsSL https://get.opentofu.org/install-opentofu.sh -o install-opentofu.sh
chmod +x install-opentofu.sh && sudo ./install-opentofu.sh --install-method deb && rm install-opentofu.sh
aws --version && tofu version && session-manager-plugin --version
```

Instala también **Docker Engine** desde el [repositorio oficial](https://docs.docker.com/engine/install/debian/). Lo usarás en la UD06 para montar una pequeña red de routers con **FRRouting** en contenedores, y en la UD07 para el WAF.

Haz una **instantánea** de la máquina al terminar: en la UD06 tocarás rutas y es fácil dejarla sin red.

| Herramienta | Unidades | Uso |
|---|---|---|
| AWS CLI v2 | Todas | Administración y consultas por línea de órdenes |
| OpenTofu | UD01 – UD08 | La red como código |
| `dig`, `traceroute`, `mtr`, `tcpdump`, `nmap` | Todas | Comprobar resolución, caminos, tráfico y puertos |
| Session Manager plugin | UD03 – UD08 | Entrar en instancias privadas sin SSH abierto |
| FRRouting (Docker) | UD06 | OSPF y BGP entre routers simulados |
| strongSwan, WireGuard | UD06 | VPN de sitio a sitio y de punto a sitio |
| nftables, Suricata | UD07 | Cortafuegos de inspección e IPS |
| Python 3 + boto3 | UD08 | Auditoría automática de la red |

## 3. La red como código con OpenTofu

Todo lo que se crea en las prácticas se describe en ficheros `.tf`. La base común está en el [proyecto](/guia/proyecto-taquilla/):

{{< descarga "recursos/taquilla-red/base/versiones.tf" >}}

El ciclo de trabajo es siempre el mismo:

```bash
export TF_VAR_alumno=lmartinez    # tu usuario, en minúsculas y sin espacios
tofu init
tofu plan
tofu apply
# ...comprobaciones...
tofu destroy
```

> [!WARNING]
> El fichero `terraform.tfstate` guarda el estado y puede contener **secretos** (claves precompartidas de VPN, por ejemplo). No lo subas nunca a un repositorio: añade `*.tfstate*` y `.terraform/` a tu `.gitignore`.

## 4. Convenciones de nombres y etiquetas

| Recurso | Formato | Ejemplo |
|---|---|---|
| VPC | `ta-<alumno>-<entorno>` | `ta-lmartinez-prod` |
| Subred | `ta-<alumno>-<capa>-<zona>` | `ta-lmartinez-app-a` |
| Grupo de seguridad | `ta-<alumno>-sg-<función>` | `ta-lmartinez-sg-web` |
| Balanceador, grupo de destino | `ta-<alumno>-<función>` | `ta-lmartinez-alb` |

Todos los recursos llevan las etiquetas **`Proyecto`**, **`Alumno`** y **`Modulo`**. OpenTofu las pone solas con `default_tags`, y con ellas filtras en la consola y en **Cost Explorer** lo que has creado tú.

## 5. Normas para no gastar el crédito

1. **Etiqueta** todo y **destruye** al acabar (`tofu destroy` o el apartado de limpieza de cada práctica).
2. Instancias **`t3.micro`** o **`t4g.micro`** salvo que la práctica diga otra cosa.
3. El **NAT gestionado**, los **balanceadores**, los **puntos de enlace de interfaz** y las **VPN gestionadas** cobran por hora: créalos solo en la práctica que los pide y destrúyelos al terminar.
4. Desde 2024, **cada dirección IPv4 pública** cobra por hora, esté asociada o no (también las automáticas de las instancias). Usa IP públicas solo donde hagan falta: es uno de los motivos de la UD03.
5. Antes de consultar con **Athena** los registros de flujo, mira cuántos datos va a leer: se paga por datos escaneados.
