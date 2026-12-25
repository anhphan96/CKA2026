#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "1: Argo CD Helm template"
F=/root/argo-helm.yaml
check "Helm repo argocd points to https://argoproj.github.io/argo-helm" \
  bash -c 'helm repo list 2>/dev/null | awk '"'"'$1=="argocd"{print $2}'"'"' | grep -qE "^https://argoproj.github.io/argo-helm/?$"'
check "$F exists" test -s "$F"
check "rendered from chart argo-cd version 7.7.3" grep -q "helm.sh/chart: argo-cd-7.7.3" "$F"
check "release name is argocd" grep -q "app.kubernetes.io/instance: argocd" "$F"
check "resources are in namespace argocd" grep -qE "^\s+namespace: argocd\s*$" "$F"
check "no CustomResourceDefinitions in the manifest" bash -c '! grep -q "kind: CustomResourceDefinition" /root/argo-helm.yaml'
footer
