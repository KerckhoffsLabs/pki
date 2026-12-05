{{- define "step-intune.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "step-intune.fullname" -}}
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

{{- define "step-intune.selectorLabels" -}}
app.kubernetes.io/name: {{ include "step-intune.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "step-intune.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{ include "step-intune.selectorLabels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/* The bridge's config.yaml. No secrets: they come from the environment. */}}
{{- define "step-intune.config" -}}
{{- $intune := dict "tenant_id" .Values.intune.tenantId "client_id" .Values.intune.clientId "caller_info" .Values.intune.callerInfo -}}
{{- /* Endpoints are written only when set; scep-intune defaults the others to the commercial cloud. */ -}}
{{- range $valueName, $configKey := dict "authorityHost" "authority_host" "graphUrl" "graph_url" "resourceUrl" "resource_url" "appId" "app_id" -}}
{{- with index $.Values.intune $valueName }}
{{- $_ := set $intune $configKey . -}}
{{- end }}
{{- end -}}
{{- $tls := dict "enabled" true "cert" "/etc/step-intune/tls/tls.crt" "key" "/etc/step-intune/tls/tls.key" -}}
{{- if .Values.clientAuth.caConfigMap }}
{{- $_ := set $tls "client_ca" "/etc/step-intune/client-ca/ca.crt" -}}
{{- $_ := set $tls "client_dns_names" .Values.clientAuth.dnsNames -}}
{{- end }}
{{- $config := dict
  "server" (dict "listen" ":8443" "tls" $tls)
  "logging" (dict "output" "stdout" "format" .Values.logging.format "level" .Values.logging.level)
  "intune" $intune
-}}
{{- toYaml $config | trimSuffix "\n" }}
{{- end }}

{{/* Fails with a clear message when a required value is missing. */}}
{{- define "step-intune.validate" -}}
{{- if not .Values.image.tag }}
{{- fail "image.tag is required: a tag published by this repository's CD workflow" }}
{{- end }}
{{- if not .Values.intune.tenantId }}
{{- fail "intune.tenantId is required: the Entra ID tenant (directory) ID" }}
{{- end }}
{{- if not .Values.intune.clientId }}
{{- fail "intune.clientId is required: the application (client) ID of the Entra app registration" }}
{{- end }}
{{- if not .Values.secrets.existingSecret }}
{{- fail "secrets.existingSecret is required: the Secret with the Intune client secret and the two webhook secrets (docs/intune.md)" }}
{{- end }}
{{- if not .Values.tls.existingSecret }}
{{- fail "tls.existingSecret is required: the kubernetes.io/tls Secret with the bridge's certificate (docs/intune.md)" }}
{{- end }}
{{- if and .Values.clientAuth.caConfigMap (not .Values.clientAuth.dnsNames) }}
{{- fail "clientAuth.dnsNames is required with clientAuth.caConfigMap: one of step-ca's ca.dnsNames; the CA alone also admits the devices' certificates" }}
{{- end }}
{{- if and .Values.clientAuth.dnsNames (not .Values.clientAuth.caConfigMap) }}
{{- fail "clientAuth.caConfigMap is required with clientAuth.dnsNames: the ConfigMap with step-ca's root certificate" }}
{{- end }}
{{- end }}
