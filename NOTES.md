# OPNsense Notes

> New to OPNsense? Start with **`INTRO.md`**: what OPNsense is, how it relates to pfSense, and what's different. My pfSense notes are in `../pfsense/NOTES.md`; most concepts there still apply.

## Lab topology

Same networks and clients as the pfSense lab. **Only one firewall runs at a time** (both use 192.168.1.1 on `lab-lan` and both serve DHCP there).

```
            internet (via host NAT)
                    │
     libvirt "default" NAT  192.168.122.0/24   (host = 192.168.122.1)
                    │
              vtnet0 = WAN  (DHCP from libvirt)
           ┌────────┴────────┐
           │    OPNsense     │   (pfSense VM parked: shut off)
           └──┬───────────┬──┘
 vtnet1 = LAN │           │ vtnet2 = OPT1 (DMZ)
 192.168.1.1/24           172.16.10.1/24
       │                        │
   lab-lan bridge           lab-dmz bridge
   ├─ host  192.168.1.250   └─ dmz1  (Alpine, 52:54:00:3f:47:38)
   └─ client1 (Alpine, 52:54:00:33:52:7b)
```

| VM | RAM | NICs (in order) | Role |
|---|---|---|---|
| `opnsense` | 3 GB | default, lab-lan, lab-dmz | The firewall/router (`lab/create-opnsense-vm.sh`) |
| `pfsense` | 2 GB | default, **lab-lan2**, **lab-dmz2** (since 6.3) | **Site 2** firewall: WAN `192.168.122.83` (DHCP), LAN `192.168.2.1/24`, DHCP `.100–.199`, webGUI `https://192.168.2.1`. DMZ NIC parked on `lab-dmz2` (still 172.16.10.1, no clash there) |
| `client2` | 512 MB | lab-lan2 | Site 2 workstation, clone of `client1` (MAC `52:54:00:ab:5e:33`, DHCP `192.168.2.101`) |
| `client1` | 512 MB | lab-lan | LAN workstation |
| `dmz1` | 512 MB | lab-dmz | Public-facing server |

- **Since 6.3 both firewalls can run together**: pfSense's NICs were moved to `lab-lan2` (192.168.2.0/24, host = `.250`) and `lab-dmz2` by `lab/setup-site2.sh` (undo: `lab/undo-site2.sh`). Both WANs on `default` = two sites on the same "internet".
- Switch firewalls (before 6.3 wiring): `virsh shutdown pfsense && virsh start opnsense` (or the reverse), then `udhcpc -i eth0` on the clients.
- **NIC order = interface names** (`vtnet0`, `vtnet1`, …). OPNsense's auto-assignment makes the 1st NIC LAN, the opposite of this lab, so assign by hand.

## pfSense → OPNsense

| What | pfSense | OPNsense |
|---|---|---|
| Default webGUI login | `admin` / `pfsense` | `root` / `opnsense` |
| Install from ISO | Installer runs directly | Live system; log in as `installer` / `opnsense` |
| Config file | `/cf/conf/config.xml` | `/conf/config.xml` |
| Config backup | **Diagnostics > Backup & Restore** | **System > Configuration > Backups** |
| Config history | **Diagnostics > Backup & Restore > Config History** | **System > Configuration > History** |
| Firewall log | **Status > System Logs > Firewall** | **Firewall > Log Files > Live View** |
| DNS server | **Services > DNS Resolver** | **Services > Unbound DNS** |
| Packages | **System > Package Manager** | **System > Firmware > Plugins** |
| Updates | **System > Update** | **System > Firmware > Updates** |
| Hostname / domain | **System > General Setup** | **System > Settings > General** |
| DHCP server | ISC DHCP (Kea optional), built in | Dnsmasq or Kea built in; ISC only via plugin `os-isc-dhcp` |
| Console: restore older config | option **15** (Restore recent configuration) | option **13** (Restore a backup) |
| LAN firewall rules | **Firewall > Rules > LAN** | **Firewall > Rules > LAN** (same) |
| Aliases | **Firewall > Aliases** | **Firewall > Aliases** (same) |
| Port forwards | **Firewall > NAT > Port Forward** | **Firewall > NAT > Destination NAT** |
| Outbound NAT | **Firewall > NAT > Outbound** | **Firewall > NAT > Source NAT** |
| DHCP leases | **Status > DHCP Leases** | **Services > Dnsmasq DNS & DHCP > Leases** (under the DHCP server in use) |
| State table | **Diagnostics > States** | **Firewall > Diagnostics > States** |
| Packet capture | **Diagnostics > Packet Capture** | **Interfaces > Diagnostics > Packet Capture** |
| Ping / traceroute | **Diagnostics > Ping / Traceroute** | **Interfaces > Diagnostics > Ping / Trace Route** |
| Find any page | (no menu search) | Search box, top right of the header: searches menu entries |
| WireGuard menu names | **VPN > WireGuard > Tunnels** + Peers + Settings (package, install from Package Manager) | **VPN > WireGuard > Instances** + Peers (built in) |
| WireGuard routes from Allowed IPs | **Not added** for an unassigned tunnel: assign `tun_wg0` as an interface, add a gateway (remote tunnel IP), add a static route | Added automatically (`route add … -interface wgN`), unless "Disable routes" is ticked |

**Pattern:** OPNsense has **no top-level Diagnostics menu**. Each diagnostic tool sits under the thing it diagnoses: firewall tools in **Firewall > Diagnostics** (states, pfTop, sessions), network tools in **Interfaces > Diagnostics** (ping, traceroute, packet capture, ARP, DNS lookup). Status pages also live with their service (e.g. DHCP leases under the DHCP server).

## Console menu

Differences from pfSense (full pfSense menu in `../pfsense/NOTES.md` → Console menu): **3** resets the *root* password (root = GUI admin), **5 = power off, 6 = reboot** (reversed vs pfSense), **11** reloads all services, **12** = update, **13** = restore a backup (pfSense 15). No PHP shell, no SSH toggle (SSH → **System > Settings > Administration**).

- **Option 13 shows a diff** between the current config and the chosen backup *before* restoring (pfSense 15 just restored). Like `git diff` before `git checkout`.
- Locked out of the webGUI, by cause:
  - forgotten password → **3**
  - bad config change (rule, interface) → **13**
  - wrong LAN IP, or HTTPS/cert broken → **2** (sets the IP and offers to revert the GUI to HTTP)
  - need in *now* without losing the config → **8** then `pfctl -d` (firewall off until the next rule reload; `pfctl -e` to turn it back on)
- WAN/LAN swapped → **1** (13 works too if a pre-swap history entry exists, but 1 is the direct fix). Shell → **8**.

## WebGUI basics

- **System > Settings > General**: Hostname (e.g. `opnsense`) + Domain (`lab.internal`) → FQDN `opnsense.lab.internal`. The domain is the default search domain handed to DHCP clients and the suffix Unbound uses to register DHCP hostnames. Same values the setup wizard asks for.

## Interfaces and DHCP

- **Services > Dnsmasq DNS & DHCP** (default DHCP server on 26.x). Tabs: General, Domains, Hosts, **DHCP ranges** (the pools), DHCP options, DHCP boot, DHCP tags. Buttons top right: start / restart / stop. **Apply** at the bottom actually applies saved changes.
- Default LAN pool: `192.168.1.100–199`. Keep reservations outside it (e.g. `.10`).
- The second LAN range `::1000–::2000` is DHCPv6: only the end (suffix) of the address; the front (prefix) comes from the LAN's IPv6 network. Unused in this lab (no IPv6 from the WAN).
- **Reservation = Hosts tab entry** with host, domain, IP and MAC. In pfSense it was a "static mapping" on the interface's ISC DHCP page. The same entry also gives the host a DNS name.
- Dnsmasq doesn't hand out the pool in order: the address is derived from a hash of the client's MAC, so the same client tends to get the same IP (dmz1 → `.120`, not `.100` like ISC in pfSense).
- Client keeps its old IP after adding a reservation → it asks for its previous lease again → `ip addr flush dev eth0 && udhcpc -i eth0` on the client.

## Firewall rules

- **New interface = no pass rules** → everything hits the default deny (seen with DMZ). Exception: once Dnsmasq serves an interface, OPNsense adds **automatic DHCP pass rules** (`bootpc → bootps`, DHCPv6) on it, so clients get a lease without a user rule.
- Narrow rule example (**Firewall > Rules > DMZ**): Pass, IPv4, ICMP echo request, source *DMZ net* → destination *DMZ address*. In pf: `pass in quick on vtnet2 inet proto icmp from (vtnet2:network) to (vtnet2) icmp-type echoreq keep state`. `(vtnet2)` = the interface's own IP, `(vtnet2:network)` = its subnet; parentheses mean "follow the interface if its address changes". GUI rules' labels are their **UUID** (with dashes); automatic rules get a hash.
- A port rule (TCP/UDP + port) never matches **ping**: ICMP is a separate protocol with no ports. "Ping works" doesn't mean a TCP/UDP block failed. Test the actual protocol: `curl` = TCP only; for DNS use `nslookup example.com 1.1.1.1` (UDP).
- **Quick flag** (OPNsense only; pfSense makes every rule quick). pf reads rules top to bottom:
  - a matching **quick** rule → decision made, stop reading (*first match wins*)
  - a matching **non-quick** rule → remembered, keep reading; a later match replaces it
  - end of list → the last remembered match wins (*last match wins*); none → default deny
  - Tested: both non-quick → the lower rule won; both quick → the upper rule won. Mixed: a non-quick rule only wins if **no later rule matches at all** (a later quick or non-quick match overrides it).
  - Keep rules Quick: the list then reads like code, top to bottom, and the first match is the answer. Non-quick means you must read the whole list (all tabs) to know the outcome.
- **Block vs Reject** (tested on `client1` → tcp/443): **Block** = `block drop`, nothing sent back → client retries until timeout (curl `-m5` waited 5 s). **Reject** = `block return`, OPNsense answers with TCP RST (UDP: ICMP port unreachable) → instant *Connection refused*.
  - **WAN → Block**: scanners can't tell "filtered" from "nothing there" (an RST proves the IP is alive); no replies to spoofed packets (you'd send RSTs to an innocent victim = backscatter); no outgoing traffic spent on floods. Wasting the attacker's time is a minor bonus.
  - **LAN → Reject**: apps fail fast instead of tying up threads/connection pools until timeout; clients with fallbacks (2nd DNS server, IPv4 after IPv6) switch at once; "refused" points straight at a port/firewall problem when debugging.
  - An RST doesn't say "forbidden": it looks the same as "no service on this port". The firewall log is where you see *why*.
- Rules are read **top to bottom, first match wins** (GUI rules are pf `quick` rules). Nothing matched → default deny.
- **Anti-lockout** (automatic, LAN only, above all user rules): *passes* LAN → the firewall's own LAN IP on the webGUI and SSH ports (80/443/22 by default, follows the ports you configure). A LAN rule can't lock you out of the GUI. Only the firewall itself is covered; LAN → anything else still follows your rules. Disable: **Firewall > Settings > Advanced** (pfSense: **System > Advanced > Admin Access**). Path from memory, verify.
- Automatic rules are hidden in the GUI by default (pfSense showed anti-lockout on LAN). The real loaded list: `pfctl -sr`, with labels: `pfctl -vvsr`.
- **Block private networks** was still ticked after the wizard (default on). Unticked on 2026-11-17 in **Interfaces > WAN**.
- Default LAN rules: allow LAN → any (IPv4) and IPv6. WAN has no pass rules = nothing can start a connection inward; replies come back through the **state table** (stateful, like an AWS Security Group).
- **How replies get in:** LAN rule passes `client1` → google.com, pf records a **state** (src, dst, ports). The reply arriving on WAN matches that state and is let in *before* rules are checked. "Block inbound" really means "block *new* inbound connections".
- **New rules don't affect existing states (3.7):** pf checks the state table *before* the rules, so a running connection keeps passing after you add a block rule. A busy state never expires: every packet resets its timeout (a ping refreshes it every second). → Kill the state: **Firewall > Diagnostics > States** (search, then delete), or shell `pfctl -ss | grep 1.1.1.1` then `pfctl -k 192.168.1.10 -k 1.1.1.1`. After that the next packet is checked against the rules: with Block, ping shows timeouts (traffic is still sent but dropped). Real life: after tightening rules in prod, kill the matching states or old connections keep working.
- **Logging (3.8):** off by default per rule; tick **Log** in the rule. View in **Firewall > Log Files > Live View** (filter by src IP). Click a line → details: `src`/`dst:dstport`, `interface` + `dir` (which tab's rules applied), `rid` = rule UUID (click → opens the rule; same as `label` in `pfctl -sr`), `rulenr` = position in the loaded ruleset (changes when rules move). `length 60, datalen 0` on TCP = a bare SYN.
  - **Pass logs once per connection** (only the first packet hits the rules and creates a state; the rest match the state). **Block/Reject log every packet** (no state, every retry is checked again: a blocked ping = one line per second). Tested: pass-logged ping → 1 line; blocked ping from `dmz1` → a line every second.
  - Log blocks and the passes you're investigating; logging every pass on a busy rule = a line per new connection (disk, CPU, noise).
- **Block private networks** (**Interfaces > WAN**): blocks packets arriving on WAN with an RFC1918 source (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, the ranges you'd use for a VPC CIDR). They can't come from the real internet, so on a real WAN they're spoofed. **Unticked in this lab** because our "internet" *is* private (192.168.122.0/24): the host (192.168.122.1) testing port forwards would be blocked. Same in real life behind an ISP router (double NAT).
- **Block bogons**: blocks sources that should never appear on the internet at all: reserved/unallocated ranges like `0.0.0.0/8`, `127.0.0.0/8`, `240.0.0.0/4`. Usually spoofed or misconfigured traffic. List is updated automatically.
- **Evaluation order (3.6):** automatic → **floating** → **group** → **interface** (the **Firewall > Rules** "All rules" view lists them in this order). With quick, the first match wins along that path, so a broad rule high up overrides everything below it.
  - **Floating**: one rule for any/all interfaces. Use it for global policy (e.g. block DNS to `1.1.1.1` everywhere: TCP/UDP, port 53, Version IPv4). Has extra fields: Interface list, Direction, Quick optional.
  - **Group** (create the group under **Firewall > Groups**, e.g. `INTERNAL` = LAN + DMZ): one rule shared by several interfaces, so you don't copy it to each tab. Like a Security Group attached to several instances.
  - **Interface**: specific per-zone policy (e.g. the 3.5 DMZ lockdown).
  - Gotcha: a pass-all on a group/floating rule runs **before** the interface rules and bypasses them (an `INTERNAL` any → any pass undoes the DMZ lockdown). Unticking Quick doesn't make it safe: a non-quick pass still wins for any packet no later rule matches, so it becomes an "allow everything else" fallback.

## Aliases

## NAT

**Firewall > NAT** sub-pages on 26.7 are named after *which address gets rewritten*, not the use case as in pfSense:
- **Destination NAT** (pfSense "Port Forward"): rewrites the *destination* of incoming packets. WAN:8080 → 172.16.10.10:80. Like a load balancer / k8s NodePort in front of a pod.
- **Source NAT** (pfSense "Outbound"): rewrites the *source* of outgoing packets to the WAN IP so replies come back. Like an AWS NAT Gateway.
- **One-to-One NAT**: maps a whole public IP to one internal IP, both directions. Like an AWS Elastic IP on an instance.
- **NPTv6**: IPv6 prefix translation (swaps the network part of IPv6 addresses). Rarely needed: IPv6 normally works without NAT.
- **Seeing Source NAT work**: on the host, `sudo tcpdump -ni virbr0 icmp` while `client1` pings 1.1.1.1 → `IP 192.168.122.112 > 1.1.1.1` (the WAN IP, check **Interfaces > Overview**), never 192.168.1.10. The reply comes back to .112 and OPNsense uses the **state table** to rewrite it back to 192.168.1.10 (same state entry as the firewall rule).
- **Double NAT in this lab**: after virbr0, the host's libvirt NAT rewrites 192.168.122.112 → the host's own work-network IP. Two NAT layers, like a home router behind an ISP router (CGNAT).
- **Reading a Source NAT rule** as a sentence: "packets leaving **Interface** (wan), from **Source** (LAN/DMZ net), to **Destination**:**Port**, get their source rewritten to **Translate Source** (`Interface address` = current WAN IP, follows DHCP)". Translated port `*` = random source port (PAT), which is how many clients share one IP. First match wins.
- **Default automatic rules**: one for UDP 500 (ISAKMP/IKE, the IPsec VPN handshake; keeps source port 500 for picky VPN peers) and a catch-all. Both cover LAN, DMZ and loopback (127.0.0.0/8, for services on the firewall itself). Add a new interface/subnet → it appears here automatically.
- **Port forward = Destination NAT + a WAN pass rule.** Example (4.2): Interface WAN, TCP, source any, **Destination** = WAN address port **8080** (what the outside types) → **Redirect target** = `172.16.10.120` port **80** (where it really goes). Like `docker run -p 8080:80`.
  - Match fields (Interface/Source/Destination) describe the packet **as it arrives**, before the rewrite. Destination NAT matches the interface the packet comes **in** on (Source NAT: the one it goes **out** on).
  - **NAT runs before filtering**, so the WAN rule must allow the *rewritten* destination (`172.16.10.120:80`), not WAN:8080. **Options > Filter rule association** creates/keeps that rule in sync.
  - Without the WAN rule, curl times out (default deny drops silently). Log line: `vtnet0, block, in, 192.168.122.1 → 172.16.10.120:80, S`.
  - The reply needs no rule: it matches the state and is rewritten back to WAN:8080. pf adds `reply-to (vtnet0 192.168.122.1)` to WAN pass rules so replies leave by the same WAN they came in on.
  - Check what pf actually loaded: `pfctl -sn | grep rdr` → `rdr on vtnet0 ... to (vtnet0) port = http-alt -> 172.16.10.120 port 80`.
- **Inside client → WAN IP:port (4.3)** fails by default: the `rdr` only exists on WAN (`rdr on vtnet0`), but `client1`'s packet comes in on LAN. Two fixes:
  - **NAT reflection (hairpin)**: **Firewall > Settings > Advanced > Reflection for destination NAT** → pf copies the rdr onto every interface (`rdr on vtnet1/vtnet2/lo0 ... -> 172.16.10.120 port 80`). The other two boxes: *Reflection for 1:1* (only for One-to-One rules) and *Automatic source NAT for Reflection* (only needed when client and server share a subnet, otherwise the server replies directly and the client drops the reply).
  - **Split DNS**: internal DNS answers the name with the server's private IP (Unbound host override `www.lab.internal → 172.16.10.120`), public DNS with the WAN IP. Inside clients go straight LAN → DMZ, port 80, no NAT. Usually preferred: shorter path, server sees the real client IP, no NAT tricks. Done in PRACTICE 5.2.
- **Modes** (**Firewall > NAT > Source NAT**): Automatic (OPNsense makes one rule per internal subnet), Hybrid (automatic + your own rules on top), Manual (only your rules; new subnets get no internet until you add one), Disabled.

## DNS (Unbound)

- DNS = **UDP 53** for normal queries, **TCP 53** only for big answers and zone transfers. A firewall rule for DNS needs **TCP/UDP**: a TCP-only block leaves normal lookups working. Test a specific server: `nslookup example.com 1.1.1.1`.
- DNS also runs as **DoT** (TCP 853, blockable by port) and **DoH** (TCP 443, looks like normal HTTPS, so it can't be blocked by port; block known DoH server IPs with an alias instead).
- **Resolver vs forwarder** (same idea as pfSense, see `../pfsense/NOTES.md`): **resolving** = Unbound asks the authoritative servers itself (root → `.com` → `google.com`'s nameservers), caching each step. **Forwarding** = Unbound sends the question to one upstream (1.1.1.1, ISP, company DNS), which does the walk and returns the final answer. Clients see no difference: they always ask 192.168.1.1.
- OPNsense default = **resolving**. Forwarding is set in **Services > Unbound DNS > Query Forwarding** (and **DNS over TLS**), not on General. Empty list + **Use System Nameservers** unticked = resolving. If that box is ticked, Unbound forwards to the WAN's DHCP DNS (here libvirt's 192.168.122.1) even with an empty list.
- **Why companies force forwarding**: control + logging of every lookup, central malware/phishing filtering, internal names (AD, `intranet.corp`) only the company DNS knows, and outbound port 53 is often blocked except to the company DNS, so resolving can't work at all (8.8.8.8 blocked on the work network is a small version of this).
- **Host override** (**Services > Unbound DNS > Overrides > Hosts**): a manual record Unbound answers itself (split DNS; like a Route 53 private zone record). Full name = **Host** + `.` + **Domain**: `www` + `lab.internal` → `www.lab.internal` (Host `dmz1` + Domain `www.lab.internal` gives `dmz1.www.lab.internal`). **Aliases** = extra names for the same IP. **Add PTR record** = reverse lookup (IP → name), so logs/`nslookup 172.16.10.120` show the name. Save, then **Apply**.
- `NXDOMAIN` = "name does not exist" (a definite no, not a timeout). Shown twice by `nslookup` because it asks A and AAAA. An override's answer has **no "Non-authoritative"** line: OPNsense owns `lab.internal`, so it is the authority.
- **Blocklists** (**Services > Unbound DNS > Blocklist**): each row = a policy. **Type of DNSBL** = pick ready-made lists (e.g. Steven Black, AdGuard); **URLs of Blocklists** = your own list URLs; **Blocklist/Wildcard Domains** = domains you block by hand (not the answer IP!); **Allowlist Domains** = never block (false positives); **Source Net(s)** = only these clients (empty = all). Apply → OPNsense downloads the lists over WAN. Blocked names answer **`0.0.0.0`** by default (or NXDOMAIN, set in the edit form). Built in; pfSense needed pfBlockerNG.
- Check it: **Tester** tab, or `nslookup ad.doubleclick.net` → `0.0.0.0`, `nslookup google.com` → real IPs. Shell: `/var/log/resolver/latest.log` shows `blocklist: <url> (block: N ...)`; loaded data in `/var/unbound/data/dnsbl.json`. Prefer small lists on a small VM.
- ⚠️ Test blocking with `nslookup`, **not `ping`**: on Linux `0.0.0.0` means "this host", so `ping <blocked domain>` pings yourself and replies, which looks like nothing was blocked.
- **Force clients to use OPNsense DNS** = a **Destination NAT** rule on LAN (+ DMZ): Interface LAN, Version **IPv4**, Protocol **TCP/UDP**, Source any/LAN net, Destination `1.1.1.1` (real world: any, with *Invert* on *This Firewall*), Destination port **53** → Redirect target **`127.0.0.1`** port **53**. A filter rule can only pass/block; only NAT changes *where* a packet goes. NAT runs before filtering, so a pass/block rule for 1.1.1.1 no longer matters; the rewritten packet (→ 127.0.0.1:53) needs a pass rule on its interface (LAN's allow-any covers it; locked-down DMZ needs one). The state table rewrites the reply's source back to `1.1.1.1`, so the client thinks Cloudflare answered. Proof: `nslookup www.lab.internal 1.1.1.1` → 172.16.10.120.
- Redirect to **Unbound on 53**, not Dnsmasq on 53053 (Dnsmasq lacks the overrides/blocklists). Destination port = what to catch, redirect port = where it goes (like Docker `-p 8080:80`).
- `/etc/resolv.conf` with several `nameserver` lines: Alpine (musl) queries **all at once** and takes the first answer; glibc tries them in order. Alpine's `udhcpc` rewrites the file on lease renewal. `nslookup <name> <server>` ignores `resolv.conf`.
- Reading `nslookup google.com` on `client1`: `Server: 192.168.1.1` = it asked OPNsense (the DNS server from its DHCP lease). **Non-authoritative** = answer from a resolver/cache, not the domain's own nameservers. Two blocks = **AAAA** (IPv6) and **A** (IPv4) records; several IPs each for load spreading/failover.

## VPN

- **VPN > WireGuard > Instances** = the firewall's own end ("who am I"): its key pair, listen port (51820), tunnel IP. **Peers** = who may connect ("authorized_keys"): the other side's **public** key, Allowed IPs, optional endpoint. One instance, one peer per device/site.
- **Each side has its own key pair.** Private keys never leave their machine, only public keys are swapped. Host pair: `umask 077; wg genkey | tee host.key | wg pubkey > host.pub` (in `vpn/`). Generate the OPNsense pair with the gear button in the Instance. Mistake to avoid: putting the host's keys in the Instance.
- **Instance**: set **Listen port** explicitly (`51820`); empty = random port. **Tunnel address** = the firewall's IP in the tunnel with the subnet prefix (`10.100.0.1/24`), never the network address `.0`. **Peer Allowed IPs** = that peer's own tunnel IP as `/32` (`10.100.0.2/32`), plus networks behind it for site-to-site. Lab tunnel: `10.100.0.0/24`.
- **Peer generator** tab: makes a *new* peer with a key pair generated on the firewall + a ready client config (QR for phones). Convenient, but the firewall saw the client's private key. Useful as a template for the client config shape.
- **Check it** (OPNsense shell): `wg show` (port, peers, allowed ips, latest handshake), `ifconfig wg0`, `netstat -rn -f inet | grep wg0` (Allowed IPs become routes), `sockstat -4l | grep 51820`. `wg show` only lists interfaces on the machine you run it on; on the host use `sudo`.
- **Host config `vpn/wg0.conf`** (`chmod 600`, holds the private key): `[Interface]` PrivateKey = host.key, `Address = 10.100.0.2/32`. `[Peer]` PublicKey = OPNsense instance pubkey, `Endpoint = 192.168.122.112:51820` (WAN IP, outer layer), `AllowedIPs = 192.168.1.0/24` (= routes into the tunnel). `0.0.0.0/0` = **full tunnel** (all traffic via the firewall), a list of subnets = **split tunnel**.
- **Firewall for WireGuard: two doors.** WAN: pass UDP → *WAN address* :51820 (the envelope). **Firewall > Rules > WireGuard (Group)**: pass tunnel net → LAN net (the decrypted packets). Without door 2 the handshake works but pings die.
- **Lab: making the host "remote" (6.1, option A).** The host has `192.168.1.250` on `virbr-lan` (from the `lab-lan` libvirt XML), so it is *inside* the LAN and `wg-quick up` fails on the route (see Troubleshooting). Chosen because it's the closest thing to a real remote laptop (tunnel = only way in), two commands, fully reversible. Alternatives: `AllowedIPs = 192.168.1.10/32` (longest prefix wins, only that host via tunnel), a separate client VM on `default` only, or a network namespace.
  ```sh
  sudo ip addr del 192.168.1.250/24 dev virbr-lan   # leave the LAN
  sudo wg-quick up ./vpn/wg0.conf
  ip route get 192.168.1.10                          # must say dev wg0
  ping -c3 192.168.1.10; sudo wg show                # latest handshake
  sudo wg-quick down ./vpn/wg0.conf
  sudo ip addr add 192.168.1.250/24 dev virbr-lan   # back on the LAN
  ```
- **Reading a working tunnel.** Firewall `wg show`: `endpoint: 192.168.122.1:35797` = learned from the handshake (the server needs no Endpoint; if the client's outer IP changes, it follows = roaming), `latest handshake`, `transfer`. States: `udp 192.168.122.112:51820 <- 192.168.122.1:…` (outer) and `10.100.0.2 → 192.168.1.1:443` (inner: webGUI through the tunnel). Ping `ttl=63` instead of 64 = one router hop (OPNsense), not the direct bridge.
- **Pre-shared key (PSK)**: optional *extra* symmetric secret, the **same** value on both sides of one peer pair (OPNsense Peer + host `[Peer] PresharedKey`). Adds a layer against future quantum attacks on the public-key part. One per peer, made with `wg genpsk`. Not needed for the tunnel to work.
### OpenVPN (6.2)

- **Order:** CA → server cert → user + user cert → Instance → WAN rule → OpenVPN tab rule → Client Export. Identity = certificates from your own CA (+ username/password), not hand-swapped keys.
- **System > Trust > Authorities**: *Create an internal CA*, RSA 2048, SHA256, 3650 days, CN `lab-ca`. Self-signed (Issuer = Subject), `CA:TRUE`, Key Usage *Certificate Sign, CRL Sign*. Its private key is the crown jewel.
- **System > Trust > Certificates**: server cert = Type **Server** (EKU `serverAuth`, Purpose column `id-kp-serverAuth`), CN/SAN `vpn.lab.internal`. User cert = Type **Client** (EKU `clientAuth`), **CN = username** (`vpnuser`). Both issued by `Lab CA`, `CA:FALSE`, 397 days. Shortcut: the seal icon on the user's row in **System > Access > Users**.
- **EKU = role.** The client requires `remote-cert-tls server`, so a user cert (also signed by `lab-ca`) can't pose as the VPN server. Like scopes on a JWT: valid signature ≠ allowed for this job.
- The webGUI cert has an empty Issuer = self-signed = the browser warning since Level 0.
- **VPN > OpenVPN > Instances** (advanced mode): Server, UDP 1194, `tun`, Server (IPv4) `10.200.0.0/24` (a **pool**, the server hands out IPs; `.1` = firewall), topology subnet, cert *OpenVPN server*, verify client cert *required*, auth *Local Database*, Strict User/CN matching, **Local Network** `192.168.1.0/24` = `push "route …"` to every client (one server change instead of editing N client files).
- Generated config: `/var/etc/openvpn/instance-<uuid>.conf` (contains the server's private key, don't paste it anywhere). Listening: `sockstat -4l | grep 1194`. Interface `ovpns1`. pf prints port 1194 as `openvpn` (name from `/etc/services`).
- Rules: WAN = clone of the WireGuard WAN rule with port 1194. **Firewall > Rules > OpenVPN**: source OpenVPN net `10.200.0.0/24` → LAN net.
- **VPN > OpenVPN > Client Export**: Hostname = WAN IP `192.168.122.112` (what the client dials), inline file → `vpn/vpnuser.ovpn` (`chmod 600`, holds the user's private key). Lines: `remote`, `remote-cert-tls server`, `verify-x509-name … CN=vpn.lab.internal`, `auth-user-pass`, embedded `<ca> <cert> <key>`. No routes in the file: they're pushed.
- Host: `sudo openvpn --config vpn/vpnuser.ovpn` (foreground, Ctrl+C). Log: `VERIFY OK: depth=1` (CA) then `depth=0` (server cert) = the chain checked top-down; `PUSH: … route … ifconfig 10.200.0.2`; `Initialization Sequence Completed`. Got `tun0` 10.200.0.2/24, `ip route get 192.168.1.10` → `via 10.200.0.1 dev tun0`, ping ttl=63.
- **What a connection actually checks** (6.2 explanation): (1) the peer's cert is **signed by `lab-ca`** (verified with the CA's public key both sides already have); (2) the peer **owns the matching private key** (a cert is public, anyone can copy it; the TLS handshake makes the peer sign with its private key); (3) **role**: EKU serverAuth / clientAuth; (4) **name**: `verify-x509-name` = `vpn.lab.internal`, server side CN = login (Strict User/CN); (5) **dates** valid and **not revoked** (CRL); (6) then **password** = second factor (stolen `.ovpn` alone isn't enough, phished password alone isn't enough).
- Unlike `wg-quick`, OpenVPN **doesn't abort** if a pushed route already exists (warning only) → tunnel "up" but traffic still takes the old path. Same `virbr-lan` fix as 6.1.

### Site-to-site WireGuard (6.3)

- **Remote access vs site-to-site:** a laptop peer = one `/32`; a **site** peer = its tunnel IP **+ the LAN(s) behind it**. Clients behind the firewalls run no VPN software; they just use their normal gateway.
- **Lab plan:** separate instance `s2s-site2` on **51821** (51820 = remote access; one port per instance), link subnet `10.99.0.0/30` (OPNsense `.1`, pfSense `.2`; a /30 = 2 usable = classic point-to-point), keepalive 25 on both, endpoints = the other side's WAN IP (`192.168.122.83` / `192.168.122.112`).
- **Allowed IPs = everything on the *other* side, mirrored.** OPNsense peer `site2-pfsense`: `10.99.0.2/32, 192.168.2.0/24`. pfSense peer `site1-opnsense`: `10.99.0.1/32, 192.168.1.0/24`. Never your own LAN. A network must be in **exactly one** peer's list (across *all* instances too, see Troubleshooting).
- The instance's **Peer generator → Endpoint/Allowed IPs** are only defaults for the generator tab. The remote endpoint goes on the **Peer**.
- **WAN rules:** pass UDP 51821 → WAN address, **source = the other site's WAN IP** (a site has a fixed IP, so lock the door to it; remote access uses `any`). pfSense WAN also needed **Block private networks** unticked (the lab "internet" 192.168.122.0/24 is RFC 1918; keep it ticked in real life).
- **Tunnel rules:** source = the *other* LAN (`192.168.2.0/24` on OPNsense's WireGuard group, `192.168.1.0/24` on pfSense) → LAN net. The 6.1 rule (`WireGuard net`) doesn't match: decrypted packets keep their real source, not a tunnel IP.
- **pfSense routing:** assign `tun_wg0` (**Interfaces > Assignments** → `WG_SITE1`, static `10.99.0.2/30`, MTU 1420, **Upstream gateway: None**), **System > Routing > Gateways** `WG_SITE1_GW` = `10.99.0.1`, **Static Routes** `192.168.1.0/24` via it, rule on the `WG_SITE1` tab (assigned interface → rule gets `reply-to`). Upstream gateway on the interface would make pfSense treat it as a WAN and auto outbound NAT would NAT the tunnel traffic. Gateway monitoring pings `10.99.0.1`; if OPNsense doesn't allow it, the gateway shows Offline (route still works) → set a Monitor IP or disable monitoring.
- **No NAT:** outbound NAT only rewrites traffic leaving WAN (`pfctl -s nat` shows only `nat on vtnet0`). Proof: `tcpdump -n -i eth0 icmp` on `client2` shows `IP 192.168.1.10 > 192.168.2.101`.
- **Debug order:** handshake (`wg show`, outer layer) → routes on **both** sides (`netstat -rn` / **Diagnostics > Routes**) → tunnel rules (firewall log) → `wg show … transfer` before/after a ping (sent grows, received doesn't = the other side drops or can't route back).
- `client1 → client2` ping `ttl=62` = two routers (OPNsense + pfSense). BusyBox `ip` (Alpine) has no `ip route get`; use `ip route`.

## API and automation

- **API key ≠ SSH key.** In **System > Access > Users > (edit user)**, *Authorized keys* holds SSH **public** keys (`ssh-ed25519 AAAA...`) for shell login. API keys are made with the **+** in the *API keys* section, which downloads `apikey.txt` (`key=` + `secret=`). The secret is shown only once; it isn't stored in clear text on the firewall.
- API auth is HTTP Basic: `curl -sk -u "$KEY:$SECRET" https://192.168.1.1/api/...`. The API key gets the same privileges as its user, so a user with no privileges gets `403`.
- **Hurl** (`pacman -S hurl`): API tests as plain-text `.hurl` files (request + `HTTP <code>` + `[Asserts]`), the git-friendly replacement for Postman collections. Run from the CLI so local runs match CI. Layout: `automation/hurl/opnsense/*.hurl`, run with `make api-test` (in `automation/`).
  - `[BasicAuth]` section = `curl -u`; `[Options] insecure: true` = `curl -k` (self-signed lab cert).
  - `--variables-file .env` reuses the same `KEY=`/`SECRET=` file as the shell → `{{KEY}}`, `{{SECRET}}`. `--variable host=...` for the rest.
  - `--test` runs files as a suite; `--very-verbose` shows full request/response; `--report-junit`/`--report-html` for CI.
  - Status codes are tests too: bad creds → `401`, valid key on an endpoint without privilege → `403` (asserting this catches keys that got too much access).
- **`hurls/Makefile`**: `make level_7` runs `level_7.hurl` (`V=1` for verbose, `make all` / `make list`). Loads two vars files: `hurls/local.env` (`url`) + `automation/.env` (`KEY`/`SECRET`, `--variables-file` is repeatable), plus `--insecure` for the self-signed webGUI cert.
  - **Finding endpoints** (no Swagger/OpenAPI): URL = `/api/<module>/<controller>/<command>[/<param>]`. Sources: docs.opnsense.org → Development → API reference; browser DevTools → Network while using the GUI; on the firewall, `ls /usr/local/opnsense/mvc/app/controllers/OPNsense/*/Api/` (each `fooAction()` in `XyzController.php` = `/api/<module>/xyz/foo`) and `models/OPNsense/<Module>/*.xml` for the field names and validation (= the body schema).
  - API module ≠ top menu. Module = code package (e.g. **Services > Unbound DNS** → `/api/unbound/...`, **System > Firmware** → `/api/core/firmware`). Shortcut: the page's address bar `/ui/<module>/<controller>` → API is `/api/<module>/<controller>/...`. A `.php` page = legacy, no API. Menus are defined per module in `models/OPNsense/*/Menu/Menu.xml`.
  - **`automation/alias.sh add|remove <ip> [alias]`**: search_item (UUID + `content` string in one call) → build full list → `setItem` → check `.result == "saved"` → `reconfigure` → check `.status == "ok"`. Idempotent ("Nothing to do"), refuses to remove `192.168.1.250`. Script gotchas: `curl -k` for the self-signed cert, paths from `$(dirname "$0")`, load `name=value` files with `set -a; source; set +a`.
  - OPNsense API uses only **GET** (read) and **POST** (write). No PUT/PATCH/DELETE: the action is in the URL (`getItem`, `setItem`, `addItem`, `delItem`, `reconfigure`).
  - Read and write formats differ: `getItem` returns select fields as `{option: {value, selected}}` maps (made for the GUI dropdowns); `setItem` expects the plain submitted value (e.g. alias `content` = one string, entries separated by `\n`). `setItem` **replaces** the whole field.
  - Hurl runs **every** entry in a file but prints only the **last** response body. `make level_7 E=2` → runs only entry 2 (`--from-entry 2 --to-entry 2`). To also print an earlier entry's body during a full run, add `[Options]` + `output: -` to that entry.

## Plugins

- **System > Firmware > Plugins**: install with `+`, remove with the bin icon. Installed ones show `(installed)` at the top.
- `os-qemu-guest-agent`: lets the host (`virsh domifaddr --source agent`, clean `virsh shutdown`) talk to the VM. Also needs a `org.qemu.guest_agent.0` virtio channel on the VM itself; the plugin alone isn't enough.
- `os-*` packages are OPNsense plugins (FreeBSD `pkg`), never host packages: `pacman -S os-git-backup` on CachyOS makes no sense. Shell install: `pkg install os-git-backup`; check with `pkg info <name>`.
- `os-git-backup`: keeps `config.xml` history in a Git repo (one commit per config change), optionally pushed to a remote (GitHub/GitLab/Gitea).
- On 26.x, ISC DHCP is **not** in core anymore. It's the plugin `os-isc-dhcp`. The built-in DHCP servers are Dnsmasq and Kea.

## Diagnostics and the shell

- **Which IP/interface does a Linux machine use?** `ip -br addr` (one line per interface; `-4` for IPv4 only). Names: `enp…` = wired, `wlp…` = Wi-Fi (predictable names on modern distros; `en`=ethernet, `p128s31f6`=PCI location), `eth0` = old style, still used in VMs/Alpine/containers, `virbr…` = libvirt bridges, `br-…`/`docker0` = Docker, `lo` = loopback. Fastest answer: `ip route get 1.1.1.1` → `dev` = interface toward the internet, `src` = the IP it uses. `ip route get <ip>` works for any destination. That's the *private* IP; the public IP after NAT is only visible from outside (`curl ifconfig.me`).
- **Run commands in OPNsense from the host**: `lab/fw-exec.sh '<command>'` (uses the QEMU guest agent's `guest-exec`, runs as root). E.g. `lab/fw-exec.sh 'sockstat -4l | grep :67'`.
- Dnsmasq's generated config: `/usr/local/etc/dnsmasq.conf` (don't edit, it's rebuilt from the GUI). DHCP listens on `*:67`; its DNS part is on port `53053` (Unbound stays on 53).
- **Anti-spoofing rule** (automatic): `block drop in log on ! vtnet2 inet from 172.16.10.0/24` = a packet claiming to come from the DMZ network but arriving on any *other* interface is fake → drop.

**Reading a `pfctl -sr` line**, e.g. `block drop in log quick on vtnet0 inet6 proto tcp from any to any port 22 label "a1b2…"`:

| Word | Meaning |
|---|---|
| `pass` / `block` | allow / deny |
| `drop` / `return` | deny silently (client times out) / deny with TCP RST or ICMP unreachable (client gets "refused" at once). GUI **Block** = drop, **Reject** = return |
| `in` / `out` | direction, seen from the firewall's interface: `in` = arriving on it |
| `log` | write matches to **Firewall > Log Files > Live View** |
| `quick` | stop at this rule if it matches (first match wins). Without `quick`, pf keeps going and the *last* match wins |
| `on vtnet0` | only this interface. Missing = all interfaces |
| `inet` / `inet6` | IPv4 / IPv6 only. Missing = both |
| `proto tcp/udp/ipv6-icmp` | protocol |
| `from … to … port …` | source, destination, destination port |
| `keep state` / `flags S/SA` | (on `pass`) remember the connection so replies pass; only a SYN starts a new state |
| `label "…"` | OPNsense's ID for the rule (GUI rule UUID, or a hash for automatic ones). Shown in the live log; find it in the generated ruleset with `grep '<label>' /tmp/rules.debug` |

- `<name>` in a rule = a **pf table** (a live list of IPs, like an alias that can change without reloading rules). List tables: `pfctl -sT`. Show one: `pfctl -t sshlockout -T show`.
- One GUI/automatic rule can expand into several pf lines (IPv4 × IPv6 × TCP × UDP). Same `label` = same rule.

**Automatic rules seen in `pfctl -sr`:**
- `block … from any port = 0` / `to any port = 0` (tcp+udp, v4+v6): port 0 is reserved and never used by real traffic. Packets with it are scans, OS fingerprinting or garbage.
- `block … from <sshlockout> to (self) port = ssh / https`: brute-force protection. Too many failed logins to SSH **or the webGUI** → source IP goes into the `sshlockout` table and can't reach the firewall's login ports for a while. Like fail2ban. `(self)` = every IP the firewall owns.
- `block … from <virusprot> to any`: sources that exceed a pass rule's connection limits (rule **Advanced** options: max connections / connection rate) are put in `virusprot` and blocked everywhere. Like a rate limiter that bans the client.

## Backup and restore

- Running config: `/conf/config.xml`. History: `/conf/backup/config-<unix-timestamp>.xml`, one file per GUI save. Read a timestamp with `date -r 1763380000`.
- **System > Configuration > History** shows the same files with a description and a diff between any two.
- Diff from the shell: `diff /conf/backup/config-<ts>.xml /conf/config.xml`.
- Read the config with `less` or `vi -R` (read-only). A real `vi` edit creates **no history entry** and isn't applied until a reload (learned in pfSense, see `../pfsense/NOTES.md`).

## Troubleshooting

_(symptom → cause → fix)_

- **VM console accepts no typing (VM is up, answers ping)** → the terminal is paused by flow control: **Ctrl+S** (XOFF) freezes the console's output; keystrokes are still received, just not shown. → **Ctrl+Q** (XON) resumes it (everything typed meanwhile appears at once), then **Ctrl+C** for a clean prompt. From the host: `virsh -c qemu:///system send-key client1 KEY_LEFTCTRL KEY_Q`. See the screen from the host: `virsh -c qemu:///system screenshot client1 shot.ppm`.
- **`time curl …` on Alpine → `can't execute 'curl'` then `Segmentation fault`** → curl isn't installed (Alpine ships busybox `wget` only), and busybox `time` crashes on a missing command. → `apk add curl`, *before* any rule that blocks 443 (apk mirrors use HTTPS).
- **`busybox httpd` on Alpine → `httpd: applet not found`** → in newer Alpine, `busybox-extras` is a separate binary, not applets inside `busybox`. → `apk add busybox-extras`, then `busybox-extras httpd -f -p 80 -h /tmp` (`-f` = foreground).
- **A new rule doesn't work as expected, even though it looks right** → a leftover rule from an earlier exercise (here the 3.2 Block/Reject rule on LAN) matches first. → Disable or delete old exercise rules before each new scenario. Disabling keeps the rule for later; **Firewall > Log Files > Live View** shows which rule matched.
- **Rule form error: "Destination address type should match selected TCP/IP protocol version"** → **Version** is `any` (IPv4+IPv6), but the destination is a single IPv4 address (e.g. `1.1.1.1`), so no IPv6 version of the rule can be built. → Set **Version → IPv4** (or use an alias holding both v4 and v6 addresses).

- **DMZ client gets no DHCP lease (`broadcasting discover` forever)** → (1) DMZ interface had a typo, `192.168.10.1/24` instead of `172.16.10.1/24`, so the `172.16.10.x` range didn't fit the interface; (2) Dnsmasq only serves the interfaces ticked in **Services > Dnsmasq DNS & DHCP > General > Interface** (`interface=vtnet1` only, in `/usr/local/etc/dnsmasq.conf`). A DHCP range alone isn't enough. → Fix the IP in **Interfaces > [DMZ]**, add DMZ to the Dnsmasq interface list, Apply.
- **Port forward: `curl` from the host times out** → (1) ports swapped in the Destination NAT rule (Destination port = what arrives, 8080; Redirect target port = where it goes, 80); (2) no WAN pass rule, so the rewritten packet hit default deny. → Fix the ports; add the rule via **Options > Filter rule association** or **Firewall > Rules > WAN** (destination `dmz1`:80). Diagnose with `pfctl -sn` and Live View.
- **Port forward returns `404 Not Found`** → that's success: the page comes from `dmz1`'s httpd, which has no `index.html` in the folder it serves (`-h /tmp`). → `echo hello from dmz1 > /tmp/index.html` on `dmz1`.
- **OPNsense VM at 100% CPU for no visible reason** → a `grep -r` over `/var/unbound/` (run via `lab/fw-exec.sh`) never finished. Unbound runs in a **chroot** at `/var/unbound`, which has its own `dev/` (devfs) with endless device files (`/dev/zero`, `/dev/random`), so a recursive grep reads forever. Stopping the command on the host doesn't stop the process inside the guest. → Find it with `ps -axo pid,pcpu,etime,command | sort -k2 -rn | head` and `kill <pid>`. Search config files only: `grep -n forward /var/unbound/unbound.conf`.
- **`curl http://www.lab.internal` "not working" although DNS resolves** → firewall log showed the LAN → `dmz1`:80 connection **passed** and closed normally; `httpd` answered **404**: `dmz1` had rebooted and Alpine's `/tmp` is RAM, so `index.html` was gone. → Permanent setup on `dmz1`: page in `/var/www/index.html`, boot script `/etc/local.d/httpd.start` (`busybox-extras httpd -p 80 -h /var/www`, no `-f` so it backgrounds), `chmod +x`, `rc-update add local default`, `rc-service local start`. OpenRC's `local` service runs `/etc/local.d/*.start` at boot. Debug order: DNS → firewall log/states → the server itself.
- **DNS redirect NAT rule does nothing** → Source/Destination swapped (Source `1.1.1.1` → Destination internal net = Cloudflare's *replies*, not the queries), no redirect target, Version `any` with IPv4-only addresses. → Source = client (any/LAN net), Destination = `1.1.1.1`:53, Redirect `127.0.0.1`:53, Version IPv4. Always describe the packet as it *leaves the client*.

- **`wg-quick up` fails: `ip -4 route add 192.168.1.0/24 dev wg0` → `RTNETLINK answers: File exists`, then `ip link delete dev wg0`** → the host already has a route for that exact prefix (`192.168.1.0/24 dev virbr-lan`, because the host has 192.168.1.250 there). Same prefix can't exist twice; wg-quick rolls back on any error. → Remove the overlap (`sudo ip addr del 192.168.1.250/24 dev virbr-lan`) or use a more specific AllowedIPs (`/32`). Real-life version: home LAN and office LAN both using 192.168.1.0/24 → pick unusual subnets.
- **WireGuard: no handshake / packets dropped** checklist: Endpoint IP typo (`.122` vs `.112` again!), wrong public key, port mismatch (empty Listen port = random), WAN rule missing/not applied (`pfctl -sr | grep 51820`), client `Address` not in the server peer's Allowed IPs (handshake OK but traffic silently dropped).

- **Console option 2 on LAN: answered `y` to "Configure IPv4 address LAN interface via DHCP?"** → LAN became a DHCP *client* (waiting for an IP nobody hands out) and the console disabled the LAN DHCP *server* ("Disabling IPv4 DHCPD..."). → Redo option 2: `n` to the DHCP-client question, static IP (`192.168.2.1`/24), no gateway, then `y` to "enable the DHCP server on LAN". WAN = DHCP client, LAN = static + DHCP server.

- **pfSense header says LAN `192.168.2.1` but nothing answers (ARP `FAILED` on the host, 0 packets sent by its NIC)** → `ifconfig vtnet1` showed `192.168.2.100`: a leftover `dhclient` from the wrong "via DHCP? y" runs held a lease (likely from pfSense's own DHCP server). **The header shows the config, `ifconfig` shows reality.** → Reboot (option 5) so interfaces are rebuilt from the config; check `ifconfig vtnet1` and `ps ax | grep dhclient` (WAN only). Host-side debug: `ip neigh show dev <bridge>` (ARP), `/sys/class/net/vnetX/statistics/rx_packets` before/after a ping.

- **Site-to-site handshake OK but `client1 → 192.168.2.x` "No route to host"** → the 6.1 laptop peer (`level6_peer`, on `wg0`) had been edited to `192.168.2.0/24, 10.99.0.2/32`. Two peers on different instances claimed the same networks; `netstat -rn` showed `192.168.2.0/24 → wg0`. → Laptop peer back to `10.100.0.2/32`. One network = one peer.
- **After fixing it, OPNsense didn't recreate the routes on `wg1`** (even after `configctl wireguard restart`): traffic to 192.168.2.x left via the default route (WAN, NATed, host answered "port unreachable"). Cause not found. → Added by hand with the same command OPNsense's script uses: `route -n add -inet 192.168.2.0/24 -interface wg1` (and `10.99.0.2/32`). Not persistent: check after a reboot that OPNsense creates them itself.
- **One-way tunnel: requests reach `client2`, replies never come back** (`wg show wg1 transfer`: sent grows, received doesn't; no blocks in pfSense's log) → pfSense had no route to `192.168.1.0/24`, replies went out the default route (WAN). pfSense doesn't route Allowed IPs for an unassigned tunnel. → Assign the tunnel, gateway `10.99.0.1`, static route (see VPN → Site-to-site).
- **Plugin install from System > Firmware > Plugins "didn't go through" (`os-git-backup`, no Git section under System > Configuration > Backups)** → cause not checked (look at **System > Firmware > Status** / the install log next time). → Installed from the shell: `pkg install os-git-backup`, verified with `pkg info os-git-backup`; the Git section then appeared under **System > Configuration > Backups**.
- **API call returns `401`** → the key/secret pair is wrong or empty. Shell vars are case-sensitive: `.env` had `key=` but curl used `$KEY`. → Use uppercase names in `.env`, then `set -a; source .env; set +a`.
- **Alias API: reads work (`search_item`, `getItem` = 200) but `setItem` / `reconfigure` = `403`** (26.7, privilege **Firewall: Aliases** only; same with or without the session cookie, GET or POST). Cause: that privilege only covers reads; writes need **Firewall: Alias: Edit** too (confirmed: adding it fixed `setItem`). Test each endpoint's status with `curl -o /dev/null -w '%{http_code}'`.
- **API call returns `403`** → authentication worked, but the API user lacks the privilege for that endpoint. → Grant the privilege to the user or its group in **System > Access > Users/Groups**.

Host-side problems already solved in the pfSense lab (details in `../pfsense/NOTES.md` → Troubleshooting): ufw blocking DHCP/DNS on `virbr0`, Docker's `FORWARD DROP`, `virsh` connecting to `qemu:///session`, 8.8.8.8 blocked by the work network, VMs rebooting into the live ISO because it wasn't ejected.

## Session log

- **2026-11-16**: Switched the learning target from pfSense to OPNsense (it's what will be used). Created this workspace: `CLAUDE.md`, `INTRO.md` (fork history, why OPNsense, what's the same/different), `NOTES.md`, `PRACTICE.md` (Levels 0–8, incl. an API/automation level), `lab/create-opnsense-vm.sh`. The lab reuses the pfSense networks and `client1`/`dmz1`; pfSense is parked.
- **2026-11-17**: Where to set hostname and domain (**System > Settings > General**). Level 0 status check: 0.1–0.4 done (OPNsense 26.7 on `opnsense-3.qcow2`, ISO ejected, hostname `fw1.lab.internal` resolves via Unbound). Added the guest-agent channel (`virt-xml ... --add-device --channel ...org.qemu.guest_agent.0`, VM off) → `domifaddr --source agent` works. `client1` got 192.168.1.130 from OPNsense and pings google.com. **Level 0 complete.**
- **2026-11-17**: PRACTICE 1.1: console menu. Option 13 = restore a backup (pfSense 15) and shows a diff before restoring. Lockout options depend on the cause: 3 / 13 / 2 / 8 + `pfctl -d`.
- **2026-11-17**: PRACTICE 1.2: translation drill. Filled the pfSense → OPNsense table. No Diagnostics menu: tools live under Firewall/Interfaces > Diagnostics. The header search box finds any page.
- **2026-11-17**: PRACTICE 1.3: read `config.xml` in the shell, changed the dashboard, saw the change in **System > Configuration > History**, found old versions in `/conf/backup/`.
- **2026-11-17**: PRACTICE 1.4: default rules. Anti-lockout, WAN default deny + state table, block private/bogons (private was still ticked, unticked it). Read `pfctl -sr`: port-0 blocks, `<sshlockout>`, `<virusprot>` tables. **Level 1 complete.**
- **2026-11-17**: PRACTICE 2.1: reservation for `client1` (Dnsmasq **Hosts** tab, MAC `52:54:00:33:52:7b` → `192.168.1.10`). Needed `ip addr flush dev eth0` on the client so it didn't ask for its old .130 again.
- **2026-11-17**: PRACTICE 2.2: DMZ (`vtnet2`, already assigned as OPT1) → DMZ 172.16.10.1/24. DHCP failed twice: typo `192.168.10.1`, then DMZ missing from the Dnsmasq **General > Interface** list. `dmz1` got .120. Ping to the gateway blocked by default deny → added a narrow ICMP echo rule (DMZ net → DMZ address); 1.1.1.1 still blocked. Wrote `lab/fw-exec.sh` (guest-exec). **Level 2 complete.**
- **2026-11-17**: PRACTICE 3.1: block rule below "allow LAN to any" did nothing (allow matched first, `quick` stops there); moved above → ping blocked.
- **2026-11-17**: PRACTICE 3.2: Block (timeout) vs Reject (instant RST). Block on WAN, Reject on LAN. Fixed a frozen `client1` console (Ctrl+S → Ctrl+Q).
- **2026-11-17**: PRACTICE 3.3: Quick flag. Both non-quick → last match wins; both quick → first match wins.
- **2026-11-18**: PRACTICE 3.4: aliases (`WEB_PORTS`, `DNS_SERVERS`, `ADMIN_HOSTS`). 3.5 done (DMZ lockdown): web server on `dmz1` needs `busybox-extras httpd` (not `busybox httpd`). LAN → `dmz1` HTTP failed until the leftover 3.2 Block/Reject rule was disabled.
- **2026-11-18**: PRACTICE 3.6: floating rule blocking DNS to 1.1.1.1 (TCP/UDP 53, IPv4) on all interfaces: `nslookup example.com 1.1.1.1` failed on `client1` and `dmz1`, ping still worked (ICMP has no ports). Interface group `INTERNAL` (LAN + DMZ) with a test pass-all rule. Order: automatic → floating → group → interface.
- **2026-11-18**: PRACTICE 3.7: states. A running `ping 1.1.1.1` survived a new block rule (state matched first, refreshed every second). Killed the state in **Firewall > Diagnostics > States**, then the ping timed out.
- **2026-11-18**: PRACTICE 3.8: rule logging + Live View. Read a block line (`dmz1` → `client1`:22 on vtnet2, `rid` → the DMZ → LAN block rule). Pass rule logged once per connection, block logged every ping packet. **Level 3 complete.**
- **2026-11-19**: PRACTICE 4.1: Source NAT. `tcpdump` on `virbr0` showed `client1`'s ping leaving as 192.168.122.112 (WAN IP), not 192.168.1.10. Reply un-NATed via the state table; the host NATs again (double NAT).
- **2026-11-19**: PRACTICE 4.2: port forward WAN:8080 → `dmz1`:80. Fixed swapped ports (Destination = what arrives, Redirect = where it goes), then added the WAN pass rule: the log showed the block on the *rewritten* destination `172.16.10.120:80`, proving NAT runs before filtering. Host `curl` got `dmz1`'s httpd (404 = no index.html).
- **2026-11-19**: PRACTICE 4.3: `client1` → WAN:8080 worked after enabling **Reflection for destination NAT** (rdr copied to LAN/DMZ/lo0). First attempt timed out: wrong IP (`.122` instead of `.112`). Discussed split DNS as the alternative. **Level 4 complete.**
- **2026-11-23**: PRACTICE 5.1: Unbound is **resolving** (Query Forwarding empty, Use System Nameservers unticked; `unbound.conf` has no forward zones). Mixed up the words at first: no forwarding rules = resolving. `nslookup` on `client1`: server 192.168.1.1, non-authoritative, A + AAAA answers. Companies force forwarding to control/log/filter DNS.
- **2026-11-23**: PRACTICE 5.2: host override `www.lab.internal` → 172.16.10.120 (first try had Host `dmz1` + Domain `www.lab.internal` = wrong name). `nslookup` answered without "Non-authoritative". `curl` got 404: `/tmp/index.html` gone after reboot. Made `dmz1`'s web server permanent (`/var/www` + `/etc/local.d/httpd.start`). Also: a runaway `grep -r /var/unbound` (chroot with devfs) pegged the CPU, killed it.
- **2026-11-23**: PRACTICE 5.3: blocklist. First put `0.0.0.0` in **Blocklist Domains** (that field is for domains). Picked **Steven Black** in Type of DNSBL (76k domains; AdGuard also ticked, 190k). `nslookup ad.doubleclick.net` → `0.0.0.0`, `google.com` normal. Learned ping to `0.0.0.0` hits the local host.
- **2026-11-23**: PRACTICE 5.4: DNS redirect. With the 3.6 floating rule switched to pass, `nslookup www.lab.internal 1.1.1.1` got NXDOMAIN from the real Cloudflare (bypass reproduced). Destination NAT on LAN+DMZ, TCP/UDP 1.1.1.1:53 → 127.0.0.1:53 (first try had source/destination swapped) → answer `172.16.10.120`. **Level 5 complete.**
- **2026-11-24**: PRACTICE 6.1: WireGuard remote access. Tunnel `10.100.0.0/24` (FW `.1`, host `.2/32`), Instance on 51820, WAN rule UDP 51820 → WAN address, WireGuard group rule tunnel → LAN, host `vpn/wg0.conf` split tunnel `192.168.1.0/24`. Fixes along the way: host keys used in the Instance (each side needs its own pair), empty listen port (random 21452), tunnel address `.0`, peer Allowed IPs `/24` instead of `/32`, client Address `.3`, Endpoint `.122` instead of `.112`. `wg-quick up` hit `RTNETLINK: File exists` (host on `virbr-lan`) → removed 192.168.1.250 (option A). Handshake OK, `ip route get 192.168.1.10` → `dev wg0`, ping ttl=63, webGUI reached through the tunnel.
- **2026-11-24/25**: PRACTICE 6.2: OpenVPN with a private PKI. Learned what a CA is (X.509 and LDAP both from X.500; domain registration vs certificates; Let's Encrypt/ACME). Created `lab-ca` (10 y, CA:TRUE), server cert `vpn.lab.internal` (serverAuth), user `vpnuser` + client cert (CN = username). Instance UDP 1194, pool `10.200.0.0/24`, pushed route `192.168.1.0/24`, cert + Local Database auth. Cloned the WireGuard rules (WAN 1194, OpenVPN tab). Client Export → `vpn/vpnuser.ovpn`. Connected from the host (`virbr-lan` IP removed again): `tun0` 10.200.0.2, route via 10.200.0.1, ping ttl=63. Explained the chain; filled in proof-of-possession, EKU and the password factor.
- **2026-11-25/26**: PRACTICE 6.3: site-to-site WireGuard OPNsense ⇄ pfSense. Prep: `lab/setup-site2.sh` (new `lab-lan2` 192.168.2.0/24 + `lab-dmz2`, pfSense NICs moved, `client2` cloned from `client1`); fixed a script bug (virsh prints a blank line for a missing VM). pfSense console: answered `y` to "LAN via DHCP?" twice (= DHCP *client*), then a stale `dhclient` held `.100` while the header said `.1` → reboot. Tunnel: instance `s2s-site2` on 51821, `10.99.0.0/30`, Allowed IPs = other side's tunnel IP + LAN. Fixes: WAN rule source/destination swapped, `.0` and port 51820 on pfSense's tunnel, Peer generator Endpoint used for the remote endpoint, laptop peer overwritten with site 2's networks, OPNsense routes not recreated (added by hand), pfSense no route back (assigned `WG_SITE1` + gateway + static route). Result: `client1 → client2` ttl=62, `tcpdump` on `client2` shows source `192.168.1.10` (no NAT). **Level 6 complete.**
- **2026-11-26**: PRACTICE 7.1: first API call. Dedicated user `user`, API key in `automation/.env` (`chmod 600`, loaded with `set -a; source .env; set +a`). Mistakes: thought the key went in *Authorized keys* (that's for SSH), lowercase `key=` in `.env` vs `$KEY` in curl. Got `403` → granted *System: Firmware* → `firmware/status` returned JSON.
- **2026-11-27**: Picked **Hurl** over Kulala/Postman for API testing, CLI-only (no Neovim plugin) so it runs the same in CI. Scaffolded `automation/hurl/opnsense/` (`firmware.hurl` smoke test, `auth.hurl` 401/403 checks), `Makefile` (`api-test`, `api-test-verbose`, `api-report`), `.env.example`. Probed with curl first: firmware/status 200, bad creds 401, system/status 403.
- **2026-11-27**: OPNsense parked. Hurl learning moved to its own project `../hurl` (lesson 10 there runs read-only checks against this lab with `automation/.env`).
- **2026-12-02**: Wrote `hurls/Makefile` (one target per `.hurl` file via a static pattern rule). Error `(7) Failed to connect to 192.168.1.1:443` = the opnsense VM was shut off.
- **2026-12-02**: PRACTICE 7.2 (in progress): explored the alias API with Hurl (`hurls/level_7.hurl`, `make level_7 E=n V=1`). Fixes: PATCH → POST, `getItem` → `setItem`, `content` as a `\n`-separated string (full list, `setItem` replaces it), added `reconfigure`. `403` on writes: **Firewall: Aliases** is read-only on 26.7 → added **Firewall: Alias: Edit**.
- **2026-12-02**: 7.2 script `automation/alias.sh`. Review found: config parsed as `KEY:SECRET` (files are `name=value`), paths relative to the cwd, no `curl -k`, `getItem` content is a map (switched to `search_item`). Added idempotency + lockout guard. Tested: removed the Hurl leftover `.100`, rerun → "Nothing to do", `999.1.1.1` → OPNsense validation error shown.
- **2026-12-02**: 7.2 done: `alias.sh add 192.168.1.100` → GUI (**Firewall > Aliases**) shows 3 entries, `pfctl -t ADMIN_HOSTS -T show` lists `.100`. Note: pfctl prints the table sorted (it's a set), not in config order.
- **2026-12-07**: Installing `os-git-backup`: first tried `pacman` on the host (wrong: it's an OPNsense plugin). GUI install from Plugins didn't take, installed from the shell with `pkg install`.
