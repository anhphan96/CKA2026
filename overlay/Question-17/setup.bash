#!/bin/bash
set -e
cd /root && bash "$UPSTREAM_DIR/Question-17/LabSetUp.bash"
rm -f /root/tls.key /root/tls.crt
# the question talks about a Service nginx-service (the upstream setup names it nginx-static)
kubectl -n nginx-static expose deployment nginx-static --port=443 --target-port=443 --name=nginx-service
