#!/bin/bash
for P in $(kubectl get pod -A -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}={range .spec.tolerations[*]}{.key},{end}{"\n"}{end}' | grep 'PERMISSION,' | cut -d= -f1); do
  kubectl -n "${P%%/*}" delete pod "${P#*/}" --force --grace-period=0 2>/dev/null
done
for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
  kubectl taint node "$N" PERMISSION- >/dev/null 2>&1 || true
done
echo "[OK] Question 15 cleanup complete"
