#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "9: NetworkPolicy"
check "NetworkPolicy policy-z is deployed in backend" kubectl -n backend get networkpolicy policy-z
check "policy-z selects the backend Pods" \
  bash -c '[[ "$(kubectl -n backend get networkpolicy policy-z -o jsonpath="{.spec.podSelector.matchLabels.app}")" == "backend" ]]'
check "the too permissive policy-x is not deployed" bash -c '! kubectl -n backend get networkpolicy policy-x'
check "the too permissive policy-y is not deployed" bash -c '! kubectl -n backend get networkpolicy policy-y'
footer
