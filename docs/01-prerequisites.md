# 1. Prerequisites

## Laptop

Any Linux with **NetworkManager** (`nmcli`) and **Docker** works. Tested on Arch;
the setup script also knows Debian/Ubuntu, Fedora and openSUSE package names.

| Tool | Why |
|---|---|
| `docker` + `docker compose` | runs GenieACS and MongoDB |
| `adb` | talks to the box after the unlock |
| `python3` + `pycryptodome` | TLS front-end and the DHCP/DNS helper |
| `curl`, `nmcli`, `ufw` (optional) | networking and checks |

`scripts/setup-laptop.sh` installs anything missing and is safe to re-run.

## Network

You need **two** connections at once:

- **Internet** for the laptop — Wi-Fi is easiest, because the cable is about to
  be taken over by the box.
- **A direct cable** between the laptop and the box's LAN port.

The script pulls the Docker images **before** it switches the cable to the lab
address, so a wired-only laptop still works.

### The fixed lab addresses

| Address | Who |
|---|---|
| `192.168.10.1` | laptop, on the direct cable |
| `192.168.10.2` | the box, handed out by our DHCP |

These exist only on the cable. They do not touch your router or your normal LAN.
The script uses a separate NetworkManager profile (`jio-stb-direct`) so your
normal wired settings are never edited.

## Hardware

- The Jio STB and its **12 V power adapter**.
- An Ethernet cable.
- The remote (for the "Allow USB debugging?" dialog and for rebooting).
- The box's **LAN** port — not the WAN/ONT port, if it has one.

## Time and disk

- ~15 minutes.
- ~500 MB of Docker images on first run.
- The laptop may briefly lose wired internet while the cable is in lab mode.
  Wi-Fi is unaffected.

## Before you start

```bash
nmcli device status                 # note the "ethernet" device name
docker compose version
adb version
python3 -c 'import Crypto.Cipher.AES' && echo pycryptodome-ok
```

If any fail, run `sudo bash scripts/setup-laptop.sh` and check again.

> **Never** run the setup with the cable plugged into your router. It puts a
> static address on that port. The script only touches the profile it creates,
> but the cable must go to the box.
