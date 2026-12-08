# 2. Unlock ADB

This is the full procedure. `START-HERE.md` is the short version.

---

## Why a cable at all?

The box runs a TR-069 (CWMP) client. On every boot it asks Jio's server whether
it should do anything — including whether to turn on ADB. We answer that request
locally and tell it `USBDebugging = true`.

The box is pinned to Jio's certificate chain, so the local server presents a
chain that satisfies the pin. That is why the cable and this repo exist.

```
box ──DHCP──► laptop 192.168.10.1        (eth_server.py)
box ──DNS───► acs.oss.jio.com → laptop   (eth_server.py)
box ──TLS───► laptop:8443                (pass_front.py)
                    └──► GenieACS:7547   (task queue)
```

---

## Step by step

### 1. Laptop prep

```bash
sudo bash scripts/setup-laptop.sh
```

What it does:

1. Finds the wired interface.
2. Installs missing tools.
3. Pulls the ACS images (needs internet — done before the switch).
4. Opens `ufw` for that interface only.
5. Creates `jio-stb-direct` with `192.168.10.1/24`, `never-default`, autoconnect off.
6. Activates it.

Check:

```bash
ip -4 addr show <iface> | grep 192.168.10.1
```

### 2. Start the local server

```bash
sudo bash scripts/start-acs.sh
```

Check:

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:7557/devices/   # 200
ss -lun | grep ':67 '                                                    # DHCP
```

### 3. First cold boot

Unplug the **power plug**, wait 5 s, plug it back in. Not standby.

Within a minute the log should show a DHCP lease, the captive-portal answer and
the DNS redirect:

```bash
tail -f "vendor/STB-Comprehensive-Guide/Enable DeveloperOptions/eth_server.log"
```

Then the box appears in GenieACS:

```bash
curl -s http://127.0.0.1:7557/devices/ | python3 -m json.tool
```

### 4. Queue ADB and boot again

```bash
bash scripts/unlock-adb.sh
```

Then cold-boot once more, as prompted.

Why a second boot: the box only checks in at boot (its connection-request port
is closed and its periodic interval is 24 h). The task is delivered during that
check-in.

If the TV asks **"Allow USB debugging?"**, tick **Always allow** and press
**Allow**.

### 5. Confirm

```bash
adb devices -l
adb -s 192.168.10.2:5555 shell getprop ro.product.model
adb -s 192.168.10.2:5555 shell getprop ro.build.display.id
```

You should see `device`, the model, and the firmware string.

---

## Known quirks (read this if ADB does not open)

These were found the hard way and are already handled by `unlock-adb.sh`.

### The task queue gets blocked

On `JMSD200A`, these parameters return **9007 Invalid parameter value**:

- `Device.JioSTB.FOTA.Disable`
- `Device.JioSTB.FOTA.DowngradeEnable`
- `Device.JioSTB.FOTA.DowngradeValidityDate`
- `Device.JioSTB.USB.DebugValidityDate`

If they sit ahead of the ADB task, the queue stalls and ADB never turns on.
**Only queue `USBDebugging`.**

### GenieACS caches tasks at startup

Tasks added after the container started have been observed to disappear without
being delivered. Restart the container after queueing:

```bash
docker restart genieacs
```

### Only a boot triggers a check-in

`PeriodicInformInterval` is 86400 s, and the connection-request URL points at a
closed port (`:7547`). There is no way to poke the box — power-cycle it.

### This model forgets ADB

`JMSD200A` does not persist the TCP ADB flag across a boot without the ACS.
The clean home is unaffected. Re-run the cable procedure when you need ADB again.

---

## Manual fallback

If the wrapper fails, the raw steps are:

```bash
# list the box
curl -s http://127.0.0.1:7557/devices/ | python3 -m json.tool

# queue only the ADB task
curl -s -X POST "http://127.0.0.1:7557/devices/<DEVICE_ID>/tasks" \
  -H 'Content-Type: application/json' \
  -d '{"name":"setParameterValues","parameterValues":[["Device.JioSTB.USB.USBDebugging",true,"xsd:boolean"]]}'

# reload the queue
docker restart genieacs

# cold-boot the box, then
adb connect 192.168.10.2:5555
```

Inspect what the box actually received:

```bash
grep -n 'USBDebugging\|SetParameterValues\|Fault' \
  "vendor/STB-Comprehensive-Guide/Enable DeveloperOptions/tls/pass_front.log" | tail -30
```

GenieACS web UI: <http://127.0.0.1:3000> (`admin` / `admin`).
