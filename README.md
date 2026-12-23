# golden-oddjobs-infra

Infraestructura como código de **Golden-Oddjobs** con [OpenTofu](https://opentofu.org). Describe el entorno completo de AWS (red, cómputo, identidad, API, mensajería, funciones, datos y observabilidad) y la configuración del frontend en Vercel.

> Documentación del sistema completo en [`ms-goldenoddjobs-bff/docs`](https://github.com/golden-oddjobs/ms-goldenoddjobs-bff/tree/main/docs) · Motivación en el [ADR 0001](docs/adr/0001-infraestructura-como-codigo.md).

**Stack:** OpenTofu · AWS · Vercel · cloud-init (Bash) · GitHub Actions · tflint · Checkov · ShellCheck

## Resultado

Recrea el entorno completo desde una cuenta de AWS vacía: **119 recursos, 105 de ellos en AWS**, con el backend respondiendo a los 12 minutos de lanzar las instancias y sin configuración manual en AWS.

| Verificación | Resultado |
|---|---|
| `tofu apply` después de un Reset de la cuenta | 111 recursos del backend y 8 del frontend, sin errores |
| `tofu plan` posterior | `No changes. Your infrastructure matches the configuration.` |
| Flujo completo de la aplicación | Publicar, aceptar, entregar, pagar, auditar e informar |
| Alarmas de CloudWatch | 13 de 13 en `OK` |

![Auditoría del flujo completo, registrada vía Kafka en DynamoDB](docs/evidencias/app-6-auditoria.png)

Capturas, tiempos y logs en [`docs/evidencias`](docs/evidencias/README.md).

## Módulos

| Módulo | Recursos |
|---|---|
| [`network`](modules/network) | VPC, subred pública, internet gateway, 2 Elastic IPs y security groups que se referencian entre sí |
| [`compute`](modules/compute) | EC2 `apps` y `golden-kafka` con Amazon Linux 2023, IMDSv2 obligatorio, disco cifrado y [bootstrap](modules/compute/templates/bootstrap.sh.tftpl) automático |
| [`identity_api`](modules/identity_api) | Cognito (User Pool, 3 grupos, Hosted UI, cliente con PKCE) y API Gateway (17 rutas, JWT authorizer, throttling y access logs) |
| [`messaging`](modules/messaging) | SNS → 2 colas SQS con DLQ, y 6 Lambdas en Node.js 22 con sus triggers |
| [`data`](modules/data) | Tablas DynamoDB `OperationLog` (con GSI) y `Perfil` |
| [`config`](modules/config) | Configuración de cada EC2 en SSM Parameter Store (SecureString) |
| [`observability`](modules/observability) | Alarmas de CloudWatch con aviso por correo y un dashboard |
| [`frontend`](modules/frontend) | Variables de entorno del proyecto en Vercel y redespliegue |

```mermaid
flowchart LR
    NET["network"] --> API["identity_api"]
    NET --> EC2["compute"]
    DATA["data"] --> MSG["messaging"]
    MSG --> API
    MSG --> CFG["config"]
    API --> CFG
    CFG --> EC2
    EC2 --> OBS["observability"]
    API --> FE["frontend"]
```

Las Elastic IPs pertenecen a `network` y no a `compute`. Así API Gateway conoce las direcciones antes de que existan las instancias, la configuración queda en SSM antes del primer arranque y el grafo no tiene ciclos.

## Bootstrap de las EC2

Cada instancia se configura sola en su primer arranque:

1. Instala Docker, Docker Compose y Buildx, y agrega 2 GB de swap.
2. Envía los logs de los contenedores a CloudWatch.
3. Clona los repositorios de los servicios que le corresponden.
4. Lee su configuración desde SSM con el rol de la instancia.
5. Construye las imágenes y levanta el stack con un servicio de systemd, que lo recupera en cada reinicio.
6. Registra su runner self-hosted en la organización de GitHub.

## Seguridad

- Sin claves de AWS en GitHub, en las instancias ni en los archivos `.env`: contenedores y runners usan el rol de la instancia.
- State y planes cifrados del lado del cliente (PBKDF2 + AES-GCM) y guardados en PostgreSQL, fuera de AWS.
- Kafka solo acepta conexiones desde la EC2 `apps`. Kafka UI solo es accesible desde un CIDR autorizado.
- Los servicios rechazan toda petición que no traiga el secreto que inyecta API Gateway.
- Checkov revisa cada cambio, y cada excepción está justificada en [`.checkov.yaml`](.checkov.yaml).

## Integración continua

El [workflow](.github/workflows/iac.yml) corre en cada push y pull request, sin credenciales de AWS ni acceso al state.

| Job | Verificación |
|---|---|
| `tofu fmt + validate` | Formato y validez de la configuración |
| `tflint` | Convenciones de HCL y reglas específicas de AWS |
| `checkov` | Configuraciones inseguras |
| `shellcheck` | Bootstrap y scripts |

## Uso

Requiere OpenTofu 1.8 o superior, AWS CLI v2, una sesión activa de AWS y un proyecto de Supabase con el esquema de la aplicación.

```bash
cp envs/lab/terraform.tfvars.example envs/lab/terraform.tfvars

export PG_CONN_STR='postgres://<user>:<password>@<host>:5432/postgres?sslmode=require'
export TF_VAR_state_passphrase='<passphrase>'
export VERCEL_API_TOKEN='<token>'

./scripts/up.sh
```

| Operación | Comando |
|---|---|
| Crear o actualizar el entorno | `./scripts/up.sh` |
| Recrear una instancia | `tofu -chdir=envs/lab apply -replace='module.compute.aws_instance.this["apps"]'` |
| Ver las credenciales de demo | `tofu -chdir=envs/lab output -json demo_users` |
| Destruir el entorno | `./scripts/down.sh` |

`PG_CONN_STR` usa el session pooler de Supabase (puerto 5432), porque el bloqueo del state depende de advisory locks.

## Limitaciones

- El entorno de destino es AWS Academy Learner Lab, que no permite crear roles de IAM. Se reutilizan `LabRole` y `LabInstanceProfile`.
- Recrear Cognito elimina a sus usuarios. Los usuarios de demo se vuelven a crear automáticamente.
- El bootstrap corre una sola vez, así que modificarlo exige recrear la instancia.
