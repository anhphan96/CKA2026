#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "16: NodePort Service"
s() { kubectl -n relative get svc nodeport-service -o jsonpath="$1"; }
export -f s
check "nodeport-deployment exposes containerPort 80 named http (TCP)" \
  bash -c '[[ "$(kubectl -n relative get deploy nodeport-deployment -o jsonpath="{.spec.template.spec.containers[0].ports[?(@.containerPort==80)].name}/{.spec.template.spec.containers[0].ports[?(@.containerPort==80)].protocol}")" =~ ^http/(TCP)?$ ]]'
check "Service nodeport-service is a NodePort Service" bash -c '[[ "$(s "{.spec.type}")" == "NodePort" ]]'
check "port 80 -> container port 80, nodePort 30080, TCP" \
  bash -c '[[ "$(s "{.spec.ports[0].port}")" == "80" && "$(s "{.spec.ports[0].targetPort}")" =~ ^(80|http)$ && "$(s "{.spec.ports[0].nodePort}")" == "30080" && "$(s "{.spec.ports[0].protocol}")" == "TCP" ]]'
check "Service selects the Pods (has endpoints)" \
  bash -c '[[ -n "$(kubectl -n relative get endpointslice -l kubernetes.io/service-name=nodeport-service -o jsonpath="{.items[*].endpoints[*].addresses[*]}")" ]]'
check "curl NODEIP:30080 answers (waits up to 60s)" \
  timeout --foreground $(w 60) bash -c 'IP=$(node_ip $(first_worker)); until curl -s -m 5 -o /dev/null -w "%{http_code}" "$IP:30080" | grep -q 200; do sleep 3; done'
footer
