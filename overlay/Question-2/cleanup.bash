#!/bin/bash
kubectl delete deploy wordpress --ignore-not-found
kubectl delete svc wordpress --ignore-not-found
echo "[OK] Question 2 cleanup complete"
