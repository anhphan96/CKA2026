#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "14: Fix kube-apiserver"
M=/etc/kubernetes/manifests/kube-apiserver.yaml
check "kube-apiserver uses the etcd client port 2379" grep -qE -- '--etcd-servers=.*:2379' $M
check "kube-apiserver no longer points to the peer port 2380" bash -c "! grep -q ':2380' $M"
check "kube-apiserver is healthy (waits up to 120s)" \
  timeout --foreground $(w 120) bash -c 'until kubectl get --raw=/readyz >/dev/null 2>&1; do sleep 5; done'
check "kubectl get nodes works" kubectl get nodes
footer
