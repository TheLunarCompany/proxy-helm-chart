# Lunar MCPX Webapps Helm Chart

## Intro
This Helm chart will install Lunar MCPX Webapps on your Kubernetes cluster.

### Prerequisites
#### Image pull secrets
To be able to pull images from Lunar Private Registry please make sure that pull secrets has been configured.
Contact Lunar sales representative in order to receive credentials. Credentials can be installed with following command:
```
kubectl create ns {{ mcpx_namespace }}
kubectl apply -f lunar-private-mcpx-registry.yaml -n {{ mcpx_namespace }}
```

#### Required external services
Lunar MCPX Webapps requires external Postresql and Redis servers in order to work. It is possible to deploy this chart with
embedded services by setting up following variables:

```
postgres.enabled=true
redis.enabled=true 
```

> [!WARNING]  
> Embedded services included in this is chart are for demo/POC purposes only. Please do NOT use them in production.


Required service versions:

|  Service   | Version  |
|:----------:|:--------:|
| Postgresql | \>= 17.0 |
|   Redis    | \>= 8.0  |



#### Required global environment variables with sensitive data

|       Variable        |                                           Value                                           |
|:---------------------:|:-----------------------------------------------------------------------------------------:|
|    SESSION_SECRET     |    random string, can be generated on Unix system by running 'openssl rand -base64 32'    |
| SESSION_COOKIE_DOMAIN |                                        example.com                                        |
|     DATABASE_URL      | postgres://{{ USER }}:{{ PASS }}@{{ HOST }}:{{ PORT }}/{{ DATABASE }}?schema={{ SCHEMA }} |
|       REDIS_URL       |                               redis://{{ HOST }}:{{ PORT }}                               |
|   REDIS_IS_CLUSTER    |                                   boolean (true\|false)                                   |

#### Required encryption configuration

|    Variable    |                                       Value                                        |
|:--------------:|:----------------------------------------------------------------------------------:|
| ENCRYPTION_KEY | base64-encoded 32-byte AES-256-GCM key, generate with `openssl rand -base64 32` |

Used by hub, webserver, and any service that reads or clones setups. Set via `global.encryptionKey` — the value is injected into all services through the shared embedded secret.

#### Required OIDC environment variables with sensitive data

|           Variable            | Value |
|:-----------------------------:|:-----:|
|        OIDC_CLIENT_ID         |       |
|      OIDC_CLIENT_SECRET       |       |
|          OIDC_ISSUER          |       |
|         AUTH_BFF_URL          |       |
|         OIDC_JWKS_URI         |       |
|         OIDC_AUDIENCE         |       |
|       OIDC_ISSUER_URL         |       |

Note: Router `OIDC_JWKS_URI` defaults to in-cluster auth service (`http://<release>-auth/.well-known/jwks.json`) and can be overridden with `router.oidcJwksUri`.

#### Optional environmental variables


|     Variable     |                                           Value                                           |
|:----------------:|:-----------------------------------------------------------------------------------------:|
|    LOG_LEVEL     |                                           info|debug                                            |
| CROSS_TENANT_DATABASE_URL | postgres://{{ USER }}:{{ PASS }}@{{ HOST }}:{{ PORT }}/{{ DATABASE }}?schema={{ SCHEMA }} |

`CROSS_TENANT_DATABASE_URL` is for cross-tenant work (tenant lookup, sweeps), as a role row-level security doesn't filter, such as the tables' owner. Unset, it uses `DATABASE_URL`. Set it only when `DATABASE_URL` is a role that doesn't own the tables, and only for webserver, hub and auth: migrations and jobs keep a `DATABASE_URL` that owns the tables.


It is possible to supply this variables using several different techniques:
- Using pre-created secret and extraEnvFromSecrets (recommended):
  - Create secret with global variables:
      ```bash
      kubectl create secret generic mcpx-webapp-global -n {{ mcpx_namespace }} \
        --from-literal=SESSION_SECRET="$(openssl rand -base64 32)" \
        --from-literal=DATABASE_URL="postgres://{{ USER }}:{{ PASS }}@{{ HOST }}:{{ PORT }}/{{ DATABASE }}?schema={{ SCHEMA }}" \
        --from-literal=REDIS_URL="redis://{{ HOST }}:{{ PORT }}" \
        --from-literal=REDIS_IS_CLUSTER="{{ boolean (true or false) }}"
      ```
  - Create secret with OIDC variables:
    ```bash
    kubectl create secret generic mcpx-webapp-oidc -n {{ mcpx_namespace }} \
        --from-literal=OIDC_CLIENT_ID="" \
        --from-literal=OIDC_CLIENT_SECRET="" \
        --from-literal=OIDC_ISSUER="" \
        --from-literal=AUTH_BFF_URL="" \
        --from-literal=OIDC_JWKS_URI="" \
        --from-literal=OIDC_AUDIENCE="" \
        --from-file=credentials.json="/path/to/service-account.json"
    ```
  - Specify pre-created secrets using `extraEnvFromSecrets` parameter:
    ```yaml
    ---
    global:
      extraEnvFromSecrets:
        - mcpx-webapp-global

    hub:
      extraEnvFromSecrets:
        - mcpx-webapp-oidc

    auth:
      extraEnvFromSecrets:
        - mcpx-webapp-oidc
      googleApplicationCredentials:
        secretName: my-google-adc   # any secret name that holds the SA key JSON

    identityBroker:
      extraEnvFromSecrets:
        - mcpx-webapp-oidc
      googleApplicationCredentials:
        secretName: my-google-adc   # same or a different secret — name is yours
    ```

  - `auth.googleApplicationCredentials` and `identityBroker.googleApplicationCredentials` are optional.
    - Set `secretName` to any existing Kubernetes secret that holds a service account key JSON (the name is yours — examples use placeholders only).
    - The chart mounts that secret and sets `GOOGLE_APPLICATION_CREDENTIALS=/var/secrets/google/credentials.json`.
    - Override `secretKey` if your secret stores the JSON under a different key name.
    - Leave it unset to rely on ambient ADC / Workload Identity instead.

- Using values-override.yaml file with plain-text value:
```yaml
---
global:
  extraEnvVars:
    - name: DATABASE_URL
      value: "postgres://{{ USER }}:{{ PASS }}@{{ HOST }}:{{ PORT }}/{{ DATABASE }}?schema={{ SCHEMA }}"
    - name: REDIS_URL
      value: "redis://{{ HOST }}:{{ PORT }}"
    - name: REDIS_IS_CLUSTER
      value: "true|false"
```

- Using values-override.yaml file with extraEnvVars and extraEnvVars:
```yaml
---
global:
  extraEnvVars:
    - name: DATABASE_URL
      valueFrom:
      `secretKeyRef`:
        name: SECRET_NAME
        key: KEY1
    - name: REDIS_URL
      valueFrom:
      secretKeyRef:
        name: SECRET_NAME
        key: KEY2
    - name: REDIS_IS_CLUSTER
      valueFrom:
      secretKeyRef:
        name: SECRET_NAME
        key: KEY3
```

### Ingress configuration
Ingress configuration is heavily depends on the Kubernetes cluster configuration, cloud platform, network configuration, etc.
Please reffer to [examples/values-override](examples/values-override) directory to find example applicable for your environment

#### Custom response headers
`ingress.responseHeaders` accepts a list of `"Name: Value"` strings that are added as HTTP response headers for traffic
served through the ingress, e.g.:
```yaml
ingress:
  responseHeaders:
    - "X-Frame-Options: DENY"
    - "Strict-Transport-Security: max-age=63072000"
```
Support depends on `ingress.type`:
- `gce` - rendered into each service's `BackendConfig.spec.customResponseHeaders.headers`
- `nginx` - rendered into a `nginx.ingress.kubernetes.io/configuration-snippet` annotation using `more_set_headers`.
  This requires the ingress-nginx controller to have snippet annotations enabled
  (`allow-snippet-annotations`/`annotations-risk-level` on the controller ConfigMap) - otherwise the annotation is
  silently ignored by the controller.
- `agic`, `undef` - not currently supported; set the equivalent annotation manually via `ingress.annotations`


### Private Certificate Authorities
For the cases when there is a requirement of using certificates issued by private CA, it is required to make this CA
'trusted' to application by adding it as a Kubernetes secrets and configuring in `global.caCerts` section.

To add CA cert as a secret one can use following command:
```bash
kubectl create secret generic {{ name_of_cert }} -n {{ mcpx_namespace }} --from-file=ca.crt={{ path/to/file }}
```
Note: In case when multiple CA certificates should be added, concat all of them in the same file and import as a single
kubernetes secret

#### GCP

- [Minimal non-production configuration with GCE ingress controller](examples/values-override/gcp-nonprod-demo.yaml)
- [Production-like configuration with external secrets and external databases](examples/values-override/gcp-prod.yaml)

### Service Account

The chart always creates a single ServiceAccount without any permissions, named after the chart
fullname, and all app deployments and cronjobs run on it. This is deliberate: pods never fall back
to the namespace `default` ServiceAccount. There is nothing to enable or configure.

The hive-controller is the one exception; it keeps its own RBAC-bound ServiceAccount
(`<fullname>-controller`) since it manages Kubernetes resources.

If you ever need to attach cloud IAM to the shared ServiceAccount (e.g. an EKS IRSA role),
its annotations are settable from values:

```yaml
global:
  serviceAccount:
    annotations:
      eks.amazonaws.com/role-arn: arn:aws:iam::123456789012:role/my-role
```

### Pod Disruption Budgets

Each app deployment (`webserver`, `hub`, `admin`, `auth`, `router`, `ui`, `controller`, `identityBroker`) can get a PodDisruptionBudget
to keep it available during node drains and cluster upgrades. Set the default under `global.pdb`, and
override per service with the same fields (`enabled`, `maxUnavailable`, `minAvailable`); service-level
settings win:

```yaml
global:
  pdb:
    enabled: true
    maxUnavailable: 1   # or set minAvailable (number or percentage) instead

webserver:
  replicaCount: 3
hub:
  replicaCount: 3
# ...

admin:
  pdb:
    enabled: false      # opt a single-replica service out
```

Off by default. Rendering fails if a PDB is enabled for a service with `replicaCount < 2`:
a PDB over a single replica blocks node drains entirely. If you already manage your own PDBs for these
pods outside the chart, remove them before enabling this, since pods covered by two PDBs cannot be
evicted at all.

### Horizontal Pod Autoscalers

Each app deployment (`webserver`, `hub`, `admin`, `auth`, `router`, `ui`, `controller`, `identityBroker`) can get a
HorizontalPodAutoscaler scaling on CPU/memory utilization. Set the default under `global.hpa`,
override per service with the same fields; service-level wins:

```yaml
global:
  hpa:
    enabled: false
    minReplicas: 2
    maxReplicas: 8
    targetCPUUtilizationPercentage: 70
    targetMemoryUtilizationPercentage: "" # set a number to also scale on memory
    scaleDownStabilizationSeconds: 300

router:
  hpa:
    enabled: true
    minReplicas: 3
```

Off by default. Once enabled for a service, its Deployment's `replicas` field is omitted so the HPA
owns the live count (`replicaCount` still sets the initial count on first install). No memory metric
by default; if you set a global memory target and want one service to opt back out, override it with
`""` on that service — deleting the per-service key instead falls back to the global value.
Rendering fails if `maxReplicas < minReplicas` or if no metric is set. With a PDB also enabled, the
HPA's `minReplicas` covers the "2+ replicas" floor check instead of `replicaCount`.

### Rollout Strategy

Each app deployment (`webserver`, `hub`, `admin`, `auth`, `router`, `ui`, `controller`, `identityBroker`)
takes a Kubernetes Deployment `strategy`, rendered as is. Set the default under `global.strategy`, and
override per service; a service-level `strategy` replaces the global one as a whole:

```yaml
global:
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 0         # no extra pod during a rollout
      maxUnavailable: 1   # replace pods one at a time

router:                   # no DB pool, so it can keep full capacity during a rollout
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
```

Unset by default, which keeps the Kubernetes default (`maxSurge: 25%`, `maxUnavailable: 25%`). At 2
replicas that starts a third pod during every rollout, and the HPA's `maxReplicas` does not cap it.
`hub`, `webserver` and `auth` each hold their own DB pool (`db.connectionLimit`), so the extra pod
adds a full pool's worth of Postgres connections; `maxSurge: 0` keeps a rollout within the steady-state
count. With a single replica, `maxSurge: 0` means downtime while the pod is replaced.

The hub is the exception to that default: with neither `hub.strategy` nor `global.strategy` set, it
renders `maxSurge: 1`, `maxUnavailable: 0`. A hub pod closes its MCPX sockets when it shuts down so
they reconnect, and a ready pod should be there to take them. A `global.strategy` like the example
above applies to the hub too; give the hub its own `strategy` with `maxUnavailable: 0` to keep it
up during rollouts.

### Hub Shutdown

`hub.shutdownGraceSeconds` (default `30`, minimum `10`) sets both the hub pod's
`terminationGracePeriodSeconds` and the hub's `HUB_SHUTDOWN_GRACE_SECONDS`, so the two cannot drift
apart. On SIGTERM the hub keeps 5s for its cleanups (ClickHouse flush, Redis, DB) and splits the rest:
it keeps serving for a fifth of it while the endpoint removal spreads, closes its sockets evenly over
the next half, then waits for their sessions to end until the time is up. Raise it as the number of
MCPX instances per hub pod grows, so their reconnects stay spread out:

```yaml
hub:
  shutdownGraceSeconds: 60
```

### Admin DB Migration Jobs

This chart includes four **suspended CronJobs** for DB migration management. They never run automatically — admins create one-off jobs from them using `kubectl create job`.

> **Warning:** These jobs interact directly with the database. Use with caution and only when instructed!

| CronJob | Purpose |
|:--------|:--------|
| `<release>-migrate-status` | Shows the current state of all migrations |
| `<release>-migrate-rollback-dry` | Dry-run rollback (no changes are made) |
| `<release>-migrate-rollback-execute` | **Executes** a rollback — this will modify the database |
| `<release>-migrate-resolve-failed` | Marks a failed migration as resolved so Prisma can move past it |

In the examples below, `<release>` is the full CronJob name prefix — composed of your Helm release name and the chart name (e.g. `mcpx-webapp`). Run `kubectl get cronjobs -n <namespace> | grep migrate` to find the exact names.

**Check migration status:**
```bash
kubectl create job migrate-status-$(date +%s) \
  --from=cronjob/<release>-migrate-status -n <namespace>
```

**Dry-run a rollback (safe, no DB changes):**
```bash
kubectl create job rollback-dry-$(date +%s) \
  --from=cronjob/<release>-migrate-rollback-dry -n <namespace>
```

**Execute a rollback:**
```bash
kubectl create job rollback-$(date +%s) \
  --from=cronjob/<release>-migrate-rollback-execute -n <namespace>
```

**Resolve a failed migration (allows Prisma to proceed on next deploy):**
```bash
kubectl create job resolve-failed-$(date +%s) \
  --from=cronjob/<release>-migrate-resolve-failed -n <namespace>
```

> **Rollback vs. Resolve-failed:**
> - **Rollback** is for when a migration ran successfully but is causing issues — the app is misbehaving, or you need to revert to a previous version for any reason. Rollback undoes the migration's changes to the database.
> - **Resolve-failed** is for when a migration ran and failed. A failed migration blocks all future migrations from running. Since we use a forward-rolling strategy (we never delete migrations, even bad ones), resolving marks the failed migration as acknowledged so the next release — which should contain the fix — can run its migrations normally.

By default, rollback targets the latest applied migration and resolve-failed targets the latest failed migration. To target a specific migration, set `jobs.admin.rollbackMigrationName` or `jobs.admin.resolveMigrationName` via Helm values override, apply it, and then create the job.

### Catalog Item Store Jobs

This chart includes three **suspended CronJobs** for managing catalog items from the built-in store. Like the migration jobs above, they never run automatically — admins create one-off jobs from them using `kubectl create job`.

| CronJob | Purpose |
|:--------|:--------|
| `<release>-catalog-list` | Lists all store items and their status relative to the DB (already present, customized, missing, etc.) |
| `<release>-catalog-populate` | Inserts new catalog items from the store into the DB |
| `<release>-catalog-fix` | Updates existing DB catalog items with the latest store definitions |

**List all store catalog items and their status:**
```bash
kubectl create job catalog-list-$(date +%s) \
  --from=cronjob/<release>-catalog-list -n <namespace>
```

**Populate new catalog items from the store:**

First, set `jobs.admin.catalogItemStore.catalogItemNames` to the desired items, apply the Helm values, then create the job:
```yaml
jobs:
  admin:
    catalogItemStore:
      catalogItemNames:
        - slack
        - github
        - linear
```
```bash
kubectl create job catalog-populate-$(date +%s) \
  --from=cronjob/<release>-catalog-populate -n <namespace>
```

**Fix (update) existing catalog items from the store:**

Set `catalogItemNames` the same way. Optionally set `forceOverride` to `true` to replace DB config entirely instead of merging:
```yaml
jobs:
  admin:
    catalogItemStore:
      catalogItemNames:
        - slack
        - github
      forceOverride: true
```
```bash
kubectl create job catalog-fix-$(date +%s) \
  --from=cronjob/<release>-catalog-fix -n <namespace>
```

> **Merge vs. Force Override:**
> - **Default (merge):** metadata fields (`displayName`, `description`, `repoUrl`, `docsUrl`) are overwritten from the store. For stdio config, `command` and `args` are overridden from the store; for env, only new keys are added — existing admin customizations are preserved. For remote config, `url` is overridden; for headers, only new keys are added.
> - **Force override (`forceOverride: true`):** the entire config is replaced with the store template, discarding all admin customizations.

### Catalog Derived Host Backfill Job

This chart includes a **suspended CronJob** for a one-time backfill that populates the `derivedHost` column on existing catalog items with remote config. Like the other admin jobs above, it never runs automatically — admins create a one-off job from it using `kubectl create job`.

| CronJob | Purpose |
|:--------|:--------|
| `<release>-host-backfill` | Backfills `derivedHost` on catalog items where it is currently null (remote config items only) |

**Run the backfill:**
```bash
kubectl create job host-backfill-$(date +%s) \
  --from=cronjob/<release>host-backfill -n <namespace>
```

> **Note:** This job is idempotent — it only updates items where `derivedHost` is null. Stdio catalog items are skipped.

### Connect issuer backfill

The suspended `<fullname>-issuer-backfill` CronJob previews adopted connectors whose stored issuer is missing or differs from Connect's current issuer. Run it for one tenant at a time.

Set `NAMESPACE` and `FULLNAME` to the release namespace and chart fullname, `TENANT_ID` to the tenant's database UUID, and `BOOMI_CONNECT_BASE_URL` to the Connect base URL used by the webserver.

```bash
kubectl create job "issuer-backfill-$(date +%s)" -n "$NAMESPACE" \
  --from="cronjob/${FULLNAME}-issuer-backfill" --dry-run=client -o yaml |
  kubectl set env --local -f - -o yaml TENANT_ID="$TENANT_ID" BOOMI_CONNECT_BASE_URL="$BOOMI_CONNECT_BASE_URL" DRY_RUN=true |
  kubectl create -n "$NAMESPACE" -f -
```

Review the Job logs, then repeat with `DRY_RUN=false` to apply the changes. Keep `--dry-run=client` so the tenant settings are added before the Job starts.

### ClickHouse System-Log Pruning

When `clickhouse.enabled` is set, `clickhouse.systemLogConfig` disables ClickHouse's internal system-log tables (`text_log`, `trace_log`, `metric_log`, `asynchronous_metric_log`) going forward — they grow with server uptime and can fill the data volume. Historical rows written before that may still be sitting on the volume; they have no use, so the chart includes two **suspended CronJobs** to drop them. Running these is optional (not mandatory) and, like the other admin jobs, they never run automatically.

| CronJob | Purpose |
|:--------|:--------|
| `<release>-prune-ch-logs-dry` | Reports which tables would be dropped and how many bytes would be freed (no changes) |
| `<release>-prune-ch-logs-execute` | **Drops** the noisy system-log tables |

**Run a dry run, then execute:**
```bash
kubectl create job prune-ch-logs-dry-$(date +%s) \
  --from=cronjob/<release>-prune-ch-logs-dry -n <namespace>

kubectl create job prune-ch-logs-execute-$(date +%s) \
  --from=cronjob/<release>-prune-ch-logs-execute -n <namespace>
```

### ClickHouse Hourly Rollup Rebuild

The Agent Usage and Users dashboards read tool usage from an hourly rollup table (`tool_usage_hourly`), which ClickHouse fills on every new insert. Rows written before the upgrade that adds it are not in the rollup yet, so until this job runs, older hours show low counts. Run it **once after upgrading**. Two **suspended CronJobs**, they never run automatically.

| CronJob | Purpose |
|:--------|:--------|
| `<release>-rebuild-ch-rollup-dry` | Reports the cutoff and how many days and raw rows would be rebuilt (no changes) |
| `<release>-rebuild-ch-rollup-execute` | **Rebuilds** the rollup from the raw `tool_usage` rows for every hour before the start of the hour 15 minutes ago |

**Run a dry run, then execute:**
```bash
kubectl create job rebuild-ch-rollup-dry-$(date +%s) \
  --from=cronjob/<release>-rebuild-ch-rollup-dry -n <namespace>

kubectl create job rebuild-ch-rollup-execute-$(date +%s) \
  --from=cronjob/<release>-rebuild-ch-rollup-execute -n <namespace>
```

> **Note:** Run it in a **maintenance window**: while it runs, older hours show low counts, because it clears the rollup before the cutoff and refills it day by day. It can only start once the first full hour after the upgrade has passed, plus 15 minutes, so keep the upgrade window open that long or run it at the start of the next one. If it is too early, the job fails without changing anything, and its log says how many minutes to wait. It is safe to rerun, including after a failed run.

### Old Redis Key Cleanup

Redis keys now carry the tenant in their name. Keys written under the earlier names are no longer read, and many of them never expire. Two **suspended CronJobs** remove them; they never run automatically. Each prints one table: the key pattern, how many keys were found, and how many were deleted.

| CronJob | Purpose |
|:--------|:--------|
| `<release>-clean-pre-mt-redis-dry` | Reports how many old keys exist per pattern (no changes) |
| `<release>-clean-pre-mt-redis-execute` | **Deletes** the old keys |

**Run a dry run and read its table, then execute:**
```bash
kubectl create job clean-pre-mt-redis-dry-$(date +%s) \
  --from=cronjob/<release>-clean-pre-mt-redis-dry -n <namespace>

kubectl create job clean-pre-mt-redis-execute-$(date +%s) \
  --from=cronjob/<release>-clean-pre-mt-redis-execute -n <namespace>
```

> **Note:** Run it only once **every webapp service is upgraded**: an older service still reads and writes the old names. It is safe to rerun.

### Migrate Tool Groups to Skills

Turns each active setup's tool groups into skills before enabling the skills feature. Every tool group becomes one skill carrying the same capability group; tools on custom (non-catalog) servers are dropped, and a group left with nothing is skipped. The original tool groups are **not** deleted. The migrated skills are **not** enabled for any consumer/client, so after the migration users will need to re-enable them per subject. A single **suspended CronJob**, it never runs automatically. It is **idempotent**: rerunning skips groups already migrated, so no duplicates.

| CronJob | Purpose |
|:--------|:--------|
| `<release>-migrate-tool-groups-to-skills` | Creates a skill per tool group; logs a report of what was created, skipped, and dropped |

**Run it:**
```bash
kubectl create job migrate-tgs-$(date +%s) \
  --from=cronjob/<release>-migrate-tool-groups-to-skills -n <namespace>
```

> **Note:** Run this job first and check its log, then enable the skills feature flag on the MCPX instances. Order matters: migrate, then turn on.

### Identity broker

The identity broker is mandatory for admin, runtime and MCP OAuth login, IdP token refresh, logout and provider group retrieval. auth-bff retains product role mapping, sessions and MCP token issuance. auth-bff and webserver require `IDENTITY_BROKER_URL`; the chart always points both at the internal broker.

Omit `identityBroker.enabled`. Existing `true` values are accepted and ignored; `false` fails rendering. See [Upgrading to a mandatory Identity Broker](#upgrading-to-a-mandatory-identity-broker). The mandatory broker participates in global HPA and PDB settings. If `global.pdb.enabled` is true, set `identityBroker.replicaCount` to at least 2 or explicitly set `identityBroker.pdb.enabled: false`.

The identity broker is the one internal service that talks to the identity provider for the AI Gateway products. auth-bff calls it to log users in, and the webserver calls it to save the runtime IdP settings; it has no ingress and no public URL. The chart points both at it (`IDENTITY_BROKER_URL`) for every install, and its NetworkPolicy lets only them in.

The broker encrypts the stored runtime IdP secret with the install's `ENCRYPTION_KEY`, the same one the webserver uses. It reads it from `global`, like the webserver: `global.encryptionKey`, or a secret in `global.extraEnvFromSecrets`.

The broker reads the same IdP and tenant settings as auth-bff, under the same names. Put them in `global.extraEnvVars` and a secret in `global.extraEnvFromSecrets` so both get them once, instead of in `auth.*`:

```yaml
global:
  extraEnvVars:
    - name: OIDC_ISSUER
      value: https://login.microsoftonline.com/<tenant>/v2.0
    - name: AUTHORIZED_TENANT_ID
      value: <tenant>
    - name: OIDC_ACCOUNT_CLAIM
      value: tid
  extraEnvFromSecrets:
    - mcpx-webapp-oidc       # holds OIDC_CLIENT_ID, OIDC_CLIENT_SECRET
identityBroker:
  extraEnvFromSecrets:
    - identity-broker-db     # holds AI_GATEWAY_SHARED_DATABASE_URL (external Postgres only)
  # Optional if using GCP workspace for OIDC — secretName is any secret you provide
  # googleApplicationCredentials:
  #   secretName: my-google-adc
  networkPolicy:
    extraFrom:               # callers besides auth-bff, standard NetworkPolicy `from` peers
      - namespaceSelector:
          matchLabels:
            kubernetes.io/metadata.name: llm-gateway
        podSelector:
          matchLabels:
            app: llm-gateway-auth
```

- Migrations run in an initContainer from the same image, before the broker starts.
- Database: its own Postgres schema (`<product schema>_auth`), read from `AI_GATEWAY_SHARED_DATABASE_URL`, never `DATABASE_URL`. The chart provides it for the embedded Postgres; with an external one, put it in a secret listed in `extraEnvFromSecrets`.
- `products` lists who may log in through it, with exact redirect and post-logout URIs. Left empty, it is mcpx alone, on auth-bff's callbacks under each tenant's auth host (`https://auth-{tenant}.<domain>`) when `multiTenancy.enabled`, else under `AUTH_BFF_URL` from `extraEnvVars`, else the first `ingress.domains.auth`. If you keep `AUTH_BFF_URL` in a secret, set `products` too: the chart can't read it.
- A NetworkPolicy lets only auth-bff pods reach it, plus `networkPolicy.extraFrom`. It has no other guard, so keep it on in clusters that enforce NetworkPolicies.

### Upgrading to a mandatory Identity Broker

For installs not yet using the broker:

1. For external PostgreSQL, run these statements **in order** as the database admin in the existing database. Replace the placeholders and use a strong, URL-safe password. Embedded PostgreSQL is configured by the chart.

   ```sql
   CREATE ROLE aigw_shared WITH LOGIN PASSWORD '<new password>';
   GRANT aigw_shared TO <admin user running this>;
   CREATE SCHEMA aigw_shared AUTHORIZATION aigw_shared;
   GRANT CONNECT ON DATABASE <db> TO aigw_shared;
   ```

2. For external PostgreSQL, add `AI_GATEWAY_SHARED_DATABASE_URL` to the existing Kubernetes secret holding `DATABASE_URL`, listed under `global.extraEnvFromSecrets`:

   ```text
   postgresql://aigw_shared:<new password>@<host>:5432/<db>?schema=aigw_shared
   ```

   If the database requires TLS, append `&sslmode=no-verify`. Do not copy `connection_limit` from `DATABASE_URL`: the broker ignores it and opens up to 10 connections per pod. Use `identityBroker.db.poolMax` to change that limit.

3. **Copy**, without removing the originals, `auth.extraEnvVars` to `identityBroker.extraEnvVars` and `auth.extraEnvFromSecrets` to `identityBroker.extraEnvFromSecrets`. Settings under `global` already reach the broker.

4. Upgrade, confirm the broker and auth pods are Running and ready, then log in to verify authentication.

On pre-mandatory chart **0.10.12**, set `identityBroker.enabled: true` before upgrading. On the mandatory release, omit it: legacy `true` is accepted and ignored; `false` is rejected. Disabling the broker for rollback applies **only before the mandatory release**.

### Hibernation

Two independent ways to hibernate idle MCPX instances. Either one (or both) turns
`HIBERNATION_ENABLED` on for the webserver, and they can run together.

**Scheduled (CronJob).** `hibernation.cronSchedule` controls when the `hibernate-instances`
CronJob runs.

- Build/verify cron expressions with [crontab.guru](https://crontab.guru/).
- Keep it empty to disable the CronJob:
  ```yaml
  hibernation:
    cronSchedule: ""
  ```
- Example: run daily at 22:00
  ```yaml
  hibernation:
    cronSchedule: "0 22 * * *"
  ```
- Example: every 5 minutes (testing)
  ```yaml
  hibernation:
    cronSchedule: "*/5 * * * *"
  ```

**Idle (signal-based).** `hibernation.idleMinutes` hibernates any instance with no real usage
for that many minutes. The webserver runs an in-process reconciler; no CronJob involved.

- `0` disables it (default). Apart from `0`, the effective minimum is `3`: values of `1` or
  `2` are clamped up to `3`.
- Idle-only (no schedule):
  ```yaml
  hibernation:
    idleMinutes: 30
  ```
- Both together (scheduled sweep plus idle reconciler):
  ```yaml
  hibernation:
    cronSchedule: "0 22 * * *"
    idleMinutes: 30
  ```

### Auto-update instances

Off by default. When on, every webserver start moves MCPX instances to this release's MCPX version,
with no admin action. It runs the same update as the admin UI's "Update" prompt.

```yaml
autoUpdateInstances: true
```

- **Version only.** Admin-set log level and feature flags are kept.
- **Every start.** No-op when instances are current or an update is running (if that one targets an
  older version, use "Update" after it). A version set through the instances API is undone.
- **Can run ahead of the upgrade**, while the hub or old webserver pods are still rolling.
- **Scope:** the release's namespace; with `MULTI_TENANCY`, every tenant on the install.
- **Hibernated instances** get the new version on their next wake.
- **No retry.** On a hive controller error it only logs; use "Update" or restart the webserver.
- For a chart that predates this value, set the env var directly:
  ```yaml
  webserver:
    extraEnvVars:
      - name: MCPX_AUTO_ALIGN_INSTANCES
        value: "true"
  ```

### Multi-tenancy

Off by default. One install serves many tenants, and each tenant has its own hostnames on the
install's domain.

```yaml
multiTenancy:
  enabled: true
  domain: aigateway.example.com
```

- **Env vars.** `MULTI_TENANCY` and `MULTI_TENANCY_HOST_TEMPLATES` go on the webserver, auth-bff,
  router, hub, controller, Admin UI and MCPX UI; all but the hub fail without the templates when
  multi-tenancy is on.
- **UI addresses.** The Admin UI and MCPX UI work out the webserver, auth-bff and router addresses from
  the host they are opened on, so a tenant's UI calls that tenant's services. A UI opened on a host
  that names no tenant shows an error page instead of the app.
- **Hostnames.** Each surface is `<prefix>-{tenant}.<domain>`, or `{tenant}.<domain>` when its prefix is
  empty. With the default prefixes, tenant `acme` gets `admin-acme`, `app-acme`, `auth-acme`, `ui-acme`
  and `acme` on the domain. Change them under `multiTenancy.hostPrefixes`:
  ```yaml
  multiTenancy:
    enabled: true
    domain: example.com
    hostPrefixes:
      admin: mcpx-admin
      app: mcpx-webserver
      auth: mcpx-auth
      ui: mcpx-ui
      router: mcpx
  ```
- **Cluster-wide rights.** The controller gets a ClusterRole, named after the release's namespace, to
  build each tenant's namespace with its NetworkPolicy, Secret and RoleBinding (`create` and `patch` on
  namespaces, secrets, networkpolicies and rolebindings). That RoleBinding gives the controller its rights
  over MCPX instances in that one namespace, from a second ClusterRole that is never bound cluster-wide.
  A ValidatingAdmissionPolicy limits those writes to `mcpx-rt-*`
  namespaces and the controller's own, so needs Kubernetes 1.30 or later. Without multi-tenancy the
  controller keeps only its namespaced Role.
  If the second ClusterRole's name changes, delete each tenant's `mcpx-controller` RoleBinding (its `roleRef` is
  immutable) and have the controller build the tenant's namespace again.
- **Ingress.** Where the ingress class supports it, the Ingress matches any tenant (`admin-*`, `app-*`, `auth-*`,
  `ui-*`, then `*` to the router), so a new tenant needs no values change, and only one
  `multiTenancy.hostPrefixes` entry can be empty. With other classes, `ingress.domains` lists each tenant's
  hostnames. In both cases the first host of each list sets the URLs and CORS origins.
  - Supported today: `ingress.ingressClassName: alb` (AWS load balancer controller). Its rules get
    `group.order: "1000"` unless you set one, so other installs on a shared load balancer keep their hostnames.
  - Upgrading an `alb` install: the new rules name no host, so check that the certificate comes from
    `certificate-arn` or `ingress.https.tls`, that a wildcard DNS record exists if records were created from
    the Ingress's hosts, and that no hostname relies on being listed in `ingress.domains`.
- **Overrides.** When `global.extraEnvVars` or the service's own `extraEnvVars` sets either variable,
  the chart leaves that one to it.
- **Separate owner role.** When `DATABASE_URL` is a role that row-level security filters and the
  tables' owner is a second role, set `multiTenancy.separateOwnerRole: true`. The prisma migration init containers and the
  jobs then take `DATABASE_URL` from `CROSS_TENANT_DATABASE_URL`, and the identity broker's migrations
  take `AI_GATEWAY_SHARED_DATABASE_URL` from `AI_GATEWAY_SHARED_CROSS_TENANT_DATABASE_URL`. Both must
  be in the secrets the pods already read.

### Router internal port

The router serves agents on its router port and the webserver on a second, internal port
(`router.internalPort`, default 4000). A call on the internal port runs as whatever tenant the caller
names, so a NetworkPolicy lets only webserver pods reach it, plus `router.networkPolicy.extraFrom`.
The router port stays open to all. Keep the policy on in clusters that enforce NetworkPolicies.

```yaml
router:
  networkPolicy:
    enabled: true
    extraFrom: []            # callers besides the webserver, standard NetworkPolicy `from` peers
```

### Audit Log Pruning

The `prune-audit-logs` CronJob periodically deletes old rows from the `audit_logs` table so it doesn't grow unbounded. It is **enabled by default**, running daily at noon and removing rows older than `auditLog.retentionDays` (60 by default).

- Build/verify cron expressions with [crontab.guru](https://crontab.guru/).
- Change the schedule (example: hourly):
  ```yaml
  auditLog:
    pruneCronSchedule: "0 * * * *"
  ```
- Change how many days of history to keep:
  ```yaml
  auditLog:
    retentionDays: 90
  ```
- Disable the CronJob entirely by leaving the schedule empty:
  ```yaml
  auditLog:
    pruneCronSchedule: ""
  ```

### MCPX Audit Log Pruning

The `prune-mcpx-audit-events` CronJob keeps the `mcpx_audit_events` table (the history behind the MCPX UI's Audit Log page) bounded. It is **enabled by default**, running hourly. Each run deletes events older than `auditLog.mcpx.retentionDays` (14 by default) and, per owner, every event beyond the newest `auditLog.mcpx.maxEventsPerOwner` (5000 by default). These limits are separate from `auditLog.retentionDays`, which applies to the admin audit log.

- Change how many days of history to keep:
  ```yaml
  auditLog:
    mcpx:
      retentionDays: 30
  ```
- Change how many events each owner keeps:
  ```yaml
  auditLog:
    mcpx:
      maxEventsPerOwner: 10000
  ```
- Turn one limit off by setting it to `0`:
  ```yaml
  auditLog:
    mcpx:
      maxEventsPerOwner: 0
  ```
- Disable the CronJob entirely by leaving the schedule empty:
  ```yaml
  auditLog:
    mcpx:
      pruneCronSchedule: ""
  ```

### ClickHouse (Event Store Analytics)

The chart can deploy an embedded single-node ClickHouse instance for event store analytics. ClickHouse is cluster-internal only and is **not** exposed outside the cluster.

#### Prerequisites

1. Create a Kubernetes secret containing ClickHouse credentials:
   ```bash
   kubectl create secret generic ch-creds -n <namespace> \
     --from-literal=CLICKHOUSE_USER=default \
     --from-literal=CLICKHOUSE_PASSWORD='<strong-password>'
   ```

2. Enable ClickHouse and reference the secret in your values override:
   ```yaml
   clickhouse:
     enabled: true
     credentialsSecret: ch-creds
   ```

When enabled, the chart will:
- Deploy a ClickHouse StatefulSet with a persistent volume (default 10Gi)
- Create a ClusterIP service on port 8123
- Add a ClickHouse migration init container to both hub and webserver (runs after the Prisma migration)
- Inject `CLICKHOUSE_URL` into hub and webserver main containers

If `clickhouse.enabled` is `true` but the credentials secret is missing or empty, `helm install` will fail with a schema validation error.

#### REPL access (debugging)

```bash
kubectl exec -it <release>-clickhouse-0 -n <namespace> -- clickhouse-client \
  --user <user> --password <password>
```

### Installation

Minimal deployment with embedded Postgresql and Redis
```bash
helm install mcpx lunar/lunar-mcpx-webapp --version $CHART_VERSION --set postgres.enabled=true --set redis.enabled=true
```

Alternatively, you may work with a separate values file to handle values override just like any other Helm chart:

```bash
helm install mcpx lunar/lunar-mcpx-webapp --version $CHART_VERSION  -f ./values-override.yaml
```

### MCPX runtime auth

If your MCPX instances need private registry or index credentials at runtime, pre-create the
relevant secrets in the MCPX namespace and reference them through `controller.mcpxRuntimeAuth`.

This is separate from the chart image pull secret above. The chart image pull secret is used by
Kubernetes to pull Lunar images for this deployment, while `controller.mcpxRuntimeAuth` is used at
runtime inside each MCPX instance pod.

Each runtime auth setting accepts one secret per config type. That single secret can still contain
multiple registries or indexes inside the native config format, which matches how Docker, npm, and
uv expect these files to be managed.

For Docker-based MCP servers, create a `docker-registry` secret:

```bash
kubectl create secret docker-registry <secret-name> \
  --docker-server=<registry-host> \
  --docker-username=<username> \
  --docker-password=<token> \
  -n {{ mcpx_namespace }}
```

For npm or npx, create a generic secret with a `.npmrc` key:

```bash
kubectl create secret generic <npm-secret-name> \
  --from-file=.npmrc=<path/to/.npmrc> \
  -n {{ mcpx_namespace }}
```

For uv or uvx, create generic secrets with `uv.toml` and `.netrc` keys as needed:

```bash
kubectl create secret generic <uv-config-secret-name> \
  --from-file=uv.toml=<path/to/uv.toml> \
  -n {{ mcpx_namespace }}

kubectl create secret generic <netrc-secret-name> \
  --from-file=.netrc=<path/to/.netrc> \
  -n {{ mcpx_namespace }}
```

```yaml
controller:
  mcpxRuntimeAuth:
    dockerConfigSecret: <secret-name>
    npmrcSecret: <npm-secret-name>
    uvConfigSecret: <uv-config-secret-name>
    netrcSecret: <netrc-secret-name>
```

`dockerConfigSecret` must reference a `kubernetes.io/dockerconfigjson` secret and is exposed
through `DOCKER_CONFIG`. A single Docker config can include credentials for multiple registries.

`fsGroup` controls which group can read the mounted runtime auth secrets. The default `1002`
matches the current Lunar MCPX image group and can be overridden if a custom MCPX image uses a
different runtime group.

`npmrcSecret` must contain a `.npmrc` key and is exposed through `NPM_CONFIG_USERCONFIG` for npm
and npx. A single `.npmrc` can define multiple registries, scopes, and auth entries.

`uvConfigSecret` must contain a `uv.toml` key and is exposed through `UV_CONFIG_FILE` for uv and
uvx. A single `uv.toml` can define multiple indexes.

`netrcSecret` must contain a `.netrc` key and is exposed through `NETRC` for uv, uvx, and other
tools that honor `.netrc`. A single `.netrc` can contain credentials for multiple hosts.

`decodeBase64`, when set to `true`, treats the referenced runtime-auth secret values as base64-encoded and decodes them at pod startup via an init container. Use this for secret backends (e.g. AWS Secrets Manager) that cannot supply multi-line values cleanly.

Make sure the referenced secrets already exist in the MCPX namespace before MCPX instances are
created or restarted.

### Static OAuth configuration

Use `hub.staticOauth` to configure OAuth credentials that the Hub distributes to all connected
MCPX instances. This is useful for MCP servers that require OAuth authentication (e.g. GitHub, Asana).

Two auth methods are supported - depending on what the provider offers and supports:

- **`device_flow`** — user authorizes via browser, only a client ID is needed.
- **`client_credentials`** — traditional OAuth with client ID and secret.

The `mapping` section maps domains to provider keys, and `providers` defines the credentials and
endpoints for each provider. This allows you to match several related domains (e.g. `github.com`, `api.github.com`) to the same provider config.

**Example: GitHub device flow**

```yaml
hub:
  staticOauth:
    mapping:
      github.com: github
      api.github.com: github
      api.githubcopilot.com: github
    providers:
      github:
        authMethod: device_flow
        credentials:
          clientId: "<from your app>"
        scopes:
          - repo
        endpoints:
          deviceAuthorizationUrl: https://github.com/login/device/code
          tokenUrl: https://github.com/login/oauth/access_token
          userVerificationUrl: https://github.com/login/device
```

**Example: Client credentials flow**

```yaml
hub:
  staticOauth:
    mapping:
      api.example.com: my-provider
    providers:
      my-provider:
        authMethod: client_credentials
        credentials:
          clientId: "..."
          clientSecret: "..."
        scopes:
          - scope1
          - scope2
        tokenAuthMethod: client_secret_basic
```

Supported `tokenAuthMethod` values: `client_secret_basic`, `client_secret_post`,
`client_secret_jwt`, `private_key_jwt`, `tls_client_auth`, `self_signed_tls_client_auth`.
