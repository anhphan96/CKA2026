#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "7: Service and Ingress"
s() { kubectl -n echo-sound get svc echo-service -o jsonpath="$1"; }
i() { kubectl -n echo-sound get ingress echo -o jsonpath="$1"; }
export -f s i
check "Service echo-service exists in echo-sound" kubectl -n echo-sound get svc echo-service
check "Service type NodePort, port 8080 -> targetPort 8080" \
  bash -c '[[ "$(s "{.spec.type}")" == "NodePort" && "$(s "{.spec.ports[0].port}")" == "8080" && "$(s "{.spec.ports[0].targetPort}")" == "8080" ]]'
check "Service selects the echo Pods (has endpoints)" \
  bash -c '[[ -n "$(kubectl -n echo-sound get endpointslice -l kubernetes.io/service-name=echo-service -o jsonpath="{.items[*].endpoints[*].addresses[*]}")" ]]'
check "Ingress echo exists in echo-sound" kubectl -n echo-sound get ingress echo
check "Ingress host example.org, path /echo" \
  bash -c '[[ "$(i "{.spec.rules[0].host}")" == "example.org" && "$(i "{.spec.rules[0].http.paths[0].path}")" == "/echo" ]]'
check "Ingress backend echo-service:8080" \
  bash -c '[[ "$(i "{.spec.rules[0].http.paths[0].backend.service.name}")" == "echo-service" && "$(i "{.spec.rules[0].http.paths[0].backend.service.port.number}")" == "8080" ]]'
check "curl NODEIP:NODEPORT/echo answers (waits up to 60s)" \
  timeout --foreground $(w 60) bash -c 'N=$(first_worker); IP=$(node_ip $N); P=$(s "{.spec.ports[0].nodePort}"); until curl -s -m 5 -o /dev/null -w "%{http_code}" "$IP:$P/echo" | grep -q 200; do sleep 3; done'
footer
