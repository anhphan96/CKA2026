#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "4: Resource requests and limits"
j() { kubectl get deploy wordpress -o jsonpath="$1"; }
export -f j
check "Deployment wordpress exists" kubectl get deploy wordpress
for k in requests limits; do
  for r in cpu memory; do
    check "init container and main container have the same $k.$r (and it is set)" \
      bash -c "I=\$(j '{.spec.template.spec.initContainers[0].resources.$k.$r}'); M=\$(j '{.spec.template.spec.containers[0].resources.$k.$r}'); [[ -n \"\$I\" && \"\$I\" == \"\$M\" ]]"
  done
done
check "Deployment is scaled back to 3 replicas" bash -c '[[ "$(j "{.spec.replicas}")" == "3" ]]'
check "all 3 Pods are Ready (waits up to 180s)" \
  timeout --foreground $(w 180) bash -c 'until [[ "$(j "{.status.readyReplicas}")" == "3" ]]; do sleep 5; done'
footer
