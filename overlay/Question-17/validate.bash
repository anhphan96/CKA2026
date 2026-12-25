#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "17: TLS configuration"
check "ConfigMap nginx-config only allows TLSv1.3" \
  bash -c 'C=$(kubectl -n nginx-static get cm nginx-config -o jsonpath="{.data.nginx\.conf}"); echo "$C" | grep -qE "ssl_protocols\s+TLSv1\.3\s*;" && ! echo "$C" | grep -q "TLSv1.2"'
check "/etc/hosts maps ckaquestion.k8s.local to the ClusterIP of nginx-service" \
  bash -c 'IP=$(kubectl -n nginx-static get svc nginx-service -o jsonpath="{.spec.clusterIP}"); grep -qE "^$IP\s+(.*\s)?ckaquestion\.k8s\.local(\s|$)" /etc/hosts'
check "curl --tlsv1.3 https://ckaquestion.k8s.local works (waits up to 60s)" \
  timeout --foreground $(w 60) bash -c 'until curl -sk -m 5 --tlsv1.3 https://ckaquestion.k8s.local | grep -q "Hello TLS"; do sleep 3; done'
check "curl --tls-max 1.2 https://ckaquestion.k8s.local fails (nginx was restarted with the new config)" \
  bash -c '! curl -sk -m 5 --tls-max 1.2 https://ckaquestion.k8s.local'
footer
