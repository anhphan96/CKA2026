#!/bin/bash
kubectl delete ns priority --ignore-not-found
kubectl delete priorityclass user-critical high-priority --ignore-not-found
echo "[OK] Question 6 cleanup complete"
