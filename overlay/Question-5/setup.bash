#!/bin/bash
set -e
S=/root/.cka-prep; mkdir -p $S
# like on Killercoda: local-path provisioner with the default StorageClass local-path
if ! kubectl get sc local-path >/dev/null 2>&1; then
  kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.31/deploy/local-path-storage.yaml
  touch $S/q5-installed-local-path
fi
kubectl get sc -o jsonpath='{range .items[*]}{.metadata.name}={.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}{"\n"}{end}' > $S/q5-defaults
kubectl patch sc local-path -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
kubectl get sc
