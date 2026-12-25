#!/bin/bash
kubectl delete ns web-app --ignore-not-found
kubectl delete gatewayclass nginx-class --ignore-not-found 2>/dev/null
if [[ ! -f /root/.cka-prep/q3-had-gwapi ]]; then
  kubectl get crd -o name | grep 'gateway.networking.k8s.io' | xargs -r kubectl delete --ignore-not-found
fi
rm -f /root/.cka-prep/q3-had-gwapi
echo "[OK] Question 3 cleanup complete"
