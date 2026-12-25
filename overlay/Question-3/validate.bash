#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "3: Ingress to Gateway API"
g() { kubectl -n web-app get gateway web-gateway -o jsonpath="$1"; }
r() { kubectl -n web-app get httproute web-route -o jsonpath="$1"; }
export -f g r
check "Gateway web-gateway exists in web-app" kubectl -n web-app get gateway web-gateway
check "Gateway uses GatewayClass nginx-class" bash -c '[[ "$(g "{.spec.gatewayClassName}")" == "nginx-class" ]]'
check "HTTPS listener on port 443" bash -c '[[ "$(g "{.spec.listeners[?(@.protocol==\"HTTPS\")].port}")" == "443" ]]'
check "listener hostname gateway.web.k8s.local" \
  bash -c '[[ "$(g "{.spec.listeners[?(@.protocol==\"HTTPS\")].hostname}")" == "gateway.web.k8s.local" ]]'
check "listener terminates TLS with Secret web-tls" \
  bash -c '[[ "$(g "{.spec.listeners[?(@.protocol==\"HTTPS\")].tls.certificateRefs[0].name}")" == "web-tls" ]]'
check "HTTPRoute web-route exists in web-app" kubectl -n web-app get httproute web-route
check "HTTPRoute is attached to web-gateway" bash -c 'r "{.spec.parentRefs[*].name}" | grep -qw web-gateway'
check "HTTPRoute hostname gateway.web.k8s.local" bash -c 'r "{.spec.hostnames[*]}" | grep -qw gateway.web.k8s.local'
check "HTTPRoute forwards to web-service:80" \
  bash -c '[[ "$(r "{.spec.rules[0].backendRefs[0].name}")" == "web-service" && "$(r "{.spec.rules[0].backendRefs[0].port}")" == "80" ]]'
check "HTTPRoute matches path prefix / (like the Ingress)" \
  bash -c 'P=$(r "{.spec.rules[0].matches[*].path.value}"); [[ -z "$P" || "$P" == "/" ]]'
footer
