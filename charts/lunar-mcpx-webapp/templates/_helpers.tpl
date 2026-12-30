{{/*
Expand the name of the chart.
*/}}
{{- define "lunar-mcpx-webapp.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "lunar-mcpx-webapp.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "lunar-mcpx-webapp.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Resolve MCPX version for UI and SERVER tag/env: global.mcpxVersion override falls back to chart mcpxVersion annotation.
*/}}
{{- define "lunar-mcpx-webapp.mcpxVersion" -}}
{{- $global := .Values.global -}}
{{- coalesce $global.mcpxVersion .Chart.Annotations.mcpxVersion -}}
{{- end }}

{{/*
Default registry base paths per group and environment. When a group's selector
(global.webappRepository / global.mcpxRepository) is "dev" or "boomipoc", the
prod base path below is replaced (plain string replacement) with the selected
environment's base path inside each service's image.repository — everything
after the base (image name and any sub-path) is preserved. The dev/boomipoc
bases can be overridden with global.webappRepositoryDev / global.mcpxRepositoryDev
and global.webappRepositoryBoomipoc / global.mcpxRepositoryBoomipoc.
*/}}
{{- define "lunar-mcpx-webapp.webappRepositoryProd.default" -}}us-central1-docker.pkg.dev/prj-common-442813/lunar-private{{- end -}}
{{- define "lunar-mcpx-webapp.webappRepositoryDev.default" -}}us-central1-docker.pkg.dev/prj-common-442813/lunar-playground{{- end -}}
{{- define "lunar-mcpx-webapp.webappRepositoryBoomipoc.default" -}}us-central1-docker.pkg.dev/prj-common-442813/lunar-boomi-poc{{- end -}}
{{- define "lunar-mcpx-webapp.mcpxRepositoryProd.default" -}}us-central1-docker.pkg.dev/prj-common-442813/mcpx{{- end -}}
{{- define "lunar-mcpx-webapp.mcpxRepositoryDev.default" -}}us-central1-docker.pkg.dev/prj-common-442813/mcpx-dev{{- end -}}
{{- define "lunar-mcpx-webapp.mcpxRepositoryBoomipoc.default" -}}us-central1-docker.pkg.dev/prj-common-442813/mcpx-boomi-poc{{- end -}}

{{/*
Resolve a webapp image repository based on global.webappRepository.
- "prod" (default): use the service's configured image.repository as-is.
- "dev": replace the prod base path with the dev base path (string replacement).
- "boomipoc": replace the prod base path with the boomipoc base path (string replacement).
  Repositories that don't contain the prod base are left unchanged.
Usage:
{{ include "lunar-mcpx-webapp.webappImage" (dict "repo" .Values.webserver.image.repository "context" .) }}
*/}}
{{- define "lunar-mcpx-webapp.webappImage" -}}
{{- $selector := .context.Values.global.webappRepository | default "prod" -}}
{{- if eq $selector "dev" -}}
{{- $prodBase := include "lunar-mcpx-webapp.webappRepositoryProd.default" .context -}}
{{- $devBase := .context.Values.global.webappRepositoryDev | default (include "lunar-mcpx-webapp.webappRepositoryDev.default" .context) -}}
{{- .repo | replace $prodBase $devBase -}}
{{- else if eq $selector "boomipoc" -}}
{{- $prodBase := include "lunar-mcpx-webapp.webappRepositoryProd.default" .context -}}
{{- $boomipocBase := .context.Values.global.webappRepositoryBoomipoc | default (include "lunar-mcpx-webapp.webappRepositoryBoomipoc.default" .context) -}}
{{- .repo | replace $prodBase $boomipocBase -}}
{{- else -}}
{{- .repo -}}
{{- end -}}
{{- end -}}

{{/*
Resolve an mcpx image repository based on global.mcpxRepository.
- "prod" (default): use the provided image.repository as-is.
- "dev": replace the prod base path with the dev base path (string replacement).
- "boomipoc": replace the prod base path with the boomipoc base path (string replacement).
  Repositories that don't contain the prod base are left unchanged.
Usage:
{{ include "lunar-mcpx-webapp.mcpxImage" (dict "repo" .Values.ui.image.repository "context" .) }}
*/}}
{{- define "lunar-mcpx-webapp.mcpxImage" -}}
{{- $selector := .context.Values.global.mcpxRepository | default "prod" -}}
{{- if eq $selector "dev" -}}
{{- $prodBase := include "lunar-mcpx-webapp.mcpxRepositoryProd.default" .context -}}
{{- $devBase := .context.Values.global.mcpxRepositoryDev | default (include "lunar-mcpx-webapp.mcpxRepositoryDev.default" .context) -}}
{{- .repo | replace $prodBase $devBase -}}
{{- else if eq $selector "boomipoc" -}}
{{- $prodBase := include "lunar-mcpx-webapp.mcpxRepositoryProd.default" .context -}}
{{- $boomipocBase := .context.Values.global.mcpxRepositoryBoomipoc | default (include "lunar-mcpx-webapp.mcpxRepositoryBoomipoc.default" .context) -}}
{{- .repo | replace $prodBase $boomipocBase -}}
{{- else -}}
{{- .repo -}}
{{- end -}}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "lunar-mcpx-webapp.labels" -}}
helm.sh/chart: {{ include "lunar-mcpx-webapp.chart" . }}
{{ include "lunar-mcpx-webapp.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "lunar-mcpx-webapp.selectorLabels" -}}
app.kubernetes.io/name: {{ include "lunar-mcpx-webapp.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Renders a value that contains template.
Usage:
{{ include "lunar-mcpx-webapp.tplvalues.render" ( dict "value" .Values.path.to.the.Value "context" $) }}
*/}}
{{/*
ClickHouse connection URL built at runtime via K8s variable substitution.
CLICKHOUSE_USER and CLICKHOUSE_PASSWORD must be available via envFrom.
*/}}
{{- define "lunar-mcpx-webapp.clickhouseUrl" -}}
http://$(CLICKHOUSE_USER):$(CLICKHOUSE_PASSWORD)@{{ include "lunar-mcpx-webapp.fullname" . }}-clickhouse:8123
{{- end }}

{{- define "lunar-mcpx-webapp.tplvalues.render" -}}
    {{- if typeIs "string" .value }}
        {{- tpl .value .context }}
    {{- else }}
        {{- tpl (.value | toYaml) .context }}
    {{- end }}
{{- end -}}

{{/*
Prisma pool env vars from a service's values (e.g. .Values.hub).
Unset knobs are omitted so the service falls back to Prisma defaults.
Usage:
{{- include "lunar-mcpx-webapp.dbPoolEnv" .Values.hub | nindent 12 }}
*/}}
{{- define "lunar-mcpx-webapp.dbPoolEnv" -}}
{{- with .db }}
{{- with .connectionLimit }}
- name: DB_CONNECTION_LIMIT
  value: {{ . | quote }}
{{- end }}
{{- with .poolTimeoutSeconds }}
- name: DB_POOL_TIMEOUT_SECONDS
  value: {{ . | quote }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Whether HPA is enabled for a service key (global.hpa + per-service override,
service-level wins). Renders "true" or nothing, so `if`/`not` work directly.
Usage: {{ if include "lunar-mcpx-webapp.hpaEnabled" (dict "key" "router" "context" $) }}
*/}}
{{- define "lunar-mcpx-webapp.hpaEnabled" -}}
{{- $ghpa := .context.Values.global.hpa | default dict -}}
{{- $shpa := (get .context.Values .key).hpa | default dict -}}
{{- if ternary $shpa.enabled ($ghpa.enabled | default false) (hasKey $shpa "enabled") -}}true{{- end -}}
{{- end -}}

{{/*
Effective hpa.minReplicas for a service key. Also used by pdb.yaml's
replica-floor check once a service's HPA owns its replica count.
Usage: {{ include "lunar-mcpx-webapp.hpaMinReplicas" (dict "key" "router" "context" $) }}
*/}}
{{- define "lunar-mcpx-webapp.hpaMinReplicas" -}}
{{- $ghpa := .context.Values.global.hpa | default dict -}}
{{- $shpa := (get .context.Values .key).hpa | default dict -}}
{{- ternary $shpa.minReplicas ($ghpa.minReplicas | default 2) (hasKey $shpa "minReplicas") -}}
{{- end -}}

{{/*
Container securityContext fields required by Pod Security Standards
"restricted" beyond what each template already sets: a seccomp profile
and dropping all capabilities.
Usage:
{{- include "lunar-mcpx-webapp.restrictedSeccompAndCaps" . | nindent 12 }}
*/}}
{{- define "lunar-mcpx-webapp.restrictedSeccompAndCaps" -}}
seccompProfile:
  type: RuntimeDefault
capabilities:
  drop: ["ALL"]
{{- end }}

{{/*
auth-bff's public origin: from a AUTH_BFF_URL (or the deprecated OIDC_REDIRECT_URI)
set in global or auth extraEnvVars, else the first auth ingress domain. Empty when
neither is known.
*/}}
{{- define "lunar-mcpx-webapp.authOrigin" -}}
{{- $override := "" -}}
{{- range concat (.Values.global.extraEnvVars | default (list)) (.Values.auth.extraEnvVars | default (list)) -}}
{{- if and (has .name (list "AUTH_BFF_URL" "OIDC_REDIRECT_URI")) .value -}}
{{- $override = tpl .value $ -}}
{{- end -}}
{{- end -}}
{{- if $override -}}
{{- $url := urlParse $override -}}
{{- printf "%s://%s" $url.scheme $url.host -}}
{{- else if .Values.ingress.enabled -}}
{{- printf "https://%s" (first .Values.ingress.domains.auth) -}}
{{- end -}}
{{- end }}

{{/*
The auth-defaults ConfigMap's data, also hashed into auth-bff's pod annotations.
*/}}
{{- define "lunar-mcpx-webapp.authDefaults" -}}
AUTH_BFF_URL: {{ include "lunar-mcpx-webapp.authOrigin" . | quote }}
{{- end }}

{{/*
MULTI_TENANCY_HOST_TEMPLATES as JSON: each surface's hostname on the install's
domain, "<prefix>-{tenant}.<domain>", or "{tenant}.<domain>" for an empty prefix.
*/}}
{{- define "lunar-mcpx-webapp.multiTenancyHostTemplates" -}}
{{- $mt := .Values.multiTenancy -}}
{{- $domain := required "multiTenancy.domain is required when multiTenancy.enabled is true" $mt.domain -}}
{{- $templates := dict -}}
{{- range $surface := list "admin" "app" "auth" "ui" "router" -}}
{{- $prefix := index $mt.hostPrefixes $surface | default "" -}}
{{- if $prefix -}}
{{- $_ := set $templates $surface (printf "%s-{tenant}.%s" $prefix $domain) -}}
{{- else -}}
{{- $_ := set $templates $surface (printf "{tenant}.%s" $domain) -}}
{{- end -}}
{{- end -}}
{{- $templates | toJson -}}
{{- end }}

{{/*
Routes for an Ingress that matches any tenant: {"routes": [{"service", "host"}]}, "*" standing for the tenant.
A surface with an empty prefix ("*.<domain>") also matches the others' hosts, so it is listed last.
*/}}
{{- define "lunar-mcpx-webapp.multiTenancyRoutes" -}}
{{- $hosts := include "lunar-mcpx-webapp.multiTenancyHostTemplates" . | replace "{tenant}" "*" | fromJson -}}
{{- $surfaces := dict "admin" "admin" "webserver" "app" "auth" "auth" "ui" "ui" "router" "router" -}}
{{- $specific := list -}}
{{- $catchAll := list -}}
{{- $empty := list -}}
{{- range $service := list "admin" "webserver" "auth" "ui" "router" -}}
{{- $surface := index $surfaces $service -}}
{{- $route := dict "service" $service "host" (index $hosts $surface) -}}
{{- if hasPrefix "*." $route.host -}}
{{- $catchAll = append $catchAll $route -}}
{{- $empty = append $empty $surface -}}
{{- else -}}
{{- $specific = append $specific $route -}}
{{- end -}}
{{- end -}}
{{- if gt (len $empty) 1 -}}
{{- fail (printf "multiTenancy.hostPrefixes: only one can be empty when the Ingress matches any tenant; empty now: %s" (join ", " $empty)) -}}
{{- end -}}
{{- dict "routes" (concat $specific $catchAll) | toJson -}}
{{- end }}

{{/*
Multi-tenancy env for one service, when multiTenancy.enabled: MULTI_TENANCY
and MULTI_TENANCY_HOST_TEMPLATES. A name already set in global or the service's
extraEnvVars is left to that entry.
Usage:
{{- include "lunar-mcpx-webapp.multiTenancyEnv" (dict "context" $ "extraEnvVars" .Values.auth.extraEnvVars) | nindent 12 }}
*/}}
{{- define "lunar-mcpx-webapp.multiTenancyEnv" -}}
{{- $ctx := .context -}}
{{- if $ctx.Values.multiTenancy.enabled -}}
{{- $names := list -}}
{{- range concat ($ctx.Values.global.extraEnvVars | default (list)) (.extraEnvVars | default (list)) -}}
{{- $names = append $names .name -}}
{{- end -}}
{{- if not (has "MULTI_TENANCY" $names) }}
- name: MULTI_TENANCY
  value: "true"
{{- end }}
{{- if not (has "MULTI_TENANCY_HOST_TEMPLATES" $names) }}
- name: MULTI_TENANCY_HOST_TEMPLATES
  value: {{ include "lunar-mcpx-webapp.multiTenancyHostTemplates" $ctx | squote }}
{{- end }}
{{- end -}}
{{- end }}

{{/*
What the controller may do with MCPX instances in a tenant's namespace. Cluster-wide,
so named after the release's namespace too.
*/}}
{{- define "lunar-mcpx-webapp.tenantInstancesClusterRole" -}}
{{- printf "%s-%s-tenant-instances" .Release.Namespace (include "lunar-mcpx-webapp.fullname" .) }}
{{- end }}

{{/*
A database URL pointed at the tables' owner, for migrations and jobs, when
multiTenancy.separateOwnerRole. Kubernetes fills "$(VAR)" from the
container's env, envFrom included. Goes last in env, so it wins.
Usage:
{{- include "lunar-mcpx-webapp.ownerDatabaseUrlEnv" (dict "context" $) | nindent 12 }}
{{- include "lunar-mcpx-webapp.ownerDatabaseUrlEnv" (dict "context" $ "name" "AI_GATEWAY_SHARED_DATABASE_URL" "ownerName" "AI_GATEWAY_SHARED_CROSS_TENANT_DATABASE_URL") | nindent 12 }}
*/}}
{{- define "lunar-mcpx-webapp.ownerDatabaseUrlEnv" -}}
{{- if .context.Values.multiTenancy.separateOwnerRole }}
- name: {{ .name | default "DATABASE_URL" }}
  value: "$({{ .ownerName | default "CROSS_TENANT_DATABASE_URL" }})"
{{- end -}}
{{- end }}

{{/*
The identity broker's products as JSON. Unset = mcpx alone, on auth-bff's
callbacks under its public origin.
*/}}
{{- define "lunar-mcpx-webapp.identityBrokerProducts" -}}
{{- if .Values.identityBroker.products -}}
{{- .Values.identityBroker.products | toJson -}}
{{- else -}}
{{- $origin := "" -}}
{{- if .Values.multiTenancy.enabled -}}
{{- /* Each tenant's own auth host, as "{tenant}" the broker matches. */ -}}
{{- $origin = printf "https://%s" (index (include "lunar-mcpx-webapp.multiTenancyHostTemplates" . | fromJson) "auth") -}}
{{- else -}}
{{- $origin = include "lunar-mcpx-webapp.authOrigin" . | required "identityBroker.products is required when ingress is off and no AUTH_BFF_URL is set for auth" -}}
{{- end -}}
{{- list (dict
  "productId" "mcpx"
  "redirectUris" (list (print $origin "/callback") (print $origin "/runtime/callback") (print $origin "/oauth/callback"))
  "postLogoutRedirectUris" (list (print $origin "/logout/callback") (print $origin "/runtime/logout/callback"))
) | toJson -}}
{{- end -}}
{{- end }}

{{/*
The identity broker's resources, gated by global.manageResources like the other services.
*/}}
{{- define "lunar-mcpx-webapp.identityBrokerResources" -}}
{{- if or .Values.global.manageResources.limits .Values.global.manageResources.requests -}}
resources:
  {{- if .Values.global.manageResources.limits }}
  {{- with .Values.identityBroker.resources.limits }}
  limits:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- end }}
  {{- if .Values.global.manageResources.requests }}
  {{- with .Values.identityBroker.resources.requests }}
  requests:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- end }}
{{- end }}
{{- end }}
