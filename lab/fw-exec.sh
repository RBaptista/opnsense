#!/usr/bin/env bash
# Run a shell command inside the OPNsense VM through the QEMU guest agent and print its output.
# Usage: lab/fw-exec.sh 'pfctl -sr | head'
# Needs: the guest-agent channel on the VM + os-qemu-guest-agent plugin (PRACTICE 0.5).
set -euo pipefail
VM=${VM:-opnsense}
C="virsh -c qemu:///system qemu-agent-command $VM"
cmd_json=$(python3 -c 'import json,sys; print(json.dumps({"execute":"guest-exec","arguments":{"path":"/bin/sh","arg":["-c",sys.argv[1]],"capture-output":True}}))' "$1")
pid=$($C "$cmd_json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["return"]["pid"])')
while :; do
  out=$($C "{\"execute\":\"guest-exec-status\",\"arguments\":{\"pid\":$pid}}")
  python3 -c 'import json,sys; sys.exit(0 if json.loads(sys.argv[1])["return"]["exited"] else 1)' "$out" && break
  sleep 0.5
done
python3 -c '
import json,sys,base64
r=json.loads(sys.argv[1])["return"]
for k in ("out-data","err-data"):
    if k in r: sys.stdout.write(base64.b64decode(r[k]).decode(errors="replace"))
sys.exit(r.get("exitcode",0))' "$out"
