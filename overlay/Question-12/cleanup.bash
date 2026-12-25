#!/bin/bash
source "$(dirname "$0")/../lib.bash" >/dev/null
kubectl delete ns mariadb --ignore-not-found
kubectl delete pv mariadb-pv --ignore-not-found
rm -f /root/mariadb-deploy.yaml
for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
  if [[ "$N" == "$(hostname)" ]]; then rm -rf /mnt/data/mariadb; else $SSH -n "$N" rm -rf /mnt/data/mariadb 2>/dev/null; fi
done
echo "[OK] Question 12 cleanup complete"
