# Cabecera común de las prácticas de Redes en la nube (5163) · TaquillaAlacant
terraform {
  required_version = ">= 1.8"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "alumno" {
  description = "Tu usuario en minúsculas, sin espacios (ej.: lmartinez)"
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,20}$", var.alumno))
    error_message = "Solo minúsculas y números, de 3 a 21 caracteres, empezando por letra."
  }
}

variable "region" {
  description = "Región del laboratorio (us-east-1 o us-west-2)"
  type        = string
  default     = "us-east-1"
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Proyecto = "TaquillaAlacant"
      Alumno   = var.alumno
      Modulo   = "5163"
    }
  }
}

# Imagen de Debian 13 más reciente publicada por el proyecto Debian
data "aws_ami" "debian" {
  most_recent = true
  owners      = ["136693071363"] # cuenta oficial de Debian
  filter {
    name   = "name"
    values = ["debian-13-amd64-*"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}
