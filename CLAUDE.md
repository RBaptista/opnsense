# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Purpose

This is a personal OPNsense learning workspace, not an application codebase. The user is learning OPNsense (firewall, routing, NAT, DHCP, DNS, VPN, API automation) hands-on, step by step, in a virtual lab. **OPNsense is what they'll use going forward** (it replaced pfSense as the target on 2026-11-16).

They already started pfSense in `../pfsense` (Levels 0–2 done, stopped at 3.1). OPNsense is a fork of pfSense, so most concepts carry over. **When a concept was already learned in pfSense, say so and focus on what's different in OPNsense** (menu paths, names, defaults). `../pfsense/NOTES.md` has their pfSense notes; link to it instead of re-teaching.

## Who the user is

A full-stack developer (mostly backend) moving into DevOps. Networking and infrastructure are new to them. **Before teaching a new concept or level, explain what it is, what problem it solves and why it matters.** Use backend/web analogies (HTTP, reverse proxies, Docker, k8s) and cloud equivalents (AWS VPC, Security Groups, NAT Gateway). Don't assume networking basics are known. `INTRO.md` is the overall intro; extend it when a new big topic comes up.

## Notes file: keep it updated

`NOTES.md` is the user's running study notes. **Whenever a session teaches or uses something worth remembering, add it to `NOTES.md` before finishing.** This covers new menus and settings, concepts, commands, errors and how they were fixed, and gotchas.

- Add to the matching section, or create a new one. Don't duplicate entries that already exist.
- Keep entries short: the setting, menu path or command, one line on what it does or why it matters, and an example where it helps.
- Write GUI locations as menu paths, e.g. **Firewall > Rules > LAN**.
- Put troubleshooting entries in the "Troubleshooting" section as **symptom → cause → fix**.
- When something differs from pfSense, add it to the "pfSense → OPNsense" table.
- Add a dated line to the "Session log" at the bottom.
- Tick completed scenarios in `PRACTICE.md` (`[ ]` → `[x]`).

## Environment

- Host: CachyOS (Arch-based), shell is zsh. 20 cores, ~14 GB RAM, VT-x available.
- **The host is on a corporate (work) network.** `8.8.8.8` is blocked upstream; use `1.1.1.1` or `8.8.4.4` for tests. Never bridge lab DHCP/DNS onto the real work network: keep lab services on the isolated libvirt networks. Lab domain: `lab.internal`.
- Hypervisor: **KVM/QEMU + libvirt** (`virsh`, `virt-install`, `virt-manager`). Use the system connection: `qemu:///system`.
- Host firewalls already fixed for the pfSense lab (see `NOTES.md` → Troubleshooting): ufw rules for `virbr0`, and Docker's `FORWARD DROP` worked around with `DOCKER-USER` rules. If the WAN gets no IP or no internet, check these first.
- Lab topology (details in `NOTES.md` → "Lab topology"). **Shared with the pfSense lab**: same libvirt networks, same `client1` and `dmz1` VMs.
  - `default` libvirt NAT network (192.168.122.0/24) → OPNsense **WAN** (`vtnet0`), acting as the "internet".
  - `lab-lan` isolated network → OPNsense **LAN** (`vtnet1`, 192.168.1.1/24). The host has 192.168.1.250 on this bridge so it can open the webGUI.
  - `lab-dmz` isolated network → OPNsense **OPT1/DMZ** (`vtnet2`, 172.16.10.1/24). The host has no IP here.
  - Network definitions are in `../pfsense/lab/networks/*.xml` (already defined and autostarted).
- **Run only one firewall at a time.** pfSense and OPNsense both use 192.168.1.1 on `lab-lan` and would both serve DHCP there. `virsh shutdown pfsense` before `virsh start opnsense`, and the reverse.

## Conventions

- Put files you create in this directory, grouped by topic: libvirt scripts in `lab/`, OPNsense config backups (`config-*.xml`) in `configs/`, VPN client configs in `vpn/`, API/automation scripts in `automation/`.
- Back up before risky exercises: **System > Configuration > Backups** → download into `configs/`, and/or `virsh snapshot-create-as opnsense <name>`.
- Explain what each step does and *why* (which packet goes where, which rule matches). The goal is learning, not only getting the task done.
- Prefer having the user click through the webGUI themselves. Give the menu path and the values, then explain the result. Use the OPNsense shell (console option 8) for inspection (`pfctl`, `tcpdump`, `cat /conf/config.xml`, `configctl`).
- OPNsense menus move between releases. If unsure of a menu path on the user's version, say so and ask them to check, rather than inventing one.
- Don't commit ISOs or disk images (`*.iso`, `*.img`, `*.qcow2`) to this folder. Keep API keys and private keys out of notes.
