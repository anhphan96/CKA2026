#!/bin/bash
kubectl delete ns frontend backend --ignore-not-found
rm -rf /root/network-policies
echo "[OK] Question 9 cleanup complete"
