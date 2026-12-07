# Intro: what is OPNsense and why am I learning it?

> You already started pfSense (`../pfsense`). Good news: **OPNsense is a fork of pfSense**, so almost everything you learned there (interfaces, default deny, first match wins, stateful rules, Save vs Apply, NAT, DHCP) still applies. This intro focuses on what OPNsense is, why a team would pick it, and what's different. For networking basics, read `../pfsense/INTRO.md` §3 and §6.

## 1. The one-sentence version

OPNsense is a free, open-source **firewall and router** that you install on a PC or VM. It sits between networks (the internet and your LAN, or LAN and DMZ) and decides what traffic may pass. It's the same job as pfSense, an AWS VPC's route tables + Security Groups + NAT Gateway, or a k8s NetworkPolicy, all in one box with a web UI.

## 2. pfSense vs OPNsense: the family history

```
m0n0wall (2003) ──► pfSense (2004) ──► pfSense CE / pfSense Plus  (Netgate)
                         │
                         └──fork (2015)──► OPNsense                (Deciso)
```

- In 2015 a group of developers (Deciso, a Dutch company) forked pfSense because they wanted a cleaner codebase, a fully open license and more frequent releases.
- Both run on **FreeBSD** and use the same packet filter, **`pf`**. That's why `pfctl -sr`, states, first-match rules and default deny all behave the same.
- Over ten years the two have drifted apart: different web UI, different menus, different plugins, and OPNsense added a **REST API** for almost everything.

It's a bit like MySQL and MariaDB: same roots, same core ideas, but you have to relearn where things are.

## 3. Why teams pick OPNsense

| | OPNsense | pfSense CE |
|---|---|---|
| License | BSD 2-clause, everything open | Open (CE); the commercial "Plus" edition is closed |
| Download | Direct ISO, no account | Netgate account + $0 checkout (you did this) |
| Releases | 2 major versions a year (`YY.1` in January, `YY.7` in July), small updates every ~2 weeks | Slower, less predictable for CE |
| API | REST API for most features (create rules, aliases, users, backups via `curl`) | Very limited without third-party packages |
| UI | Modern, menus on the left, search box for any setting | Classic top menus |
| Built in | WireGuard, Unbound DNS blocklists, Suricata IDS/IPS, live firewall log, 2FA | Mostly via packages |
| Commercial support | Deciso (Business Edition) | Netgate (Plus) |

**Why it matters for DevOps:** the API means you can manage the firewall as code: Ansible collections and a Terraform provider exist, and config backups can go straight to git. That's the same "infrastructure as code" idea as your k8s YAML, applied to a firewall.

## 4. What's the same (you already know this)

- **Interfaces**: WAN (outside), LAN (inside), OPTx (extra networks such as a DMZ). Each one is a NIC (`vtnet0`, `vtnet1`, …).
- **Default deny**: a new interface has no pass rules, so everything entering it is blocked. Only LAN gets an "allow any" rule from the installer.
- **Rules are checked on the interface where the packet enters, top to bottom, first match wins.**
- **Stateful**: replies to allowed traffic come back automatically.
- **Outbound NAT** happens automatically for internal subnets.
- **`config.xml`** holds the whole configuration in one file.
- **Save ≠ Apply**: most pages need an **Apply** after saving.
- The console menu (option 8 = shell, option 1 = assign interfaces, …) and `pfctl`/`tcpdump` in the shell.

## 5. What's different (watch out)

| Topic | pfSense | OPNsense |
|---|---|---|
| Default login | `admin` / `pfsense` | `root` / `opnsense` |
| Installer login | (boots straight to the installer) | The ISO boots a **live system**. Log in as `installer` / `opnsense` to install to disk. |
| Default interface assignment | You choose WAN/LAN | Auto-assign uses **1st NIC = LAN, 2nd = WAN**, the opposite of our lab. Assign by hand. |
| Config file | `/cf/conf/config.xml` | `/conf/config.xml` |
| Config backup | **Diagnostics > Backup & Restore** | **System > Configuration > Backups** |
| Config history | **Diagnostics > Backup & Restore > Config History** | **System > Configuration > History** |
| Firewall log | **Status > System Logs > Firewall** | **Firewall > Log Files > Live View** (live, filterable) |
| DHCP server | ISC DHCP (Kea optional) | Recent versions default to **Dnsmasq DNS & DHCP**; ISC and Kea also exist. Check which one is enabled under **Services**. |
| DNS | **Services > DNS Resolver** (Unbound) | **Services > Unbound DNS** |
| Packages | **System > Package Manager** | **System > Firmware > Plugins** (names start with `os-`) |
| Updates | **System > Update** | **System > Firmware > Updates** (or console option 12) |
| Rule option "Quick" | Always quick (first match wins) | A **Quick** checkbox per rule. On (default) = first match wins; off = the *last* matching rule wins. |
| Ad/malware blocking | pfBlockerNG package | Built into Unbound: **Services > Unbound DNS > Blocklist** |

Menu paths can move between OPNsense versions. When a path in these notes doesn't match your screen, use the **search box** at the top of the left menu.

## 6. The mental model to keep

Same as pfSense: **follow the packet.**

1. Which interface does it **enter** on?
2. Which rule on that interface matches **first**?
3. Is it NATed on the way out?
4. Does the reply come back through the state table?

When something doesn't work, open **Firewall > Log Files > Live View**, reproduce the problem, and look for the blocked line. Click it to see which rule blocked it.

## 7. Words you'll see a lot

- **Plugin**: an optional add-on, installed from **System > Firmware > Plugins** (e.g. `os-qemu-guest-agent`, `os-git-backup`).
- **configd / `configctl`**: OPNsense's background service that applies config changes. `configctl` lets you run its actions from the shell (e.g. `configctl filter reload`).
- **MVC pages**: the newer parts of the UI, built on a model-view-controller framework. Every MVC page has a matching **API** endpoint.
- **Interface group**: several interfaces that share one set of rules (e.g. all guest VLANs).
- **Floating rules**: rules that apply to several interfaces at once, checked **before** interface rules.
- **Business Edition**: the paid version from Deciso, with the same core and a slower, more tested release track.
- Docs: <https://docs.opnsense.org/>

## 8. VPNs (Level 6)

**What:** an encrypted tunnel between two machines over a network you don't trust (the internet). Packets for the private network are wrapped (encrypted) inside ordinary UDP packets, carried across, and unwrapped on the other side, so the remote machine behaves as if it were plugged into that network.

**Problem it solves:** private networks (LAN, DMZ, an AWS VPC) are deliberately unreachable from outside. Port forwards (Level 4) open *one service* to *everyone*. A VPN opens *the whole network* to *specific, authenticated people/sites*, and nobody in between can read the traffic.

**Two shapes:**
- **Remote access** (road warrior): one laptop → the office network. Cloud equivalent: AWS Client VPN, Tailscale.
- **Site-to-site**: two networks joined permanently, router to router. Cloud equivalent: AWS Site-to-Site VPN, VPC peering / Transit Gateway.

**The three protocols you'll meet in OPNsense:**

| | WireGuard | OpenVPN | IPsec |
|---|---|---|---|
| Auth | Public/private key pairs (like SSH keys) | Certificates (a CA, like HTTPS) + optional user/password | Pre-shared key or certificates |
| Config | ~10 lines | Medium | Many knobs, two phases |
| Typical use | Modern remote access and site-to-site | Remote access with users/passwords | Site-to-site with other vendors (Cisco, AWS, Azure) |

**WireGuard words:**
- **Key pair**: each side has a private key (never leaves the machine) and a public key (given to the other side). Like `~/.ssh/id_ed25519` and `authorized_keys`.
- **Instance / Interface**: the local end of the tunnel: its private key, the UDP port it listens on (51820 by convention), and its own **tunnel address** (an IP on a small, new subnet that exists only inside the tunnel).
- **Peer**: the other end: its public key, optionally where to reach it (**Endpoint** `ip:port`), and its **Allowed IPs**.
- **Allowed IPs** ("cryptokey routing"): one list doing two jobs. *Outgoing:* "send packets for these destinations to this peer" (a routing table). *Incoming:* "accept packets from this peer only if their source is in this list" (an ACL). Most WireGuard bugs are a wrong Allowed IPs.
- **Handshake**: WireGuard is silent until there's traffic. The first packet triggers a handshake; `wg show` shows "latest handshake: N seconds ago". No handshake = the two sides never really talked (keys, port, firewall, endpoint).

## 9. Certificates and CAs (Level 6.2, OpenVPN)

**The problem:** a key pair proves "I hold this private key", but not *who* you are. WireGuard solves that by hand (you paste each peer's public key). That doesn't scale to 500 users, and it doesn't work for HTTPS (your browser can't know every website's key in advance).

**The fix: a trusted third party vouches for keys.**
- **Certificate** = a public key + an identity (a name like `vpn.lab.internal` or `alice`) + validity dates + what it may be used for, all **signed** by someone.
- **Certificate Authority (CA)** = that someone. A key pair whose only job is signing certificates. Anyone who trusts the CA's certificate automatically trusts every certificate it signed. Like a passport: the border guard doesn't know you, but trusts the government that issued it.
- **Signature** = the CA "encrypts" a hash of the certificate with its private key; anyone can check it with the CA's public key. Change one byte of the certificate and the check fails. Same idea as a signed JWT (`RS256`).

**Chain of trust:** `CA (self-signed, trusted by both sides)` → signs → `server cert` and `user certs`. Each side checks the *other* side's certificate against the CA.

**Public vs private CA:** browsers ship with ~150 public CAs (Let's Encrypt, DigiCert). For a VPN you run your own **private CA**: only your firewall and your clients need to trust it. Cloud/dev equivalents: the Kubernetes cluster CA (`certificate-authority-data` in your kubeconfig), service-mesh mTLS (Istio, Linkerd), AWS Private CA.

**Why the CA's private key matters most:** whoever has it can mint a valid certificate for anyone, so it never leaves the firewall. **Revocation:** a stolen laptop's certificate is put on a **CRL** (Certificate Revocation List) and rejected, without touching anyone else.

**Why certificate names look like LDAP (`CN=lab-ca, O=Lab, C=CV`):** not a coincidence. Both come from **X.500**, a 1980s standard for one global directory tree. **X.509** (certificates) was X.500's way to attach a public key to an entry in that tree, named by its **Distinguished Name (DN)**. **LDAP** = *Lightweight* Directory Access Protocol, a simpler way to query X.500 directories. The global tree never happened: today a certificate's DN is just a structured name, nothing is looked up. The CA hierarchy (root → intermediate → leaf) is a tree too, but a *signing* tree, not a naming one. For hostnames, modern clients check **SAN** (Subject Alternative Name), not the CN.

**Public website (e.g. `app.company.cv`): domain and certificate are two separate systems.**
1. **Domain (DNS)**: the `.cv` **registry** runs the TLD; you rent `company.cv` yearly through a **registrar**. Then you own the zone: subdomains (`app.`, `api.`) are just DNS records you create, free, nobody else involved.
2. **Certificate (CA)**: from *any* public CA (Let's Encrypt = free, automated; DigiCert/Sectigo = paid), not from the registry. The CA checks you **control** the name, via **ACME**: *HTTP-01* (serve a token at `http://app.company.cv/.well-known/acme-challenge/…`) or *DNS-01* (create a `_acme-challenge` TXT record; needed for wildcards `*.company.cv`). Then it signs a cert with `SAN=app.company.cv`. Short lifetimes (Let's Encrypt 90 days, public max shrinking toward 47 days) → renewal must be automated (`certbot`, `cert-manager`, Caddy/Traefik built-in). **CAA** DNS record = which CAs may issue for your domain.
3. Internal-only sites (not reachable from the internet) usually get certs from the **internal CA** instead.
