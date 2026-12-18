# UD01 · Práctica 1.4: grupos de seguridad por función y ACL de la capa de datos.

# --- Grupos de seguridad ---------------------------------------------------
resource "aws_security_group" "alb" {
  name        = "ta-${var.alumno}-sg-alb"
  description = "Balanceador: web publica"
  vpc_id      = module.red.vpc_id
}

resource "aws_security_group" "web" {
  name        = "ta-${var.alumno}-sg-web"
  description = "Servidores web: solo desde el balanceador"
  vpc_id      = module.red.vpc_id
}

resource "aws_security_group" "db" {
  name        = "ta-${var.alumno}-sg-db"
  description = "PostgreSQL: solo desde los servidores web"
  vpc_id      = module.red.vpc_id
}

locals {
  entrada = {
    alb_http  = { sg = aws_security_group.alb.id, puerto = 80, cidr = "0.0.0.0/0", desde = null }
    alb_https = { sg = aws_security_group.alb.id, puerto = 443, cidr = "0.0.0.0/0", desde = null }
    web_alb   = { sg = aws_security_group.web.id, puerto = 80, cidr = null, desde = aws_security_group.alb.id }
    db_web    = { sg = aws_security_group.db.id, puerto = 5432, cidr = null, desde = aws_security_group.web.id }
  }
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each                     = local.entrada
  security_group_id            = each.value.sg
  ip_protocol                  = "tcp"
  from_port                    = each.value.puerto
  to_port                      = each.value.puerto
  cidr_ipv4                    = each.value.cidr
  referenced_security_group_id = each.value.desde
  tags                         = { Name = each.key }
}

# Salida: el balanceador solo habla con la web y la web con la base de datos y con Internet (443)
resource "aws_vpc_security_group_egress_rule" "alb_a_web" {
  security_group_id            = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.web.id
}

resource "aws_vpc_security_group_egress_rule" "web_a_db" {
  security_group_id            = aws_security_group.web.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.db.id
}

resource "aws_vpc_security_group_egress_rule" "web_https" {
  security_group_id = aws_security_group.web.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0" # actualizaciones a través de la NAT (UD03)
}

# --- ACL de red de la capa de datos ----------------------------------------
resource "aws_network_acl" "datos" {
  vpc_id     = module.red.vpc_id
  subnet_ids = module.red.subredes["datos"]
  tags       = { Name = "ta-${var.alumno}-nacl-datos" }

  # Entrada: PostgreSQL desde la capa de aplicación (10.20.10.0/24 y 10.20.11.0/24)
  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "10.20.10.0/23"
    from_port  = 5432
    to_port    = 5432
  }

  # Salida: respuestas a los puertos efímeros de la capa de aplicación
  egress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "10.20.10.0/23"
    from_port  = 1024
    to_port    = 65535
  }
  # Todo lo demás lo deniega la regla implícita «*»
}
