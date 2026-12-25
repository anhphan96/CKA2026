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
# only wait for the rollout when the PVC is bound (otherwise the Pod can never start)
if [[ "$(p "{.status.phase}" 2>/dev/null)" == "Bound" ]]; then T=$(w 120); else T=3; fi
if ! check "Deployment mariadb is running and stable (waits up to ${T}s)" \
     kubectl -n mariadb rollout status deploy mariadb --timeout=${T}s; then
  echo "  --- why the Pod is not ready:"
  kubectl -n mariadb get pod -o wide 2>&1 | sed 's/^/    /'
  kubectl -n mariadb get events --sort-by=.lastTimestamp 2>/dev/null | tail -4 | sed 's/^/    /'
fi
footer
