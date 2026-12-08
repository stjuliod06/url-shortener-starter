# terraform/

Toda la infraestructura del acortador en Google Cloud.

## Arquitectura

```mermaid
flowchart LR
    user(["Persona"]) -->|HTTPS| fe["Cloud Run<br/>shortener-frontend"]
    fe -->|"HTTPS + X-Shared-Secret"| be["Cloud Run<br/>shortener-backend"]
    be -->|"conector Cloud SQL<br/>(socket /cloudsql)"| db[("Cloud SQL<br/>PostgreSQL 15<br/>db-f1-micro")]
    sm["Secret Manager<br/>db-password<br/>shared-secret"] -. secretKeyRef .-> fe
    sm -. secretKeyRef .-> be
    cb["Cloud Build"] -->|imágenes| ar["Artifact Registry"] --> fe & be
```

| Pieza | Servicio | Por qué |
|---|---|---|
| Frontend y backend | **Cloud Run** | Contenedores sin servidores que administrar, HTTPS incluido y escala a cero (no cobra en reposo). |
| Base de datos | **Cloud SQL PostgreSQL 15**, `db-f1-micro`, zonal, sin backups | Postgres administrado en su tamaño más pequeño. IP pública **sin redes autorizadas**: solo se entra por el conector de Cloud SQL, con IAM. |
| Secretos | **Secret Manager** | `db-password` y `shared-secret`, entregados a Cloud Run como `secretKeyRef`, nunca en texto plano. |
| Imágenes | **Cloud Build + Artifact Registry** | No hace falta Docker local; Terraform las construye cuando cambia el código. |

## Archivos

| Archivo | Contenido |
|---|---|
| `versions.tf` | Versiones, proveedor y *backend* remoto `gcs` del state |
| `apis.tf` | Habilita las APIs necesarias |
| `iam.tf` | Acceso del evaluador (2 roles exactos) y cuentas de servicio con mínimo privilegio |
| `secrets.tf` | Secretos generados y guardados en Secret Manager |
| `database.tf` | Instancia, base y usuario de Cloud SQL |
| `registry.tf` + `cloudbuild.yaml` | Artifact Registry y construcción de imágenes |
| `run.tf` | Los dos servicios de Cloud Run |
| `outputs.tf` | URLs resultantes |

## Decisiones de seguridad

- **Ningún secreto en el repositorio.** Los valores se generan en Terraform con `ephemeral "random_password"`
  y se escriben con atributos *write-only* (`secret_data_wo`, `password_wo`): **tampoco quedan en el state**,
  que el evaluador puede leer con `roles/viewer`. Para rotarlos: `terraform apply -var secrets_version=2`.
- Cada servicio tiene su propia cuenta de servicio. El frontend solo puede leer `shared-secret`; el backend,
  `shared-secret` y `db-password` (permiso a nivel de secreto, no de proyecto) y `roles/cloudsql.client`.
- El evaluador tiene **solo** `roles/viewer` y `roles/resourcemanager.projectDeleter`; no puede leer secretos.
- En lugar de dar `roles/run.invoker` a `allUsers`, los servicios usan `invoker_iam_disabled = true`
  (lo bloquean menos las políticas de organización). El backend es alcanzable pero responde `401` a todo lo que
  no traiga `X-Shared-Secret`.
- El bucket del state es privado, con versionado.

## Cómo desplegar

Requisitos: `gcloud`, `terraform` ≥ 1.11.

**Pasos manuales** (los únicos permitidos por el enunciado):

```bash
PROJECT_ID=mi-proyecto-123
gcloud auth login
gcloud auth application-default login
gcloud projects create $PROJECT_ID           # y vincular la facturación en la consola
gcloud billing projects link $PROJECT_ID --billing-account=XXXXXX-XXXXXX-XXXXXX
gcloud config set project $PROJECT_ID
gcloud storage buckets create gs://$PROJECT_ID-tfstate --location=us-central1 \
  --uniform-bucket-level-access --public-access-prevention
gcloud storage buckets update gs://$PROJECT_ID-tfstate --versioning
```

El bucket de este despliegue ya está en `versions.tf` (`acortador-urls-sj-tfstate`). Para levantarlo en **otro
proyecto**, no hace falta editar nada: se indica el bucket propio al inicializar con
`terraform init -reconfigure -backend-config="bucket=<PROJECT_ID>-tfstate"`.



```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # y escribe tu project_id
terraform init                                  # o con -backend-config="bucket=..." en otro proyecto
terraform apply                                 # ~15 min la primera vez (Cloud SQL)
terraform output frontend_url                   # va en ENTREGA.yaml
```

Si el primer `apply` falla con `403` justo después de habilitar una API, espera un minuto y repítelo.

Para no gastar: `terraform destroy` (y `terraform apply` para volver a crearlo).
