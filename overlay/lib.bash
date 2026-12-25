# shared helpers for the overlay validators (sourced)
TOTAL=0; PASS=0; FAIL=0
check() {
  local description="$1"; shift
  TOTAL=$((TOTAL + 1))
  if "$@" >/dev/null 2>&1; then echo "  PASS: $description"; PASS=$((PASS + 1))
  else echo "  FAIL: $description"; FAIL=$((FAIL + 1)); return 1; fi
}
header() { echo "======================================"; echo " Validating Question $1"; echo "======================================"; }
footer() {
  echo ""; echo "Results: $PASS/$TOTAL passed, $FAIL failed"
  [[ $FAIL -eq 0 ]] && echo "All checks passed!" || echo "Some checks failed."
  exit $FAIL
}
# seconds to wait in a check: the full time while everything passed, 3s once something failed
w() { echo $(( FAIL ? 3 : $1 )); }
# first worker node (node01 on Killercoda, node-01 on iximiuz)
first_worker() { kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o name | sort | sed -n 1p | cut -d/ -f2; }
node_ip() { kubectl get node "$1" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}'; }
SSH="ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10"
STATE_DIR=/root/.cka-prep
mkdir -p "$STATE_DIR"
export -f first_worker node_ip
