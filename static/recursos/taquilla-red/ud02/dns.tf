# UD02 · Práctica 2.1: zona privada taquilla.internal enlazada a la VPC de producción.
# Va en la misma carpeta que el main.tf de la UD01 (usa module.red).

resource "aws_route53_zone" "interna" {
  name    = "taquilla.internal"
  comment = "Nombres internos de TaquillaAlacant"
  vpc {
    vpc_id = module.red.vpc_id
  }
}

variable "ip_db" {
  description = "IP privada fija de la base de datos (capa de datos, zona a)"
  type        = string
  default     = "10.20.20.10"
}

resource "aws_route53_record" "db" {
  zone_id = aws_route53_zone.interna.zone_id
  name    = "db.taquilla.internal"
  type    = "A"
  ttl     = 60
  records = [var.ip_db]
}

resource "aws_route53_record" "bd" {
  zone_id = aws_route53_zone.interna.zone_id
  name    = "bd.taquilla.internal"
  type    = "CNAME"
  ttl     = 300
  records = [aws_route53_record.db.fqdn]
}

# Pares clave-valor para que otros servicios descubran la configuración
resource "aws_route53_record" "config" {
  zone_id = aws_route53_zone.interna.zone_id
  name    = "_config.taquilla.internal"
  type    = "TXT"
  ttl     = 300
  records = ["entorno=prod", "propietario=sistemas", "bd=db.taquilla.internal:5432"]
}

resource "aws_route53_record" "srv_postgres" {
  zone_id = aws_route53_zone.interna.zone_id
  name    = "_postgresql._tcp.taquilla.internal"
  type    = "SRV"
  ttl     = 300
  records = ["0 10 5432 db.taquilla.internal"]
}

# Dominio de búsqueda: los servidores pueden escribir «db» a secas
resource "aws_vpc_dhcp_options" "taquilla" {
  domain_name         = "taquilla.internal"
  domain_name_servers = ["AmazonProvidedDNS"]
  tags                = { Name = "ta-${var.alumno}-dhcp" }
}

resource "aws_vpc_dhcp_options_association" "taquilla" {
  vpc_id          = module.red.vpc_id
  dhcp_options_id = aws_vpc_dhcp_options.taquilla.id
}
