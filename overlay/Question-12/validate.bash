#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "12: Reuse a retained PersistentVolume"
p() { kubectl -n mariadb get pvc mariadb -o jsonpath="$1"; }
export -f p
check "still exactly one PersistentVolume (mariadb-pv reused, none created)" \
  bash -c '[[ "$(kubectl get pv --no-headers | wc -l)" == "1" ]] && kubectl get pv mariadb-pv'
check "PVC mariadb exists in mariadb" kubectl -n mariadb get pvc mariadb
check "PVC accessMode ReadWriteOnce, storage 250Mi" \
  bash -c '[[ "$(p "{.spec.accessModes[0]}")" == "ReadWriteOnce" && "$(p "{.spec.resources.requests.storage}")" == "250Mi" ]]'
check "PVC is Bound to mariadb-pv" \
  bash -c '[[ "$(p "{.status.phase}")" == "Bound" && "$(p "{.spec.volumeName}")" == "mariadb-pv" ]]'
check "Deployment mariadb uses the PVC mariadb" \
  bash -c 'kubectl -n mariadb get deploy mariadb -o jsonpath="{.spec.template.spec.volumes[*].persistentVolumeClaim.claimName}" | grep -qw mariadb'
check "Deployment mariadb is running and stable (waits up to 180s)" \
  kubectl -n mariadb rollout status deploy mariadb --timeout=$(w 180)s
footer
