<div align="center">

# 🛡 Módulo `security`

**Security Groups encadenados por referencia y acceso al perfil IAM del laboratorio: cada capa solo habla con la que le corresponde, por el puerto que le corresponde.**

![Responsable](https://img.shields.io/badge/responsable-Santiago-E11D48)
![Capa](https://img.shields.io/badge/capa-seguridad-E11D48)
![Estado](https://img.shields.io/badge/estado-implementado-16A34A)

[⬅ Volver al README principal](../../README.md)

</div>

---

## 🎯 Propósito

Centraliza **todas las reglas de acceso de red** y la **identidad de las instancias**. Los Security Groups se referencian entre sí (`alb-sg` → `app-sg` → `db-sg`). Si cada uno viviera en el módulo de su recurso, `compute` y `database` dependerían uno del otro. Tenerlos juntos aquí mantiene las dependencias en un solo sentido.

Cubre estos requisitos del [`SPECS.md`](../../SPECS.md):

- 🔒 *"The database is secured and can't be accessed directly from public networks."*
- 🔒 *"The web servers and database can be accessed only over the appropriate ports."*
- 🔒 *"Allow only the web application to access the database."*
- 🔑 *"Attach the existing LabInstanceProfile so that it can fetch the secret securely."*

---

## 🔗 Cadena de confianza

```mermaid
flowchart LR
    I((🌍 Internet))
    ALB["🟦 alb-sg<br/>Application LB"]
    APP["🟩 app-sg<br/>EC2 del ASG"]
    DB["🟪 db-sg<br/>RDS MySQL"]
    EP["🟧 endpoint-sg<br/>VPC Endpoint"]
    POC["⬜ poc-sg<br/>EC2 de la Fase 2"]

    I -- "80/TCP" --> ALB
    ALB -- "puerto de la app" --> APP
    APP -- "3306/TCP" --> DB
    APP -- "443/TCP" --> EP
    I -- "80/TCP" --> POC
    POC -. "3306/TCP<br/>temporal" .-> DB

    classDef alb fill:#e0f2fe,stroke:#0284c7,color:#0c4a6e;
    classDef app fill:#dcfce7,stroke:#16a34a,color:#14532d;
    classDef db fill:#ede9fe,stroke:#7c3aed,color:#3b0764;
    classDef ep fill:#ffedd5,stroke:#ea580c,color:#7c2d12;
    classDef poc fill:#f1f5f9,stroke:#64748b,color:#1e293b;
    class ALB alb; class APP app; class DB db; class EP ep; class POC poc;
```

> [!IMPORTANT]
> Las reglas usan **`referenced_security_group_id`**, no rangos CIDR. Una instancia nueva del ASG queda autorizada en cuanto recibe `app-sg`, sin importar su IP, y nada fuera de ese SG puede llegar a la base de datos aunque esté en la misma VPC.

---

## 📋 Matriz de puertos

### Entrada (ingress)

| Security Group | Puerto | Protocolo | Origen | Por qué |
|---|:--:|:--:|---|---|
| 🟦 `alb-sg` | 80 | TCP | `0.0.0.0/0` | La app es pública y sin HTTPS (permitido por el SPECS) |
| 🟩 `app-sg` | puerto de la app¹ | TCP | `alb-sg` | Solo el ALB llega a las instancias |
| 🟪 `db-sg` | 3306 | TCP | `app-sg` | Solo la aplicación habla con la base |
| 🟪 `db-sg` | 3306 | TCP | `poc-sg` | ⏳ **Temporal**, solo durante la migración de datos |
| 🟧 `endpoint-sg` | 443 | TCP | `app-sg` | Llamadas a Secrets Manager por la red privada |
| ⬜ `poc-sg` | puerto de la app¹ | TCP | `0.0.0.0/0` | Prueba de la Fase 2 por IP pública |
| 🟥 `load-tester-sg` | 22 | TCP | `load_tester_ssh_cidrs` (opcional, nunca `0.0.0.0/0`) | Repetir la prueba de carga por SSH con `vockey` |
| ⬜ `poc-sg` | 22 | TCP | `poc_ssh_cidrs` (opcional, nunca `0.0.0.0/0`) | SSH con `vockey` para el `mysqldump` de la migración |

<sub>¹ `app_port` (por defecto `80`). Debe ser **el mismo valor** que recibe `compute`: lo usan el Target Group, el `user_data` y estas reglas.</sub>

### Salida (egress)

| Security Group | Destino | Por qué |
|---|---|---|
| 🟦 `alb-sg` | `app-sg` en el puerto de la app | Reenviar peticiones y hacer *health checks* |
| 🟩 `app-sg` | `0.0.0.0/0` en 80 y 443 | `apt` (80), npm, zip del código y Secrets Manager (443) durante el `user_data`, por el NAT. Con endpoint, el 443 llega a `endpoint-sg` por esta misma regla |
| 🟩 `app-sg` | `db-sg` en 3306 | Consultas a RDS |
| ⬜ `poc-sg` | `0.0.0.0/0` en 80 y 443 | Instalar Node.js, MySQL y el código (sale directo por el IGW) |
| 🟥 `load-tester-sg` | `0.0.0.0/0` en 80 y 443 | `apt` y las peticiones al DNS público del ALB (80), npm para `loadtest` (443) |
| ⬜ `poc-sg` | `db-sg` en 3306 | ⏳ **Temporal**, carga del dump en RDS |
| 🟪 `db-sg` | — | La base no inicia conexiones |
| 🟧 `endpoint-sg` | — | Solo responde |

---

## 🔑 Identidad: LabRole y LabInstanceProfile

AWS Academy **no permite crear roles IAM**. Las instancias usan el perfil que ya existe en la cuenta, y Terraform solo lo **lee**:

```hcl
data "aws_iam_instance_profile" "lab" {
  name = "LabInstanceProfile"
}
```

```mermaid
sequenceDiagram
    participant EC2 as 🖥 EC2 (App Server)
    participant IMDS as Metadata (IMDSv2)
    participant SM as 🔐 Secrets Manager

    EC2->>IMDS: Pide credenciales temporales
    IMDS-->>EC2: Credenciales de LabRole
    EC2->>SM: GetSecretValue(secret_name)
    SM-->>EC2: { host, user, password, db }
    Note over EC2: Ninguna credencial en el código ni en el user_data
```

---

## 📦 Recursos

| Recurso | Cantidad | Detalle |
|---|:--:|---|
| `aws_security_group` | 4 – 6 | `alb-sg`, `app-sg`, `db-sg`, `endpoint-sg` + `poc-sg` (`enable_poc`) y `load-tester-sg` (`enable_load_tester`) |
| `aws_vpc_security_group_ingress_rule` | 5 – 7+ | Una regla por fila de la matriz (las de la POC solo con `enable_poc`) |
| `aws_vpc_security_group_egress_rule` | 4 – 7 | Solo donde hace falta salida |
| `data.aws_iam_instance_profile` | 1 | `LabInstanceProfile` (solo lectura) |
| `data.aws_iam_role` | 1 | `LabRole` (solo lectura) |

> [!TIP]
> Usar `aws_vpc_security_group_ingress_rule` / `egress_rule` (un recurso por regla) en lugar de bloques `ingress {}` dentro del SG evita que Terraform reescriba todas las reglas cuando cambia una sola.

---

## 🔌 Contrato

### Entradas (`variables.tf`)

| Variable | Tipo | Descripción |
|---|---|---|
| `environment` | `string` | `dev` o `prod` |
| `vpc_id` | `string` | VPC donde se crean los SGs (viene de `networking`) |
| `app_port` | `number` | Puerto en el que escucha el App Server |
| `db_port` | `number` | Puerto de MySQL (por defecto `3306`) |
| `enable_poc` | `bool` | Crea o no `poc-sg` y la regla temporal hacia `db-sg`. **Mismo valor** que en `compute` |
| `enable_load_tester` | `bool` | Crea o no `load-tester-sg`. **Mismo valor** que en `compute` |
| `load_tester_ssh_cidrs` | `list(string)` | CIDRs con SSH al generador de carga (por defecto `[]`) |
| `poc_ssh_cidrs` | `list(string)` | CIDRs con SSH a la POC (por defecto `[]`, sin SSH) |
| `instance_profile_name` | `string` | Por defecto `LabInstanceProfile` |
| `lab_role_name` | `string` | Por defecto `LabRole`; el plan falla si el perfil trae otro rol |

### Salidas (`outputs.tf`)

| Output | Lo consume |
|---|---|
| `alb_sg_id` | compute (ALB) |
| `app_sg_id` | compute (Launch Template) |
| `db_sg_id` | database (RDS) |
| `endpoint_sg_id` | networking (VPC Endpoint) |
| `poc_sg_id` | compute (EC2 POC) |
| `load_tester_sg_id` | compute (generador de carga); `null` sin `enable_load_tester` |
| `instance_profile_name` | compute (Launch Template, POC) |
| `instance_profile_arn` · `lab_role_arn` | Diagnóstico |

> [!NOTE]
> `poc_sg_id` vale `null` con `enable_poc = false`; `compute` tiene una *precondition* que exige el SG cuando su `enable_poc = true`, así que ambos módulos deben recibir el mismo valor desde la raíz.

---

## 🌗 Diferencias entre ambientes

| | 🟢 dev | 🔴 prod |
|---|---|---|
| `poc-sg` y regla temporal | ✅ Mientras dure la Fase 2 y la migración | ❌ |
| `endpoint-sg` | Se crea, pero sin endpoint que lo use | ✅ Lo usa el VPC Endpoint |
| Reglas de la cadena principal | Idénticas | Idénticas |

---

## 🛡 Seguridad en el pipeline

`ci.yml` corre **Checkov** sobre `terraform/` en cada PR y falla ante hallazgos altos. Los hallazgos que son limitaciones del laboratorio se suprimen **en el código y con justificación**:

```hcl
resource "aws_lb" "this" {
  #checkov:skip=CKV_AWS_2:El SPECS no requiere HTTPS para la POC
  ...
}
```

| Hallazgo esperado | Motivo de la excepción |
|---|---|
| Listener HTTP sin TLS | El SPECS no requiere HTTPS ni dominio |
| `alb-sg` abierto a `0.0.0.0/0` | La app debe ser pública y sin autenticación |
| Sin Multi-AZ en RDS | El SPECS pide la base en una sola AZ |
| Sin logs de flujo de la VPC | Fuera de alcance y con costo extra |

---

## ✅ Criterios de aceptación

- [ ] Ninguna regla abre 3306 a `0.0.0.0/0`.
- [ ] `app-sg` solo acepta tráfico desde `alb-sg`.
- [ ] `db-sg` solo acepta tráfico desde `app-sg` (y temporalmente desde `poc-sg`).
- [ ] Una EC2 con `LabInstanceProfile` puede leer el secreto con `aws secretsmanager get-secret-value`.
- [ ] La regla temporal `poc-sg → db-sg` **ya no existe** al terminar la migración.
- [ ] Checkov pasa sin hallazgos altos sin justificar.

### Cómo verificar

```bash
# Ninguna regla con 3306 abierta a internet
aws ec2 describe-security-groups \
  --filters "Name=ip-permission.from-port,Values=3306" "Name=ip-permission.cidr,Values=0.0.0.0/0" \
  --query "SecurityGroups[].GroupName"
# → debe regresar []

# Escaneo local
checkov -d terraform/
```

---

## 🤝 Puntos de integración

| Con | Qué se acuerda |
|---|---|
| 🌐 `networking` | `endpoint_sg_id` para el VPC Endpoint |
| 🖥 `compute` | El **puerto de la app** (`app_port`) y la ruta del *health check* |
| 🗄 `database` | Avisar cuándo termina la migración para quitar la regla temporal (`enable_poc = false`) |
