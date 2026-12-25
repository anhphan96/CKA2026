#!/bin/bash
kubectl delete ns nginx-static --ignore-not-found
sed -i '/ckaquestion\.k8s\.local/d' /etc/hosts
rm -f /root/tls.key /root/tls.crt
echo "[OK] Question 17 cleanup complete"
