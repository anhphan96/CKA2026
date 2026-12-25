#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "8: CRDs"
check "/root/resources.yaml exists" test -s /root/resources.yaml
for c in certificates.cert-manager.io certificaterequests.cert-manager.io issuers.cert-manager.io \
         clusterissuers.cert-manager.io orders.acme.cert-manager.io challenges.acme.cert-manager.io; do
  check "resources.yaml lists $c" grep -q "$c" /root/resources.yaml
done
check "/root/subject.yaml exists" test -s /root/subject.yaml
check "subject.yaml documents Certificate spec.subject (kubectl explain)" \
  bash -c 'grep -qi "certificate" /root/subject.yaml && grep -q "organizations" /root/subject.yaml && grep -q "countries" /root/subject.yaml'
footer
