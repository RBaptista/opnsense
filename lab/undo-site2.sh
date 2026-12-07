#!/usr/bin/env bash
# Puts pfSense back on lab-lan / lab-dmz (its pre-6.3 wiring). pfSense must be shut off.
# Its LAN IP is whatever you set during 6.3; change it back on the console (option 2) if needed.
# client2, lab-lan2 and lab-dmz2 are left in place (remove by hand: virsh undefine client2 --remove-all-storage, net-destroy/net-undefine).
set -euo pipefail
[[ $(virsh -c qemu:///system domstate pfsense) == "shut off" ]] || { echo "Shut down pfsense first"; exit 1; }
virt-xml --connect qemu:///system pfsense --edit mac=52:54:00:9f:92:b1 --network network=lab-lan
virt-xml --connect qemu:///system pfsense --edit mac=52:54:00:f1:64:67 --network network=lab-dmz
virsh -c qemu:///system domiflist pfsense
