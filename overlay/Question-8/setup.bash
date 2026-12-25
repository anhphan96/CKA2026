#!/bin/bash
set -e
cd /root && bash "$UPSTREAM_DIR/Question-8/LabSetUp.bash"
# the CRDs must be registered before the question starts, otherwise
# `kubectl explain certificate...` fails for a few seconds right after setup
kubectl wait --for=condition=Established crd/certificates.cert-manager.io --timeout=120s
timeout 120 bash -c 'until kubectl explain certificate.spec.subject >/dev/null 2>&1; do sleep 3; done'
