# Evidencia de funcionamiento

Prueba completa del 23 de diciembre de 2026: un Reset dejó vacía la cuenta de AWS, OpenTofu recreó el entorno y sobre él se recorrió el flujo de la aplicación de principio a fin. Las horas son de Chile (UTC-3). Los correos y el número de cuenta están ocultos.

## 1. El entorno se crea desde cero

| Paso | Resultado |
|---|---|
| `tofu apply` sobre la cuenta vacía | `111 added, 0 changed, 0 destroyed` (105 recursos de AWS y 6 valores aleatorios) |
| `tofu apply` del módulo `frontend` | `8 added, 0 changed, 0 destroyed` |
| Lanzamiento de las 2 EC2 | 12:15 |
| `GET /api/health` a través de API Gateway | `UP` a las 12:27 |
| `tofu plan` después de la prueba | `No changes. Your infrastructure matches the configuration.` |

Las instancias se configuraron solas, sin SSH. En el gráfico de CloudWatch (hora UTC) se ve cómo `apps` construye sus imágenes al arrancar y luego se estabiliza.

![CPU de las EC2 en CloudWatch](cloudwatch-ec2-cpu.png)

## 2. Los pipelines despliegan en las instancias nuevas

Cada EC2 registró su propio runner durante el bootstrap y tomó los despliegues que estaban en espera.

| Repositorio | Runner | Ejecución |
|---|---|---|
| `ms-goldenoddjobs-usuarios` | `golden-apps` | [51362296383](https://github.com/golden-oddjobs/ms-goldenoddjobs-usuarios/actions/runs/51362296383) |
| `ms-goldenoddjobs-bff` | `golden-apps` | [51362315261](https://github.com/golden-oddjobs/ms-goldenoddjobs-bff/actions/runs/51362315261) |
| `golden-oddjobs-consumers` | `golden-kafka` | [51362332017](https://github.com/golden-oddjobs/golden-oddjobs-consumers/actions/runs/51362332017) |

![Pipeline del BFF: test y deploy](cicd-bff.png)

La infraestructura tiene su propio pipeline de validación:

![Pipeline de infraestructura: fmt, tflint, checkov y shellcheck](cicd-infra.png)

## 3. Flujo de la aplicación

**El solicitante publica un proyecto.**

![Solicitud publicada](app-1-publicada.png)

**El desarrollador lo acepta y lo entrega.**

![Solicitud en desarrollo](app-2-en-desarrollo.png)

**El solicitante paga con una tarjeta de prueba.**

<img src="app-3-pago.png" alt="Pago simulado" width="420">

**El pago desbloquea la descarga y queda registrado como compra.**

![Solicitud pagada y compra registrada](app-4-pagada.png)

**El administrador pide un informe, que se genera de forma asíncrona.**

![Informe generado](app-5-informe.png)

**Cada operación queda en la auditoría.**

![Auditoría de operaciones](app-6-auditoria.png)

## 4. Procesamiento de eventos

El pago publicó un evento en Kafka y tres consumidores independientes lo procesaron. Tiempos tomados de los logs en CloudWatch:

| Hora | Componente | Registro |
|---|---|---|
| 12:57:14 | Topic `pagos` | Mensaje recibido, con la solicitud 36 como clave |
| 12:57:15 | `golden-log-writer` | `Logged PAYMENT_APPROVED` |
| 12:57:17 | `golden-purchases` | `Recorded purchase … for request 36` |
| 12:57:17 | `golden-unlock` | `Request 36 unlocked (PAGADA)` |

![Topics de Kafka](kafka-topics.png)

![Consumer groups estables](kafka-consumers.png)

El grupo `logs` consume los dos topics y no tiene mensajes pendientes:

![Consumer group logs con lag 0](kafka-consumer-logs.png)

El informe siguió el camino SNS → SQS → Lambda:

| Hora | Componente | Registro |
|---|---|---|
| 13:02:02 | API Gateway | `POST /api/informes` → `202` |
| 13:02:05 | `informe-registrar` | `Recorded report 23` |
| 13:02:06 | `informe-generar` | `Report 23 sent` |

## 5. Seguridad

| Petición | Respuesta |
|---|---|
| Ruta protegida en API Gateway, sin token | `401` |
| Directo a la EC2, sin pasar por API Gateway | `401 invalid or missing x-api-secret` |

De las 17 rutas, 15 exigen un JWT de Cognito. Las dos públicas son `GET /api/health` y la asignación de rol del registro, que nunca concede el rol de administrador. Las dos EC2 exigen IMDSv2, y su configuración está en SSM como `SecureString`.

## 6. Observabilidad

Estado al terminar la prueba:

| Control | Resultado |
|---|---|
| Alarmas de CloudWatch | 13 de 13 en `OK` |
| Colas SQS y sus DLQ | 0 mensajes pendientes, 0 fallidos |
| Errores 5xx en API Gateway | 0 |
| Status checks de las EC2 | `ok` en ambas |
| Logs de Lambdas, API Gateway y contenedores | En CloudWatch, con 14 días de retención |
