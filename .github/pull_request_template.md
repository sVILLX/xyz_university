## Resumen
<!-- Qué cambia y por qué. -->

## Decisiones
<!-- Alternativas descartadas, excepciones de Checkov, trade-offs. -->

## Dependencias con otros módulos
<!-- Entradas / salidas nuevas o modificadas y quién las consume. -->

## Cómo se prueba
```bash
cd terraform/<módulo>
terraform fmt -check -recursive
terraform init -backend=false && terraform validate
terraform test
```

## Checklist
- [ ] `terraform fmt`, `validate` y `terraform test` pasan localmente.
- [ ] Revisé el comentario del **plan** que publica CI.
- [ ] El plan **no** reemplaza ni destruye nada inesperado (busca `-/+` y `destroy`, sobre todo en `aws_db_instance`).
- [ ] Si cambié un contrato (`variables.tf` / `outputs.tf`), actualicé el README del módulo y la raíz.
- [ ] No subí `*.tfstate`, `.terraform/` ni credenciales.
