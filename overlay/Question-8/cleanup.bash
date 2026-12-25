#!/bin/bash
kubectl delete ns cert-manager --ignore-not-found
kubectl get crd -o name | grep 'cert-manager.io' | xargs -r kubectl delete --ignore-not-found
rm -f /root/resources.yaml /root/subject.yaml
echo "[OK] Question 8 cleanup complete"
