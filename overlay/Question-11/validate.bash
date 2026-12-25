#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "11: Install a CNI with NetworkPolicy support"
MODE=$(cat $STATE_DIR/q11-mode 2>/dev/null || echo other)
check "Calico chosen: tigera-operator is installed and Available (waits up to 120s)" \
  kubectl -n tigera-operator wait deploy tigera-operator --for=condition=Available --timeout=$(w 120)s
if [[ "$MODE" == "flannel" ]]; then
  check "a Calico Installation resource exists" kubectl get installation default
  check "calico-node runs on every node (waits up to 300s)" \
    timeout --foreground $(w 300) bash -c 'until [[ "$(kubectl -n calico-system get ds calico-node -o jsonpath="{.status.numberReady}")" == "$(kubectl get nodes --no-headers | wc -l)" ]]; do sleep 5; done'
  check "all nodes are Ready (waits up to 120s)" \
    kubectl wait node --all --for=condition=Ready --timeout=$(w 120)s
  check "Pods get an IP and start (test Pod, waits up to 120s)" \
    bash -c 'kubectl delete pod q11-test --ignore-not-found --force --grace-period=0 >/dev/null 2>&1; kubectl run q11-test --image=busybox:1 --restart=Never -- sleep 300 >/dev/null && kubectl wait pod q11-test --for=condition=Ready --timeout='"$(w 120)"'s; RC=$?; kubectl delete pod q11-test --force --grace-period=0 >/dev/null 2>&1; exit $RC'
fi
footer
