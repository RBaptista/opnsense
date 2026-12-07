# OPNsense Practice Scenarios

Hands-on drills, from building the lab to VPNs, API automation and break-fix. **Read `INTRO.md` first**, especially §5 "What's different". The lab topology is in `NOTES.md` → "Lab topology".

**How to use this file**
- Do them roughly in order. Each level assumes the previous ones.
- Scenarios marked **(pfSense ✓)** repeat something you already did in `../pfsense`. Do them quickly: the point is finding *where* it lives in OPNsense and what's different.
- **Try first, then open the hints.** Hints are folded (`<details>`), so struggle a bit before peeking.
- Every scenario has a **Done when** check. If you can't prove it works from a client, it isn't done.
- Tick the boxes as you go. After each one, add what you learned to `NOTES.md`.

**Habits to build in every scenario**
- **Back up before you break things:** **System > Configuration > Backups** → download into `configs/` (e.g. `config-before-nat.xml`), and/or `virsh snapshot-create-as opnsense <name>`.
- **Read the logs before guessing:** **Firewall > Log Files > Live View**. Reproduce the problem and look for the red (blocked) line.
- **Think in packets:** for every test, say *which interface the packet enters OPNsense on*. Rules on that interface decide its fate.
- **Test from a client, not the GUI.** `ping`, `curl`, `nc -zv host port`, `nslookup`, `traceroute`. Use `1.1.1.1` for internet tests (8.8.8.8 is blocked on the work network).

---

## Level 0: Build the lab

> **What you're learning:** the virtual networks and client VMs from the pfSense lab are reused as-is. You only add a new firewall VM, and run it *instead of* pfSense (both want to be 192.168.1.1 on the LAN).

### [x] 0.1 Park pfSense
Shut down the pfSense VM and take note of what the clients lose.

**Done when:** `virsh -c qemu:///system list --all` shows `pfsense` as **shut off**, and `ping -c2 192.168.1.1` from `client1` fails.

### [x] 0.2 Download OPNsense
From <https://opnsense.org/download/>: architecture **amd64**, image type **dvd** (an ISO), any mirror. No account needed. Check the SHA-256 checksum, decompress it, move it to `/var/lib/libvirt/images/`.

**Done when:** `ls /var/lib/libvirt/images/OPNsense-*-dvd-amd64.iso` shows the ISO and its checksum matched.

<details><summary>Hint</summary>

```
cd ~/Downloads
sha256sum OPNsense-*-dvd-amd64.iso.bz2     # compare with the checksum file on the mirror
bunzip2 OPNsense-*-dvd-amd64.iso.bz2       # → .iso (it replaces the .bz2)
sudo mv OPNsense-*-dvd-amd64.iso /var/lib/libvirt/images/
```
</details>

### [x] 0.3 Install OPNsense
1. `bash lab/create-opnsense-vm.sh` and open the console in `virt-manager`.
2. While it boots, it offers **manual interface assignment**. Take it: WAN = `vtnet0`, LAN = `vtnet1`, leave OPT empty for now. (The automatic choice would make `vtnet0` the LAN, which is backwards for this lab.)
3. At the login prompt, log in as `installer` / `opnsense` and install to disk (ZFS is fine), set a root password, and let it reboot.
4. Eject the ISO.

**Done when:** after the reboot, the console shows WAN with a `192.168.122.x` address and LAN with `192.168.1.1`, and option 7 (ping) to `1.1.1.1` works.

<details><summary>Hint</summary>

The ISO boots a full **live** OPNsense: it works, but nothing is saved until you install with the `installer` user. Eject afterwards, or it boots the live system again (the same trap as `dmz1` in pfSense 2.2):
`virsh -c qemu:///system change-media opnsense sda --eject --config --live`. Check with `virsh domblklist opnsense`.
If you missed the manual assignment, use console option **1** after the install.
</details>

### [x] 0.4 First login from the host
Open `https://192.168.1.1` from the host browser and finish the setup wizard.

**Done when:** you changed the root password, set hostname `fw1` and domain `lab.internal`, set the timezone, and the dashboard loads.

<details><summary>Hint</summary>

Default webGUI login is `root` / `opnsense` (or the password you set in the installer). On the WAN page of the wizard, **untick "Block RFC1918 Private Networks"**: our WAN is itself on a private network (192.168.122.0/24), same as in the pfSense lab.
</details>

### [x] 0.5 Updates and the guest agent
1. Update to the latest minor release: **System > Firmware > Updates**.
2. Install the plugin `os-qemu-guest-agent` (**System > Firmware > Plugins**). It lets the host see the VM's IPs and shut it down cleanly.

**Done when:** `virsh -c qemu:///system domifaddr opnsense --source agent` lists OPNsense's IPs.

<details><summary>Hint</summary>

The VM needs a guest-agent channel. If `domifaddr` complains, add one with `virt-manager` (Add Hardware → Channel → `org.qemu.guest_agent.0`) while the VM is off, or `virt-xml opnsense --add-device --channel unix,target.type=virtio,target.name=org.qemu.guest_agent.0`. After installing the plugin, enable the service if needed (**Services > QEMU Guest Agent**).
</details>

### [x] 0.6 Clients back online (pfSense ✓)
Renew DHCP on `client1` (`udhcpc -i eth0`).

**Done when:** `client1` has a 192.168.1.x address handed out by **OPNsense** (find where OPNsense lists DHCP leases) and `ping -c3 google.com` works.

---

## Level 1: Find your way around

> **What you're learning:** where things live in OPNsense. Same roles as in pfSense (console menu for rescue, web UI, one `config.xml`), different places.

### [x] 1.1 Console menu
Read every option of the console menu. Compare with your pfSense notes.

**Done when:** you can say which option you'd use to (a) reset the webGUI after locking yourself out, (b) fix a wrong WAN/LAN assignment, (c) restore an older config, (d) get a shell.

### [x] 1.2 Translation drill
Find these in the web UI and write the menu paths into `NOTES.md` → "pfSense → OPNsense":
the firewall rules for LAN, aliases, port forwards, outbound NAT, DHCP leases, the firewall log, the state table, packet capture, ping/traceroute, config backup, config history, plugins.

**Done when:** all of them are in the table. Bonus: use the **search box** in the menu to find one.

### [x] 1.3 config.xml and history
1. Shell: `less /conf/config.xml`. Find your hostname, the LAN interface and the LAN rules.
2. Change one harmless setting in the GUI (e.g. the dashboard theme or a description).
3. **System > Configuration > History**: diff the two newest versions.

**Done when:** you can show the change in the diff and say where OPNsense keeps old versions on disk (`/conf/backup/`).

### [x] 1.4 The default rules
Read **Firewall > Rules > LAN** and **WAN**, then `pfctl -sr | less` in the shell.

**Done when:** you can explain: the anti-lockout rule, why WAN has no pass rules, the "Block private networks" / "Block bogons" rules on WAN, and what the extra automatic rules in `pfctl -sr` are for (DHCP, IPv6, …).

---

## Level 2: Interfaces and DHCP (pfSense ✓)

> **What you're learning:** the same as pfSense Level 2, in OPNsense. The big difference: recent OPNsense uses **Dnsmasq** for DHCP by default instead of ISC DHCP, so the menus and the "static mapping" look different.

### [x] 2.1 Static DHCP for client1
Find which DHCP server is enabled. Give `client1` (MAC `52:54:00:33:52:7b`) the fixed address `192.168.1.10`, outside the dynamic range.

**Done when:** after `udhcpc -i eth0`, `client1` has 192.168.1.10, and the OPNsense lease list shows it.

<details><summary>Hint</summary>

With Dnsmasq: **Services > Dnsmasq DNS & DHCP** → the **Hosts** tab, add a host with the MAC (hardware address) and IP. Check the **DHCP ranges** tab for the pool. Don't forget **Apply**.
</details>

### [x] 2.2 Bring up the DMZ
1. **Interfaces > Assignments**: add `vtnet2`, enable it, rename it `DMZ`, static IPv4 `172.16.10.1/24`.
2. Add a DHCP range for DMZ (`172.16.10.100–199`).
3. Boot `dmz1` and renew DHCP.

**Done when:** `dmz1` gets a 172.16.10.x address, `ping 172.16.10.1` from `dmz1` fails, and you can explain why. Then add the narrowest rule that makes the ping work.

<details><summary>Hint</summary>

Same as pfSense: a new interface has no pass rules. Watch it happen in **Firewall > Log Files > Live View** (filter on the DMZ interface) while `dmz1` pings.
</details>

---

## Level 3: Firewall rules

> **What you're learning:** the main job of a firewall. A rule says "traffic from *source* to *destination* on *port* → pass or block". Rules are checked on the interface where traffic **enters**, top to bottom, and the first match wins, like route matching in Express/Flask. Replies are allowed automatically (stateful). OPNsense adds two twists: the **Quick** flag and **floating rules / interface groups**, which are checked before interface rules.

### [x] 3.1 First match wins
On LAN, add a rule **below** the default "allow LAN to any" that blocks `client1` from pinging `1.1.1.1`. Test. Then move it above. Test again.

**Done when:** you can explain why the first placement did nothing.

### [x] 3.2 Block vs Reject
Make a rule that blocks `client1` from `tcp/443` to anywhere. Try `curl -m5 https://example.com` with action **Block**, then **Reject**.

**Done when:** you can describe the difference you felt (silent timeout vs an instant refusal), and say which you'd use on WAN and which on LAN, and why.

### [x] 3.3 The Quick flag (OPNsense only)
Put your block rule from 3.1 back **below** the allow rule, and untick **Quick** on *both* rules… then only on the block rule. Test each time.

**Done when:** you can explain "first match wins" vs "last match wins", and why almost every rule should stay Quick.

<details><summary>Hint</summary>

`pf` normally uses the *last* matching rule. A `quick` rule stops evaluation immediately. pfSense makes every rule quick; OPNsense lets you choose. A non-quick rule only "wins" if no later rule matches.
</details>

### [x] 3.4 Aliases
Create aliases: `WEB_PORTS` (80, 443), `DNS_SERVERS` (1.1.1.1, 8.8.4.4), `ADMIN_HOSTS` (192.168.1.10, 192.168.1.250). Rewrite your rules to use them.

**Done when:** changing one alias changes the behaviour of every rule that uses it, with no rule edits. Bonus: look at the alias contents with `pfctl -t ADMIN_HOSTS -T show`.

### [x] 3.5 Lock down the DMZ ⭐
Classic DMZ policy, on the **DMZ** interface:
- `dmz1` may reach the internet on `WEB_PORTS` and DNS (to OPNsense) only.
- `dmz1` may **not** reach anything on LAN, nor the OPNsense webGUI.
- LAN **may** reach `dmz1` on port 80.

**Done when:** from `dmz1`, `apk update` works but `nc -zv 192.168.1.10 22` and `curl -k https://172.16.10.1` fail, while `curl http://<dmz1-ip>` from `client1` works.

<details><summary>Hint</summary>

Built-in names: `LAN net`, `This Firewall`. Order on the DMZ tab: pass DNS to `DMZ address`, block DMZ → `LAN net`, block DMZ → `This Firewall`, pass DMZ → any on `WEB_PORTS`. The LAN → DMZ part goes on the **LAN** tab. Why? Web server on `dmz1`: `apk add busybox-extras && busybox-extras httpd -f -p 80 -h /tmp` (newer Alpine: `busybox-extras` is its own binary; plain `busybox httpd` gives "applet not found").
</details>

### [x] 3.6 Floating rules and interface groups
1. Create a floating rule that blocks everyone (any interface) from reaching `1.1.1.1` on port 53. Test from `client1` and `dmz1`.
2. Create an interface group `INTERNAL` (LAN + DMZ) with one rule. Where does it appear?

**Done when:** you can state the evaluation order: **floating → interface groups → interface**, and say when you'd use each.

### [x] 3.7 States
While `client1` runs `ping 1.1.1.1`, find its state (**Firewall > Diagnostics > States**). Then add a block rule for that traffic. Does the running ping stop?

**Done when:** you can explain why an existing state survives a new block rule, and how to kill it.

### [x] 3.8 Logging and the live view
Enable logging on one block rule and one pass rule. Watch **Firewall > Log Files > Live View** while testing. Filter by source IP.

**Done when:** you can click a log line and tell which rule produced it.

---

## Level 4: NAT

> **What you're learning:** address translation. Your LAN uses private IPs that the internet can't route, so OPNsense swaps them for its WAN IP on the way out (**outbound NAT**, like an AWS NAT Gateway). To let the outside reach an internal server you publish a port (**port forward**, like `docker run -p 8080:80`).

### [x] 4.1 Outbound NAT (Source NAT)
Look at **Firewall > NAT > Source NAT** (pfSense/older OPNsense: "Outbound") in Automatic mode. Switch to Hybrid and read the automatic rules. On the host, run `sudo tcpdump -ni virbr0 icmp` while `client1` pings `1.1.1.1`.

**Done when:** you can show that the packets on `virbr0` come from OPNsense's WAN IP, not from 192.168.1.10.

### [x] 4.2 Port forward to the DMZ ⭐
Publish `dmz1`'s web server on the WAN, port 8080 → `dmz1:80`.

**Done when:** `curl http://<opnsense-wan-ip>:8080` from the **host** shows dmz1's page, and you can explain why OPNsense created (or asked you to create) a WAN rule too.

<details><summary>Hint</summary>

**Firewall > NAT > Destination NAT** (pfSense/older OPNsense: "Port Forward"). The host is 192.168.122.1, a private address, so "Block private networks" on WAN must be off. The NAT rule rewrites the destination; the filter rule then decides whether the rewritten packet may pass.
</details>

### [x] 4.3 NAT reflection
From `client1`, `curl http://<opnsense-wan-ip>:8080`. Does it work? Make it work.

**Done when:** you can explain why LAN → WAN-IP → DMZ is a special case, and the two ways to solve it (reflection vs split DNS).

---

## Level 5: DNS

> **What you're learning:** OPNsense is the DNS server for its clients, so it can answer for internal names (`www.lab.internal`) that the internet doesn't know ("split DNS", like Route 53 private zones), block ad/malware domains, and stop clients from bypassing it.

### [x] 5.1 Unbound basics
Read **Services > Unbound DNS > General**, then **Services > Unbound DNS > Query Forwarding** (and **DNS over TLS**, if your version has it): forwarding is set there, not on General. Is it resolving (asking root servers itself) or forwarding? Check from `client1` with `nslookup google.com` (which server answered?).

**Done when:** you can explain resolver vs forwarder and why a company network might force forwarding (hint: your work network).

### [x] 5.2 Host overrides
Make `www.lab.internal` resolve to `dmz1`'s IP.

**Done when:** `nslookup www.lab.internal` from `client1` returns dmz1's IP and `curl http://www.lab.internal` shows its page.

### [x] 5.3 DNS blocklists
Enable one blocklist in **Services > Unbound DNS > Blocklist**.

**Done when:** a known ad domain resolves to `0.0.0.0` (or fails) on `client1`, and normal sites still work.

### [x] 5.4 Force clients to use OPNsense DNS
On `client1`, set `nameserver 1.1.1.1` in `/etc/resolv.conf`. Make OPNsense **redirect** any DNS query to an outside server back to itself.

**Done when:** `nslookup www.lab.internal 1.1.1.1` from `client1` answers with dmz1's IP.

---

## Level 6: VPN

> **What you're learning:** a VPN is an encrypted tunnel that puts a remote machine "inside" your network, like `kubectl port-forward` or an AWS Client VPN, but for a whole network. **WireGuard** is built into OPNsense.

### [x] 6.1 WireGuard remote access ⭐
Let the **host** connect to the LAN through WireGuard over the WAN.

**Done when:** with the tunnel up on the host (`wg-quick up`), you can reach `192.168.1.10` **through the tunnel**, and `wg show` shows a recent handshake. Save the host config in `vpn/` (no private keys in notes!).

<details><summary>Hint</summary>

**VPN > WireGuard**: an *Instance* (the server side: keys, listen port, tunnel address) and a *Peer* (the host). Then a **WAN** rule for UDP 51820, and a rule on the **WireGuard** interface tab allowing the tunnel to reach LAN.
</details>

### [x] 6.2 OpenVPN
Set up OpenVPN remote access with local user auth. Export a client config (**VPN > OpenVPN > Client Export**) and connect from the host.

**Done when:** you're connected and can explain the CA → server cert → user cert chain (**System > Trust**).

### [x] 6.3 Site-to-site ⭐⭐
Bring pfSense back as a **second site**: give it its own LAN (`lab-lan2`, 192.168.2.0/24, plus a client), and connect OPNsense and pfSense over their WANs with WireGuard or IPsec.

**Done when:** `client1` can ping the client behind pfSense, and neither side NATs that traffic. (Bonus: you've now configured the same tunnel in both products.)

---

## Level 7: Automation and the API (DevOps) ⭐

> **What you're learning:** managing the firewall as code. OPNsense has a REST API for most of its MVC pages, the same idea as the Kubernetes API: anything you click can be scripted, versioned and reviewed. This is the part most relevant to a DevOps job.

### [x] 7.1 First API call
Create an API key for a dedicated user (**System > Access > Users**). Call the API from the host.

**Done when:** `curl -sk -u "$KEY:$SECRET" https://192.168.1.1/api/core/firmware/status` returns JSON. Keys live in `automation/.env`, never in notes.

### [x] 7.2 Manage an alias from a script
Write `automation/alias.sh` that adds and removes an IP in `ADMIN_HOSTS` through the API, and applies the change.

**Done when:** running the script changes the alias in the GUI and in `pfctl -t ADMIN_HOSTS -T show`, without clicking anything.

<details><summary>Hint</summary>

Look at the browser's DevTools → Network tab while you edit an alias in the GUI. The GUI calls the same API (`/api/firewall/alias/...`). Changes need a `reconfigure` call, the API's version of **Apply**.
</details>

### [ ] 7.3 Config backups to git
Install `os-git-backup` and push config backups to a local bare repo (or a private remote).

**Done when:** each config change creates a commit, and `git log -p` shows the diff.

### [ ] 7.4 Infrastructure as code (optional) ⭐⭐
Manage a few rules or aliases with Ansible (the `ansibleguy.opnsense` collection) or Terraform (the `browningluke/opnsense` provider).

**Done when:** you can rebuild those objects from scratch by running one command.

---

## Level 8: Beyond the basics

> **What you're learning:** features real networks use daily. **VLANs** split one cable into isolated networks. **Shaping** caps or shares bandwidth. **IDS/IPS** inspects traffic for attacks. **HA/CARP** gives you two firewalls that fail over.

### [ ] 8.1 VLANs
Create VLAN 20 on the LAN NIC (**Interfaces > Other Types > VLAN**), assign it as `GUEST` (192.168.20.1/24) with DHCP. On `client1`: `ip link add link eth0 name eth0.20 type vlan id 20`.

**Done when:** `client1` gets a 192.168.20.x address on `eth0.20`, and guests reach the internet but not LAN.

### [ ] 8.2 Traffic shaping
Create a 5 Mbit/s pipe in **Firewall > Shaper** and apply it to the GUEST network.

**Done when:** a download on the guest VLAN tops out around 5 Mbit/s, and goes back to full speed when you remove it.

### [ ] 8.3 Intrusion detection
Enable **Services > Intrusion Detection** (Suricata) on WAN in IDS mode with one ruleset.

**Done when:** you can trigger and find an alert (e.g. `curl http://testmynids.org/uid/index.html` from `client1`), and explain IDS vs IPS.

### [ ] 8.4 High availability (optional, heavy) ⭐⭐
Two OPNsense VMs with CARP virtual IPs, pfsync and config sync (**System > High Availability**).

**Done when:** you shut down the primary and `client1` keeps browsing via the backup.

---

## 🔧 Break-and-fix drills

> **What you're learning:** troubleshooting. Follow the packet: did it reach OPNsense? On which interface? Which rule matched? Was it NATed? Did the reply come back?

Ask Claude to break the lab for you (without telling you how), or break it yourself and come back to it later. Back up first. For each one, write **symptom → cause → fix** into `NOTES.md` → Troubleshooting.

- [ ] **A.** `client1` gets no IP address.
- [ ] **B.** `client1` has an IP but can't resolve names, though `ping 1.1.1.1` works.
- [ ] **C.** The port forward exists, but the host still can't reach the web server.
- [ ] **D.** The DMZ can suddenly reach the LAN.
- [ ] **E.** You're locked out of the webGUI from the LAN. (Recover using only the console.)
- [ ] **F.** A rule looks right but never matches (hint: Quick, floating, or order).
- [ ] **G.** An API script returns 200 but nothing changes.

<details><summary>Tools to reach for</summary>

**Firewall > Log Files > Live View**, **Interfaces > Diagnostics > Packet Capture**, **Firewall > Diagnostics > States**, **Interfaces > Diagnostics > Ping / Trace Route / DNS Lookup**. In the shell: `pfctl -sr` (loaded rules), `pfctl -ss` (states), `tcpdump -ni vtnet1`, `configctl filter reload`, `pfctl -d` (disable the firewall entirely, emergency only; `pfctl -e` to re-enable).
</details>

---

## 🏁 Capstone: a small office

From factory defaults (console option 4), rebuild a network that has:
- LAN (staff), GUEST VLAN (internet only, rate-limited), DMZ (web server published on WAN :80).
- Static DHCP for important hosts, aliases everywhere, all block rules logged.
- Split DNS for the web server, DNS forced through OPNsense, a blocklist on.
- WireGuard remote access for an admin, who can reach LAN and the webGUI; nobody else can reach the webGUI.
- At least the aliases created by script through the API.
- A config backup in `configs/config-capstone.xml`.

**Done when:** you can draw the whole thing on paper and predict, for any (source, destination, port), whether it passes and which rule decides it, then prove it.

---

## Topics to read about afterwards

- IPv6 (DHCPv6, SLAAC, prefix delegation)
- Multi-WAN: gateway groups, failover and load balancing
- IPsec in depth (IKEv2, phase 1/2)
- Captive portal
- Reverse proxy plugins (`os-haproxy`, `os-caddy`) for TLS offload
- Zenarmor (application-aware filtering plugin)
- OPNsense docs: <https://docs.opnsense.org/>
