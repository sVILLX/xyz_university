# Pruebas de load-tester-sg (generador de carga de la Fase 4).

variables {
  environment = "dev"
  vpc_id      = "vpc-0123456789abcdef0"
}

mock_provider "aws" {
  source = "./tests/mocks"
}

run "sin_load_tester_por_defecto" {
  command = apply

  assert {
    condition     = length(aws_security_group.load_tester) == 0 && length(aws_vpc_security_group_egress_rule.load_tester_http_out) == 0
    error_message = "load-tester-sg no debe existir sin enable_load_tester."
  }

  assert {
    condition     = output.load_tester_sg_id == null
    error_message = "load_tester_sg_id debe ser null sin enable_load_tester."
  }
}

run "load_tester_sale_a_internet_con_ssh_opcional" {
  command = apply

  variables {
    enable_load_tester    = true
    load_tester_ssh_cidrs = ["203.0.113.7/32"]
  }

  assert {
    condition     = aws_security_group.load_tester[0].vpc_id == "vpc-0123456789abcdef0" && aws_security_group.load_tester[0].name == "xyz-dev-load-tester-sg"
    error_message = "load-tester-sg debe vivir en la VPC de networking con el nombre xyz-<ambiente>-load-tester-sg."
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.load_tester_http_out[0].from_port == 80 && aws_vpc_security_group_egress_rule.load_tester_https_out[0].from_port == 443
    error_message = "El generador necesita salida 80 (apt y ALB) y 443 (npm)."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.load_tester_ssh["203.0.113.7/32"].from_port == 22 && length(aws_vpc_security_group_ingress_rule.load_tester_ssh) == 1
    error_message = "load_tester_ssh_cidrs debe abrir el 22 solo a esos CIDRs."
  }

  assert {
    condition     = output.load_tester_sg_id == aws_security_group.load_tester[0].id
    error_message = "load_tester_sg_id debe apuntar a load-tester-sg."
  }
}

run "load_tester_sin_ssh_por_defecto" {
  command = plan

  variables {
    enable_load_tester = true
  }

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.load_tester_ssh) == 0
    error_message = "Sin load_tester_ssh_cidrs no debe haber ninguna regla de entrada."
  }
}

run "rechaza_ssh_del_load_tester_abierto_a_internet" {
  command = plan

  variables {
    enable_load_tester    = true
    load_tester_ssh_cidrs = ["0.0.0.0/0"]
  }

  expect_failures = [var.load_tester_ssh_cidrs]
}
