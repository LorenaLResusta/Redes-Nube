# UD01 · Práctica 1.3: la VPC de producción como código.
# Copia aquí versiones.tf (base/) y la carpeta modulos/ al lado de ud01/.

module "red" {
  source = "../modulos/red"
  nombre = "ta-${var.alumno}-prod"
  cidr   = "10.20.0.0/16"
  zonas  = 2
  nat    = "ninguno"
}

output "vpc_id" {
  value = module.red.vpc_id
}

output "subredes" {
  value = module.red.subredes
}
