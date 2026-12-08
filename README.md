# Jio STB Clean Home

Turn a JioFiber set-top box into an **ad-free box with a clean launcher** — using one
laptop, one LAN cable, and [opencode](https://opencode.ai).

No root on the box. No firmware flashing. Every streaming app keeps working.
Everything is reversible with one script.

![Stock Jio launcher vs the clean home screen](docs/img/before-after.png)

*Left: the stock Jio launcher with its promo carousel. Right: CleanYourTV after
the cleanup — no Jio launcher, no ads.*

---

## Tested models

| Model | Android | Firmware tested | Clean home + ads off | ADB after a reboot |
|---|---|---|---|---|
| `JMSC200A` | 11 | `25.1.23` | ✅ | Works while the local ACS is reachable at boot |
| `JMSD200A` | 11 | `25.1.9`  | ✅ | Drops if the box boots without the ACS — redo the cable |

> The upstream project also lists `JMSK200A` as supported. We have not tested it.
> Other Jio/JHS boxes use a different certificate chain and are **not** covered.

The ad-free result is stored **on the box** and survives reboots on both models.
ADB is the only part that is tied to the laptop — it is a maintenance channel,
not something the box needs to stay clean.

---

## What changes

| Removed | Kept |
|---|---|
| Ad service and promo-content service | JioTV+ and Live TV |
| Analytics and telemetry (ADC, system stats, pod log) | Netflix, Prime Video, Hotstar, Sun NXT, Zee5, SonyLIV, Hoichoi |
| Remote diagnostics and the promo bot | Remote control, casting, Settings |
| OTA updaters + automatic updates | Wi-Fi, Bluetooth, voice assistant |
| The stock ad-filled launcher (for your user only) | Jio Store (unless you pass `--strict`) |

The stock launcher is **uninstalled for the current user**, not deleted from the
system, so `scripts/jio-restore-home.sh` can bring it back.

---

## What you need

- A Linux laptop with NetworkManager and Docker (Arch, Debian/Ubuntu, Fedora).
- One Ethernet cable.
- The Jio STB, its power adapter, and its remote.
- Internet on the laptop — **Wi-Fi is easiest**, because the cable gets used for the box.
- About 15 minutes.

The scripts install what is missing (`docker`, `adb`, `python-pycryptodome`).

---

## Quick start

```bash
git clone https://github.com/Shubham-Valesha/jio-stb-clean-home
cd jio-stb-clean-home

# 1. Plug the LAN cable: laptop  <->  the box's LAN port
sudo bash scripts/setup-laptop.sh
sudo bash scripts/start-acs.sh

# 2. Cold-boot the box: unplug the power plug, wait 5 s, plug it back in

# 3. In a second terminal
bash scripts/unlock-adb.sh
bash scripts/jio-clean-home.sh 192.168.10.2:5555

# 4. Move the cable back to your router, then restore the laptop
sudo bash scripts/cleanup.sh
```

`192.168.10.1` and `192.168.10.2` are **fixed lab addresses** used only on the
direct cable. They are not your router's network and do not touch it.

Step-by-step detail: **[docs/02-unlock-adb.md](docs/02-unlock-adb.md)**.

---

## Let opencode drive it

The repo ships an `AGENTS.md` that tells the agent exactly how this box behaves,
including the parts that are easy to get wrong. With opencode open in the repo,
use any model — including the free ones from `/models`:

> Read `AGENTS.md` and `START-HERE.md`. Unlock ADB on my Jio STB over the LAN
> cable, remove the ads, install the clean launcher, then restore my laptop's
> networking. Ask me before anything destructive.

Or use the bundled command:

```
/setup-stb
```

The agent still needs you for the physical bits: plugging the cable and
power-cycling the box.

---

## How it works

```
   box  ──LAN cable──  laptop
    │                    │
    │   DHCP 192.168.10.2│  eth_server.py  (DHCP + DNS + captive portal)
    │   DNS acs.oss.jio.com → laptop
    │   HTTPS (pinned cert chain)
    └──────────────────► pass_front.py  ──►  GenieACS  ──►  task:
                                              USBDebugging = true
```

The box expects to phone home to Jio's TR-069 server while it boots. We answer
that call locally, then ask it to switch on ADB. That is the whole trick.

---

## Docs

| File | What it covers |
|---|---|
| [START-HERE.md](START-HERE.md) | The shortest path, with checkpoints |
| [docs/01-prerequisites.md](docs/01-prerequisites.md) | Laptop, cable, network setup |
| [docs/02-unlock-adb.md](docs/02-unlock-adb.md) | The full unlock procedure |
| [docs/03-clean-home.md](docs/03-clean-home.md) | What the cleanup scripts change |
| [docs/04-troubleshooting.md](docs/04-troubleshooting.md) | When a step does not work |
| [docs/05-restore.md](docs/05-restore.md) | Undo everything |
| [docs/06-models.md](docs/06-models.md) | Model differences and quirks |
| [docs/07-faq.md](docs/07-faq.md) | Short answers |

---

## Good to know

- **This box has no Play Store.** Jio Store is its only app installer. The default
  cleanup **keeps Jio Store** so you can still install apps; use `--strict` to
  remove it too.
- **ADB is optional.** The ad-free setup does not need it after it is applied.
- **Factory reset wipes everything.** Re-run the cable procedure afterwards.
- **The box must be power-cycled by the plug**, not by the remote's standby button,
  for the boot check-in to happen.

---

## How this was built

Written and tested in [opencode](https://opencode.ai) with a free model
(DeepSeek V4.1 Flash Free at the time of writing), on two real boxes. A human
did the cable swaps and verified every step; the agent wrote the scripts and the
docs. The `AGENTS.md` in this repo is the same playbook, so an agent on the free
tier can walk you through the procedure.

---

## Credits

Built on the excellent [STB-Comprehensive-Guide](https://github.com/ramneet4002/STB-Comprehensive-Guide)
(MIT) by Romy, which packages the JFC-Group/Housekeeping-PoC work by ak_0o7 and
Otus9051. The clean launcher is **CleanYourTV** by gathin. The local ACS is
[GenieACS](https://genieacs.com/). See [NOTICE.md](NOTICE.md).

## License

MIT — see [LICENSE](LICENSE).

## Disclaimer

This is an unofficial tool. It changes settings on a device you own. It does not
modify firmware, but it does disable services the vendor ships. You are
responsible for your device, your warranty, and your local rules. Nothing here
is affiliated with or endorsed by Reliance Jio.
