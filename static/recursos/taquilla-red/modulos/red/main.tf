# Módulo de red de TaquillaAlacant: VPC con tres capas (pública, aplicación y datos) en N zonas.
# Uso:
#   module "red" {
#     source  = "../modulos/red"
#     nombre  = "ta-${var.alumno}-prod"
#     cidr    = "10.20.0.0/16"
#     zonas   = 2
#     nat     = "ninguno"   # "ninguno" | "gestionado" (UD03)
#   }

variable "nombre" {
  description = "Prefijo de los nombres (ta-<alumno>-<entorno>)"
  type        = string
}

variable "cidr" {
  description = "Rango de la VPC; debe ser /16 para que encajen las subredes /24"
  type        = string
  validation {
    condition     = endswith(var.cidr, "/16")
    error_message = "El plan de direcciones usa una VPC /16."
  }
}

variable "zonas" {
  description = "Número de zonas de disponibilidad (2 o 3)"
  type        = number
  default     = 2
}

variable "nat" {
  description = "Salida a Internet de la capa de aplicación: ninguno o gestionado"
  type        = string
  default     = "ninguno"
  validation {
    condition     = contains(["ninguno", "gestionado"], var.nat)
    error_message = "nat debe ser «ninguno» o «gestionado»."
  }
}

data "aws_availability_zones" "disponibles" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.disponibles.names, 0, var.zonas)
  # Tercer octeto de cada capa: pública 0-9, aplicación 10-19, datos 20-29
  capas = { publica = 0, app = 10, datos = 20 }
  subredes = merge([
    for capa, base in local.capas : {
      for i, az in local.azs : "${capa}-${substr(az, -1, 1)}" => {
        capa = capa
        az   = az
        cidr = cidrsubnet(var.cidr, 8, base + i)
      }
    }
  ]...)
}

resource "aws_vpc" "this" {
  cidr_block           = var.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = var.nombre }
}

resource "aws_subnet" "this" {
  for_each                = local.subredes
  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = false # nadie recibe IP pública sin pedirla
  tags = {
    Name = "${var.nombre}-${each.key}"
    Capa = each.value.capa
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.nombre}-igw" }
}

# Tabla pública: todo lo que no es de la VPC sale por la puerta de enlace a Internet
resource "aws_route_table" "publica" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }
  tags = { Name = "${var.nombre}-rt-publica" }
}

# Una tabla por capa privada; la de aplicación recibe la ruta por NAT si se pide
resource "aws_route_table" "app" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.nombre}-rt-app" }
}

resource "aws_route_table" "datos" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.nombre}-rt-datos" } # sin salida a Internet
}

resource "aws_route_table_association" "this" {
  for_each  = local.subredes
  subnet_id = aws_subnet.this[each.key].id
  route_table_id = {
    publica = aws_route_table.publica.id
    app     = aws_route_table.app.id
    datos   = aws_route_table.datos.id
  }[each.value.capa]
}

# NAT gestionado (UD03) 💶: uno solo, en la primera zona, para ahorrar en el laboratorio
resource "aws_eip" "nat" {
  count  = var.nat == "gestionado" ? 1 : 0
  domain = "vpc"
  tags   = { Name = "${var.nombre}-eip-nat" }
}

resource "aws_nat_gateway" "this" {
  count         = var.nat == "gestionado" ? 1 : 0
  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.this["publica-${substr(local.azs[0], -1, 1)}"].id
  tags          = { Name = "${var.nombre}-nat" }
  depends_on    = [aws_internet_gateway.this]
}

resource "aws_route" "app_nat" {
  count                  = var.nat == "gestionado" ? 1 : 0
  route_table_id         = aws_route_table.app.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[0].id
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "subredes" {
  description = "Identificadores de subred por capa, en el orden de las zonas"
  value = {
    for capa in keys(local.capas) : capa => [
      for k, s in aws_subnet.this : s.id if local.subredes[k].capa == capa
    ]
  }
}

output "tablas" {
  value = {
    publica = aws_route_table.publica.id
    app     = aws_route_table.app.id
    datos   = aws_route_table.datos.id
  }
}
