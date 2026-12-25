#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "2: Sidecar"
d() { kubectl get deploy wordpress -o jsonpath="$1"; }
export -f d
check "Deployment wordpress exists" kubectl get deploy wordpress
check "container sidecar uses image busybox:stable" \
  bash -c '[[ "$(d "{.spec.template.spec.containers[?(@.name==\"sidecar\")].image}")" == "busybox:stable" ]]'
check "sidecar runs /bin/sh -c tail -f /var/log/wordpress.log" \
  bash -c 'C="$(d "{.spec.template.spec.containers[?(@.name==\"sidecar\")].command}") $(d "{.spec.template.spec.containers[?(@.name==\"sidecar\")].args}")"; [[ "$C" == *"/bin/sh"* && "$C" == *"tail -f /var/log/wordpress.log"* ]]'
check "sidecar mounts a volume at /var/log" \
  bash -c 'd "{.spec.template.spec.containers[?(@.name==\"sidecar\")].volumeMounts[*].mountPath}" | grep -qw /var/log'
check "wordpress container mounts the same volume at /var/log" \
  bash -c 'S=$(d "{.spec.template.spec.containers[?(@.name==\"sidecar\")].volumeMounts[?(@.mountPath==\"/var/log\")].name}"); W=$(d "{.spec.template.spec.containers[?(@.name==\"wordpress\")].volumeMounts[?(@.mountPath==\"/var/log\")].name}"); [[ -n "$S" && "$S" == "$W" ]]'
check "Deployment rolled out (waits up to 120s)" \
  kubectl rollout status deploy wordpress --timeout=$(w 120)s
sidecar_logs() {   # logs of the sidecar in pods that are not being deleted
  kubectl get pods -o jsonpath='{range .items[*]}{.metadata.name}{"|"}{.metadata.deletionTimestamp}{"|"}{.spec.containers[*].name}{"\n"}{end}' |
    awk -F'|' '$2=="" && $3 ~ /(^| )sidecar( |$)/ {print $1}' |
    while read -r P; do kubectl logs "$P" -c sidecar --tail=5 2>/dev/null; done
}
export -f sidecar_logs
check "sidecar logs show the wordpress log lines" \
  timeout --foreground $(w 45) bash -c 'until sidecar_logs | grep -q "WordPress is running"; do sleep 3; done'
footer
