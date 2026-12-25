#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "10: HPA"
h() { kubectl -n autoscale get hpa apache-server -o jsonpath="$1"; }
export -f h
check "HPA apache-server exists in autoscale" kubectl -n autoscale get hpa apache-server
check "targets Deployment apache-deployment" \
  bash -c '[[ "$(h "{.spec.scaleTargetRef.kind}")" == "Deployment" && "$(h "{.spec.scaleTargetRef.name}")" == "apache-deployment" ]]'
check "50% average CPU utilization" \
  bash -c '[[ "$(h "{.spec.metrics[?(@.resource.name==\"cpu\")].resource.target.averageUtilization}")" == "50" ]]'
check "minReplicas 1, maxReplicas 4" bash -c '[[ "$(h "{.spec.minReplicas}")" == "1" && "$(h "{.spec.maxReplicas}")" == "4" ]]'
check "scale-down stabilization window 30s" \
  bash -c '[[ "$(h "{.spec.behavior.scaleDown.stabilizationWindowSeconds}")" == "30" ]]'
footer
