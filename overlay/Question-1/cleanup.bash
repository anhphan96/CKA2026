#!/bin/bash
helm repo remove argocd >/dev/null 2>&1 || true
rm -f /root/argo-helm.yaml
echo "[OK] Question 1 cleanup complete"
