#!/usr/bin/env bash
# PRACTICE 6.3: turn pfSense into "site 2" so it can run next to OPNsense.
#  - defines lab-lan2 (192.168.2.0/24) and lab-dmz2 (parking)
#  - moves pfSense's LAN NIC lab-lan -> lab-lan2 and DMZ NIC lab-dmz -> lab-dmz2 (WAN stays on default)
#  - clones client1 into client2 and puts client2 on lab-lan2
# pfSense and client1 must be shut off. Undo: lab/undo-site2.sh
set -euo pipefail
V="virsh -c qemu:///system"
cd "$(dirname "$0")"

# virsh prints a blank line on stdout when the VM does not exist, so check with dominfo first
state() { $V dominfo "$1" &>/dev/null || { echo missing; return; }; $V domstate "$1" | head -1; }
for vm in pfsense client1; do
  [[ $(state $vm) == "shut off" ]] || { echo "Shut down $vm first: $V shutdown $vm"; exit 1; }
done

for n in lab-lan2 lab-dmz2; do
  if ! $V net-info $n &>/dev/null; then
    $V net-define networks/$n.xml
    $V net-autostart $n
  fi
  [[ $($V net-info $n | awk '/^Active/{print $2}') == yes ]] || $V net-start $n
done

# Move pfSense NICs by MAC (WAN 52:54:00:df:85:78 stays on default)
virt-xml --connect qemu:///system pfsense --edit mac=52:54:00:9f:92:b1 --network network=lab-lan2
virt-xml --connect qemu:///system pfsense --edit mac=52:54:00:f1:64:67 --network network=lab-dmz2

# client2 = clone of client1 (new MAC, new disk), on lab-lan2
if [[ $(state client2) == missing ]]; then
  virt-clone --connect qemu:///system --original client1 --name client2 --auto-clone
  virt-xml --connect qemu:///system client2 --edit --network network=lab-lan2
fi

$V domiflist pfsense
$V domiflist client2
echo "Done. Next: start client1, pfsense, client2; on the pfSense console set LAN to 192.168.2.1/24 (option 2)."
