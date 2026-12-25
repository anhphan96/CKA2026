#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "15: Taints and tolerations"
N=$(first_worker); export N
check "node $N has taint PERMISSION=granted:NoSchedule" \
  bash -c '[[ "$(kubectl get node $N -o jsonpath="{.spec.taints[?(@.key==\"PERMISSION\")].value}:{.spec.taints[?(@.key==\"PERMISSION\")].effect}")" == "granted:NoSchedule" ]]'
check "a Running Pod on $N tolerates PERMISSION=granted:NoSchedule" \
  bash -c 'kubectl get pod -A --field-selector spec.nodeName=$N,status.phase=Running -o jsonpath="{range .items[*]}{range .spec.tolerations[*]}{.key}={.value}:{.effect}{\"\n\"}{end}{end}" | grep -qx "PERMISSION=granted:NoSchedule"'
footer
