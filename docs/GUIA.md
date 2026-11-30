# Guía del proyecto — ECS Fargate + CI/CD con Terraform

## 1. Qué se construyó

```
finalcomputacion.kiboagenda.com
        │  CNAME (manual)
        ▼
   Application Load Balancer (público, 2 AZ)
        │  listener :80
   Target Group tipo IP ── health check /health
        │
   ECS Service (Fargate) · min 2 / deseado 2 / máx 4
        │
   Tareas ◄── imagen desde ECR

   GitHub push → CodePipeline → CodeBuild → ECR
                      → Aprobación manual → Deploy rolling en ECS
```

**Recorrido de una petición:** el navegador resuelve el dominio (CNAME) a la IP del ALB → el ALB, en el SG `alb`, recibe en el puerto 80 → el listener reenvía al Target Group → el TG elige una tarea sana (por IP de su ENI) → el SG `tasks` solo admite tráfico del SG del ALB → Apache responde `index.html`, que muestra el ID de tarea y la AZ.

## 2. Archivos de `terraform/`

### versions.tf / backend.tf / variables.tf
- **Declara:** provider AWS `~> 5.0` con `default_tags`; backend S3 con `use_lockfile`; variables (`region`, `project`, `azs`, `image_tag`, `desired_count`, `cpu_target`, `domain_name`, `github_repository`, `github_branch`).
- **Por qué:** configuración común y estado remoto compartido por los dos integrantes.
- **No obvio:** el bucket de estado se crea fuera de Terraform (no puede guardar su propio estado antes de existir). `use_lockfile` evita `apply` simultáneos sin necesitar DynamoDB.
- **Si falta/está mal:** bucket inexistente → `Error: Failed to get existing workspaces: S3 bucket does not exist`. Credenciales sin permisos → `AccessDenied` en `init`.

### ecr.tf
- **Declara:** `aws_ecr_repository.app` (`force_delete`, scan on push) y política de ciclo de vida (últimas 10 imágenes).
- **Por qué:** almacén de imágenes; CodeBuild publica y Fargate descarga.
- **No obvio:** se crea antes que el resto (`-target`) porque el servicio necesita que ya exista una imagen. Sin `force_delete`, `destroy` falla si hay imágenes.
- **Si falta:** tareas en `CannotPullContainerError: ... not found`.

### network.tf
- **Declara:** VPC por defecto, subredes de `var.azs`, SG `alb` (80 desde Internet) y SG `tasks` (80 solo desde SG `alb`).
- **Por qué:** red mínima sin crear VPC.
- **No obvio:** se filtran las AZ porque `us-east-1e` no soporta Fargate. El origen del SG de tareas es un SG, no un CIDR.
- **Si falla:** sin egress en `tasks` → `CannotPullContainerError ... i/o timeout`. Si el SG del ALB no coincide → targets `unhealthy` y 504/503.

### iam.tf
- **Declara:** `task_execution` con `AmazonECSTaskExecutionRolePolicy`.
- **Por qué:** lo usa el agente de ECS (no la app) para bajar de ECR y escribir logs.
- **Si falta:** `ResourceInitializationError: unable to pull secrets or registry auth` o `CannotPullContainerError ... no basic auth credentials`.

### ecs.tf
- **Declara:** log group, cluster, capacity provider FARGATE, task definition (contenedor `web`, 256/512, X86_64) y servicio (rolling 100/200, grace 60 s, IP pública).
- **Por qué:** es el núcleo: define qué corre y cuántas copias.
- **No obvio:** `awsvpc` es obligatorio en Fargate. `X86_64` debe coincidir con `--platform linux/amd64` del build. `lifecycle.ignore_changes = [desired_count, task_definition]` (ver §3). `health_check_grace_period_seconds = 60` evita matar tareas que aún arrancan.
- **Si falla:** imagen ARM → `exec format error` en los logs. Nombre de contenedor distinto de `web` → `InvalidParameterException: The container web did not have a container port 80 defined` / el deploy del pipeline no encuentra el contenedor. Sin `depends_on` del listener → `target group does not have an associated load balancer`.

### alb.tf
- **Declara:** ALB, Target Group (`ip`, health `/health`, `deregistration_delay = 30`) y listener HTTP.
- **Por qué:** punto de entrada y reparto de tráfico.
- **No obvio:** `target_type = "ip"` porque cada tarea Fargate tiene su propia ENI. Nombres ≤ 32 caracteres.
- **Si falla:** TG tipo `instance` → `InvalidParameterException: ... target type`. `/health` sin 200 → targets `unhealthy`, el servicio relanza tareas en bucle. Sin tareas sanas → `503 Service Temporarily Unavailable`.

### autoscaling.tf
- **Declara:** `aws_appautoscaling_target` (2–4) y política `TargetTrackingScaling` sobre `ECSServiceAverageCPUUtilization`, objetivo 30%, scale-out 60 s, scale-in 300 s.
- **Por qué:** elasticidad automática (numeral 3).
- **No obvio:** 30% y no 50% porque con 2 tareas, una saturada deja el promedio en ~50% y nunca escalaría. Subir rápido, bajar despacio evita oscilar. El ALB reparte tráfico; el Auto Scaling cambia cuántas tareas hay: son cosas distintas.
- **Si falla:** `resource_id` mal formado → `ValidationException: ECS service doesn't exist`. Sin `ignore_changes` de `desired_count`, el `apply` desharía el escalado.

### pipeline-iam.tf
- **Declara:** roles `codebuild` y `pipeline` con políticas acotadas.
- **Por qué:** mínimo privilegio, un rol por servicio.
- **No obvio:** `iam:PassRole` sobre el execution role, restringido a `ecs-tasks.amazonaws.com`. `ecs:Describe*/Register*` no admiten recurso específico, por eso `*`.
- **Si falla:** sin PassRole, Deploy: `AccessDenied ... is not authorized to perform: iam:PassRole on resource: ...task-execution`. Sin permisos de ECR en CodeBuild: `denied: User is not authorized to perform: ecr:InitiateLayerUpload`. Sin `UseConnection`: Source falla con `Unable to use Connection`.

### pipeline.tf
- **Declara:** conexión GitHub, bucket de artefactos (público bloqueado, `force_destroy`), log group, proyecto CodeBuild y pipeline de 4 etapas.
- **Por qué:** CI/CD (numeral 4).
- **No obvio:** la conexión nace `PENDING`. `privileged_mode = true` es indispensable para `docker build`. El Source usa `DetectChanges` para disparar en cada push. El bucket incluye el Account ID para ser único globalmente.
- **Si falla:** conexión `PENDING` → Source: `The provided connection is not available / not in AVAILABLE state`. Sin privileged: `Cannot connect to the Docker daemon`. Nombre del contenedor en `imagedefinitions.json` ≠ `web`: Deploy falla con `Unable to find container web`/similar (mensaje poco claro).

### outputs.tf
- **Declara:** URL del ECR, DNS del ALB, `dns_cname_target`, `app_domain_url`, ARN de la conexión, nombres de clúster, servicio y pipeline.
- **Por qué:** datos que se usan en los pasos manuales y en los scripts.

## 3. Los dos ciclos de vida

- **Terraform** crea y mantiene la infraestructura: clúster, servicio, ALB, roles, pipeline.
- **CodePipeline** decide *qué versión corre*: en cada despliegue registra una revisión nueva de la task definition con la imagen del commit.
- **Frontera:** `ignore_changes = [desired_count, task_definition]` en `aws_ecs_service.app`. Sin él, el próximo `terraform apply` vería que el servicio apunta a una revisión distinta de la de su estado y la revertiría, deshaciendo el despliegue (y el escalado en el caso de `desired_count`). Costo: Terraform ya no detecta deriva en esos dos campos.

## 4. PASOS MANUALES (obligatorios)

> **1. Autorizar la conexión de GitHub.** Consola AWS → Developer Tools → Settings → Connections → seleccionar `ecs-fargate-cicd-github` → *Update pending connection* → iniciar sesión en GitHub → autorizar. Hacerlo **antes** de la sustentación o en vivo tras el `apply`.
>
> **2. Crear el CNAME.** En el panel del proveedor del dominio: `finalcomputacion` (CNAME) → valor de `terraform output dns_cname_target`.

**Por qué no se automatizan:** el primero exige un OAuth interactivo con GitHub (una persona debe autorizar); el segundo, porque el dominio no está en Route 53 de esta cuenta y Terraform no tiene acceso al proveedor DNS.

## 5. Guion de sustentación (≈ 25 min)

| Min | Acción | Qué decir |
|---|---|---|
| 0–2 | Mostrar diagrama | Recorrido de la petición (§1). |
| 2–4 | `./scripts/deploy.sh` | Explicar el `-target`: ECR primero porque el servicio necesita una imagen existente. HashiCorp lo desaconseja en uso rutinario; aquí es lo más seguro para una demo. Lo idiomático: ECR en su propia configuración y estado. |
| 4–10 | Mientras corre: consola → autorizar conexión (§4) y crear CNAME | Por qué son manuales. |
| 10–12 | **Demo 1:** abrir `http://finalcomputacion.kiboagenda.com`, refrescar | Cambia el ID de tarea y la AZ: el ALB reparte. |
| 12–17 | **Demo 2:** `./scripts/load-test.sh http://$(terraform -chdir=terraform output -raw alb_dns_name) 200 900` y en otra terminal `watch -n5 "aws ecs describe-services --cluster ecs-fargate-cicd-cluster --services ecs-fargate-cicd-service --query 'services[0].[desiredCount,runningCount]'"` | Objetivo 30%; scale-out 60 s. Llega a 4 tareas. |
| 17–20 | **Demo 3:** `aws ecs list-tasks --cluster ecs-fargate-cicd-cluster` y `aws ecs stop-task --cluster ecs-fargate-cicd-cluster --task <id>`; recargar el dominio | La app sigue viva por la otra tarea; el servicio lanza reemplazo. |
| 20–25 | **Demo 4:** editar `app/index.html.template`, `git commit && git push`; abrir CodePipeline; aprobar; recargar dominio | Source → Build → Approval → Deploy rolling (100/200: nunca baja de 2 sanas). |
| Cierre | `./scripts/destroy.sh` (opcional) | Costos (§8). |

## 6. Preguntas probables

1. **¿Por qué Fargate?** Sin servidores que parchear ni capacidad que dimensionar; pagas por tarea. Contra: más caro por vCPU, sin acceso al host.
2. **¿Qué es una task definition?** La receta: imagen, CPU/memoria, puertos, logs, roles. Cada cambio crea una revisión.
3. **¿ALB vs Auto Scaling?** El ALB reparte tráfico entre tareas existentes; el Auto Scaling cambia cuántas tareas hay.
4. **¿Por qué el Target Group es tipo IP?** En `awsvpc` cada tarea tiene su ENI e IP; no hay instancia que registrar.
5. **¿Dónde vive el estado y por qué?** En S3 remoto: compartido por ambos integrantes y sobrevive a la máquina local.
6. **¿Qué pasa si dos personas hacen `apply` a la vez?** `use_lockfile` crea un lock en S3; el segundo falla con `Error acquiring the state lock`.
7. **¿Por qué el bucket no lo crea Terraform?** No puede guardar su estado en un bucket que aún no existe, y un `destroy` lo borraría con su propio estado.
8. **¿Qué hace el execution role?** Permite al agente de ECS bajar la imagen de ECR y escribir en CloudWatch. No es el rol de la app.
9. **¿Por qué `assign_public_ip`?** Evita un NAT Gateway (costo fijo + por GB); el SG impide el acceso directo.
10. **¿Qué es `imagedefinitions.json`?** Archivo que CodeBuild entrega al Deploy: lista `name` del contenedor e `imageUri` nueva.
11. **¿Por qué SG por SG y no por CIDR?** Solo el ALB puede llegar a las tareas, sin depender de rangos de IP.
12. **¿Por qué `ignore_changes`?** Ver §3.
13. **¿Por qué 30% de CPU?** Ver `autoscaling.tf`.
14. **¿Por qué `privileged_mode`?** Para que CodeBuild ejecute el demonio Docker.
15. **¿Por qué la conexión de GitHub es manual?** OAuth interactivo; no hay API que lo complete.
16. **¿Qué es un rolling deployment aquí?** Levanta tareas nuevas (hasta 200%) antes de retirar las viejas (mínimo 100% sanas): sin caída.
17. **¿Por qué `iam:PassRole` en el pipeline?** Al registrar la task definition, el pipeline entrega el execution role a ECS; sin permiso, falla.
18. **¿Por qué `-target` en el deploy?** Resuelve el huevo y la gallina ECR/imagen; desaconsejado para uso rutinario.
19. **¿Por qué no HTTPS?** El enunciado pide solo el dominio; ACM añade validación DNS que puede demorar.
20. **¿Por qué se filtran las AZ?** `us-east-1e` no soporta Fargate.

## 7. Diagnóstico de errores

| Síntoma | Causa | Verificar |
|---|---|---|
| `CannotPullContainerError` | Imagen/tag inexistente, sin egress o sin execution role | `aws ecr list-images --repository-name ecs-fargate-cicd-app`; `aws ecs describe-tasks ...` (`stoppedReason`) |
| Targets `unhealthy` | `/health` no responde 200 o SG mal | `aws elbv2 describe-target-health --target-group-arn <arn>` |
| 503 del ALB | Sin targets sanos | Igual que arriba; `aws ecs describe-services` (eventos) |
| `exec format error` | Imagen construida para ARM | `docker buildx imagetools inspect <imagen>`; rebuild con `--platform linux/amd64` |
| Pipeline no arranca / Source falla | Conexión `PENDING` | `aws codestar-connections list-connections` (`ConnectionStatus`) |
| Deploy: `AccessDenied` ... `iam:PassRole` | Falta PassRole en el rol del pipeline | `aws codepipeline get-pipeline-state --name ecs-fargate-cicd-pipeline` |
| No escala | Objetivo demasiado alto o carga insuficiente | `aws application-autoscaling describe-scaling-activities --service-namespace ecs` |
| `Error acquiring the state lock` | Otro `apply` en curso o lock huérfano | `terraform force-unlock <id>` solo si se confirma que no hay otro proceso |

## 8. Costos y limpieza

- **Cobra por hora aunque no se use:** el **ALB** (principal), las tareas Fargate mientras corren, y las IPv4 públicas. S3, ECR y logs cuestan poco. *Precios exactos: por verificar en la calculadora de AWS.*
- **Orden:** `./scripts/destroy.sh` (Terraform ordena las dependencias). Después, manualmente: borrar el CNAME y, si ya no se usa, el bucket de estado.

## 9. (Opcional) HTTPS

Solicitar un certificado ACM para `finalcomputacion.kiboagenda.com` (validación DNS: crear el CNAME de validación en el proveedor), añadir un listener `443` con ese certificado y redirigir el 80 al 443. No está implementado.
