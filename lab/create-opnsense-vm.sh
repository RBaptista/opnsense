#!/usr/bin/env bash
# Creates the OPNsense lab VM and boots the installer ISO.
#
# Uses the SAME networks as the pfSense lab (../pfsense/lab/networks), so
# client1 and dmz1 work with either firewall. Run only one firewall at a time:
# both use 192.168.1.1 on lab-lan and both run DHCP there.
#
# NIC order matters: the 1st NIC becomes vtnet0, the 2nd vtnet1, the 3rd vtnet2.
#   vtnet0 -> default (libvirt NAT, the "internet")  = WAN
#   vtnet1 -> lab-lan (192.168.1.0/24)               = LAN
#   vtnet2 -> lab-dmz (172.16.10.0/24)               = OPT1/DMZ
# ⚠️ OPNsense's automatic assignment does the opposite (1st NIC = LAN), so
#    assign interfaces by hand during boot/install (see PRACTICE.md 0.3).
#
# Usage: ISO=/var/lib/libvirt/images/OPNsense-XX.X-dvd-amd64.iso bash lab/create-opnsense-vm.sh
set -euo pipefail

ISO=${ISO:-$(ls /var/lib/libvirt/images/OPNsense-*-dvd-amd64.iso 2>/dev/null | sort -V | tail -1 || true)}
[[ -f "$ISO" ]] || { echo "No OPNsense ISO found. Download it, bunzip2 it, and move it to /var/lib/libvirt/images/ (see PRACTICE.md 0.2)"; exit 1; }

if virsh -c qemu:///system domstate pfsense 2>/dev/null | grep -q running; then
  echo "pfSense is running. Shut it down first: virsh -c qemu:///system shutdown pfsense"
  exit 1
fi

virt-install \
  --connect qemu:///system \
  --name opnsense \
  --vcpus 2 \
  --memory 3072 \
  --osinfo freebsd14.0 \
  --cdrom "$ISO" \
  --disk size=20,format=qcow2,bus=virtio \
  --network network=default,model=virtio \
  --network network=lab-lan,model=virtio \
  --network network=lab-dmz,model=virtio \
  --graphics spice \
  --noautoconsole
