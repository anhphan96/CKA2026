#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "11: Install a CNI with NetworkPolicy support"
check "Calico chosen (it supports NetworkPolicy): namespace tigera-operator exists" kubectl get ns tigera-operator
check "installed from the manifest: CRD installations.operator.tigera.io exists (kubectl apply rejects it: too long; use kubectl create -f)" \
  kubectl get crd installations.operator.tigera.io
check "tigera-operator Deployment is Available (waits up to 120s)" \
  kubectl -n tigera-operator wait deploy tigera-operator --for=condition=Available --timeout=$(w 120)s
footer
