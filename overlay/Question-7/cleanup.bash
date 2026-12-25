#!/bin/bash
kubectl delete ns echo-sound --ignore-not-found
sed -i '/[[:space:]]example\.org/d' /etc/hosts
echo "[OK] Question 7 cleanup complete"
