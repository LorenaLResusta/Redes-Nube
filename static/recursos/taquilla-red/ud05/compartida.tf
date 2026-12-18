# UD05 · Práctica 5.1: VPC de servicios compartidos emparejada con producción.
# Va junto al main.tf de la UD01 (usa module.red como VPC de producción).

module "compartida" {
  source = "../modulos/red"
  nombre = "ta-${var.alumno}-comp"
  cidr   = "10.30.0.0/16"
  zonas  = 2
}

resource "aws_vpc_peering_connection" "prod_comp" {
  vpc_id      = module.red.vpc_id        # solicitante
  peer_vpc_id = module.compartida.vpc_id # aceptante
  auto_accept = true                     # misma cuenta y región
  tags        = { Name = "ta-${var.alumno}-pcx-prod-comp" }
}

resource "aws_vpc_peering_connection_options" "dns" {
  vpc_peering_connection_id = aws_vpc_peering_connection.prod_comp.id
  requester {
    allow_remote_vpc_dns_resolution = true
  }
  accepter {
    allow_remote_vpc_dns_resolution = true
  }
}

# Rutas en los dos lados: solo las capas que lo necesitan
resource "aws_route" "prod_a_comp" {
  for_each                  = { app = module.red.tablas.app, datos = module.red.tablas.datos }
  route_table_id            = each.value
  destination_cidr_block    = "10.30.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.prod_comp.id
}

resource "aws_route" "comp_a_prod" {
  route_table_id            = module.compartida.tablas.app
  destination_cidr_block    = "10.20.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.prod_comp.id
}

# El servidor de monitorización (VPC compartida) consulta el puerto 9100 de los servidores web
resource "aws_security_group" "monitor" {
  name        = "ta-${var.alumno}-sg-monitor"
  description = "Monitorizacion en la VPC compartida"
  vpc_id      = module.compartida.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "monitor_a_web" {
  security_group_id            = aws_security_group.monitor.id
  ip_protocol                  = "tcp"
  from_port                    = 9100
  to_port                      = 9100
  referenced_security_group_id = aws_security_group.web.id # grupo de la VPC emparejada
}

resource "aws_vpc_security_group_ingress_rule" "web_desde_monitor" {
  security_group_id            = aws_security_group.web.id
  ip_protocol                  = "tcp"
  from_port                    = 9100
  to_port                      = 9100
  referenced_security_group_id = aws_security_group.monitor.id
}
