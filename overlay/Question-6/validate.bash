#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "6: PriorityClass"
check "PriorityClass high-priority exists" kubectl get priorityclass high-priority
check "value is one less than the highest other user-defined PriorityClass" \
  bash -c 'MAX=$(kubectl get pc -o jsonpath="{range .items[*]}{.metadata.name}={.value}{\"\n\"}{end}" | grep -vE "^(system-|high-priority=)" | cut -d= -f2 | sort -n | tail -1); [[ -n "$MAX" && "$(kubectl get pc high-priority -o jsonpath="{.value}")" == "$((MAX - 1))" ]]'
check "Deployment busybox-logger uses priorityClassName high-priority" \
  bash -c '[[ "$(kubectl -n priority get deploy busybox-logger -o jsonpath="{.spec.template.spec.priorityClassName}")" == "high-priority" ]]'
check "busybox-logger rolled out (waits up to 90s)" \
  kubectl -n priority rollout status deploy busybox-logger --timeout=$(w 90)s
footer
