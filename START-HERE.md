# Start here

This is the shortest path from "stock Jio box" to "clean home, no ads".
It takes about 15 minutes. You will power-cycle the box twice.

> Every command runs on **your laptop**, not on the TV.

---

## Before you begin

- Laptop connected to the internet over **Wi-Fi** (recommended).
- The box's **LAN port** free.
- The **power plug** reachable — you will unplug it, not use standby.
- The remote nearby — the box will ask you to allow ADB on screen.

Check the laptop:

```bash
nmcli device status      # you should see an "ethernet" device
docker --version
adb version
```

Missing tools are installed by the setup script.

---

## Step 1 — Connect the cable

Plug the Ethernet cable into the laptop and into the **LAN** port on the box.

```bash
cd jio-stb-clean-home
sudo bash scripts/setup-laptop.sh
```

**Checkpoint:** it ends with `enpXsY is now 192.168.10.1/24`.

If it says it pulled Docker images, that is expected on the first run.

---

## Step 2 — Start the local server

```bash
sudo bash scripts/start-acs.sh
```

**Checkpoint:** you see a banner with `GenieACS NBI/CWMP RUNNING`, `DHCP on 67`,
`DNS on 192.168.10.1:53`, and `pass_front.py` listening on `8443`.

---

## Step 3 — Cold-boot the box

Unplug the **12 V power plug** from the box. Wait 5 seconds. Plug it back in.

Watch the log in another terminal:

```bash
tail -f vendor/STB-Comprehensive-Guide/Enable\ DeveloperOptions/eth_server.log
```

**Checkpoint:** within ~60 seconds you should see:

```
[+] Received DHCP Discover ...
[✓] STB successfully assigned IP 192.168.10.2 ...
[+] Resolved DNS for 'acs.oss.jio.com' ... -> 192.168.10.1
```

---

## Step 4 — Turn on ADB

```bash
bash scripts/unlock-adb.sh
```

It queues one task, restarts the ACS, and then tells you to **cold-boot again**.

Do that: unplug the power, wait 5 s, plug it back in.

**Checkpoint:** the script prints `ADB connected: <MODEL> (<FIRMWARE>)`.

If the TV shows **"Allow USB debugging?"**, tick **Always allow** and press
**Allow** with the remote.

---

## Step 5 — Clean the box

```bash
bash scripts/jio-clean-home.sh 192.168.10.2:5555
```

**Checkpoint:** the box jumps to the CleanYourTV home screen and the output ends
with `Done. Reboot the box once...`.

Reboot it once from the remote (or unplug/replug) and confirm it lands on the
clean home with no ads.

---

## Step 6 — Put your laptop back

Unplug the cable from the laptop and plug it into your **router** instead
(the box end stays where it is).

```bash
sudo bash scripts/cleanup.sh
```

**Checkpoint:** your laptop's wired networking is back to normal and the box has
internet again.

---

## If something goes wrong

Paste the error into opencode and ask it to follow `docs/04-troubleshooting.md`.
The most common issues are:

| Symptom | Likely cause |
|---|---|
| No DHCP lines after boot | Cable in the wrong port, or the lab address is missing |
| DNS resolves but no Inform | Firewall is blocking the cable |
| ADB never opens | The box missed the task; boot it again |
| `adb` says `unauthorized` | Accept the dialog on the TV |

Full list: [docs/04-troubleshooting.md](docs/04-troubleshooting.md).
