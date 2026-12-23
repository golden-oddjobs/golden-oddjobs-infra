# ADR 0001: Infraestructura como código con OpenTofu

- **Estado:** aceptada
- **Fecha:** 2026-12-23
- **Relacionadas:** D11 y D12 en [`ms-goldenoddjobs-bff/docs/06-arquitectura.md`](https://github.com/golden-oddjobs/ms-goldenoddjobs-bff/blob/main/docs/06-arquitectura.md)

## Contexto

Golden-Oddjobs corre en un AWS Academy Learner Lab. Hasta ahora toda la infraestructura (VPC, 2 EC2, Cognito, API Gateway con 17 rutas, SNS, 2 colas SQS, 6 Lambdas, 2 tablas DynamoDB) se creaba a mano desde la consola, siguiendo los READMEs.

Eso tenía cuatro problemas:

1. **Un reset del lab borra todo.** Rehacer el entorno a mano tomaba horas y siempre se escapaba algún detalle (un trigger de SQS desactivado, un mapeo de header que faltaba en una ruta).
2. **La documentación y la realidad se separaban.** Nada garantizaba que lo descrito en los READMEs fuera lo que estaba desplegado.
3. **Credenciales en disco.** La EC2 apps recibía las claves temporales del lab por `.env`, y había que copiarlas de nuevo en cada sesión.
4. **Cero observabilidad.** Los logs de las Lambdas tenían retención infinita y no había ninguna alarma.

Las restricciones del lab condicionan la solución: no se pueden crear roles de IAM (solo existen LabRole y LabInstanceProfile), las credenciales rotan en cada sesión, no hay SES, y todo lo que vive dentro de la cuenta desaparece con un reset.

## Decisión

Toda la infraestructura de AWS, y las variables del front en Vercel, se describen con **OpenTofu** en este repo, en módulos por responsabilidad (`network`, `compute`, `identity_api`, `messaging`, `data`, `config`, `observability`, `frontend`). `scripts/up.sh` recrea el entorno completo con un comando.

Decisiones derivadas:

- **State en Supabase, cifrado.** Backend `pg` sobre el Postgres que el proyecto ya usa, fuera del lab, y cifrado del lado del cliente con PBKDF2 + AES-GCM.
- **Bootstrap de las EC2 con `user_data`.** Cada EC2 se instala sola: Docker, repos, `.env`, stack y runner de GitHub. No hace falta SSH.
- **Configuración en SSM y rol de instancia en las dos EC2.** El `.env` se guarda en Parameter Store y la EC2 lo lee con su rol. Se eliminan las claves de AWS de la EC2 apps.
- **Elastic IPs en el módulo de red.** API Gateway depende de las IPs y no de las instancias, así que las EC2 pueden crearse al final, cuando su configuración ya existe.

## Alternativas consideradas

| Alternativa | Por qué no |
|---|---|
| Seguir a mano con los READMEs | Es justamente el problema |
| Terraform | Mismo lenguaje, pero sin cifrado del state del lado del cliente. Con secretos en el state y el state fuera de AWS, ese cifrado es importante |
| AWS CDK | Su bootstrap crea roles de IAM, y el lab no lo permite |
| CloudFormation | Solo cubre AWS: Vercel y GitHub quedarían fuera. Además, el stack viviría dentro del lab y se perdería con el reset |
| Scripts con AWS CLI | No son declarativos: no detectan diferencias ni saben qué borrar |
| State en S3 del lab | Se borra con el reset |
| State en HCP Terraform | Viable (su free tier cubre de sobra este tamaño), pero agrega otra cuenta. Supabase ya está en el stack y además trae locking |

## Consecuencias

**Positivas**

- Recuperarse de un reset pasa de horas de consola a un comando.
- Lo descrito y lo desplegado son lo mismo, y cada cambio pasa por un PR con fmt, validate, tflint y checkov.
- Ya no hay claves de AWS en GitHub, en las EC2 ni en los `.env`.
- Hay observabilidad mínima: retención de logs, alarmas con aviso por correo y un dashboard.
- Mejoras que antes no se hacían por ser tediosas a mano: DLQ en las colas, throttling en el Gateway, IMDSv2 obligatorio, discos cifrados y el SG por defecto sin reglas.

**Negativas y riesgos**

- Si se pierde la passphrase del state, el state no se puede leer. Se custodia fuera del repositorio.
- Recrear Cognito borra sus usuarios. Se compensa con usuarios de demo creados por OpenTofu; los usuarios reales no sobreviven a un reset del lab (tampoco sobrevivían antes).
- El bootstrap se ejecuta una sola vez. Cambiarlo exige recrear la EC2.
- Cada reset genera IDs nuevos de Cognito y del Gateway. El módulo `frontend` actualiza Vercel y redespliega; sin token de Vercel, los valores se obtienen de los outputs.
- El CI/CD de las Lambdas y OpenTofu despliegan el mismo código. `up.sh` hace `git pull` del repo de Lambdas antes de aplicar, para que OpenTofu nunca vuelva a una versión vieja.

## Verificación

El 23 de diciembre de 2026 se hizo un Reset del lab y se aplicó este repositorio sobre la cuenta vacía. Se crearon los 111 recursos (105 de AWS) sin errores, y un plan posterior no encontró diferencias. El detalle está en [`docs/evidencias`](../evidencias/README.md).
