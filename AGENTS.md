# AGENTS.md — instructions for the coding agent

You are helping a non-expert turn a **JioFiber set-top box** into an ad-free box
with the **CleanYourTV** launcher, using a laptop and one LAN cable.

Read this whole file before running anything. Then follow
`README.md` step by step.

---

## Hard rules

1. **Never print, log, or commit personal data.** That includes Wi-Fi names and
   passwords, serial numbers, MAC addresses, device IDs, public IPs, and the
   user's LAN addresses. Refer to them as `<box>`, `<router>`, `<wifi>`.
2. **Never ask for or store a Wi-Fi password in a file.** If you must read one
   from NetworkManager, read it into a variable and never echo it.
3. **Ask before anything destructive**: uninstalling an app, disabling a package
   not on the list below, factory reset, `adb reboot`, or deleting a
   NetworkManager profile you did not create.
4. **Do not modify firmware, bootloader, or recovery.** This procedure does not
   need it.
5. **Keep every streaming app enabled.** If a command would disable one, stop.
6. **Verify each step** before moving on. A command that returned is not proof.
7. **Use the user's terminal for `sudo`.** Do not assume passwordless sudo and do
   not try to work around a password prompt.

---

## What "done" means

- The box boots to **CleanYourTV**, with no Jio launcher and no ads.
- These services are disabled for user 0 (see `scripts/jio-ads-off.sh`):
  `com.jio.stbadservice`, `com.jio.bioscopecontentservice`,
  `com.jio.systemstats`, `com.rjil.podlogservice`, `com.jio.adc.aka`,
  `com.jio.adc.embedded`, `com.jio.backgroundscheduler`,
  `com.jio.stb.remotediagnose`, `com.jio.stb.bot`, `com.jio.screensaver`,
  `com.jio.httpupdate`, `com.jio.usbupdate`.
- `ota_disable_automatic_update=1`.
- JioTV+, Live TV, Netflix, Prime Video, Hotstar, Sun NXT, the remote, casting
  and Settings all still open.
- The laptop's networking is restored (`scripts/cleanup.sh`) and the cable is
  back on the router.

`--strict` additionally disables Jio Store and the Jio promo apps. Only use it if
the user explicitly asks, and warn that **the box has no Play Store**, so Jio
Store is the only way to install apps.

---

## Windows

On Windows, use `windows/stb.ps1` for every step. Do not ask the user to install
Git Bash, WSL or a live USB — the native port does the same work.

| Linux | Windows |
|---|---|
| `bash scripts/doctor.sh` | `.\windows\stb.ps1 doctor` |
| `sudo bash scripts/setup-laptop.sh` | `.\windows\stb.ps1 setup` |
| `sudo bash scripts/start-acs.sh` | `.\windows\stb.ps1 start` |
| `bash scripts/unlock-adb.sh` | `.\windows\stb.ps1 unlock` |
| `bash scripts/jio-clean-home.sh` | `.\windows\stb.ps1 clean` |
| `bash scripts/jio-restore-home.sh` | `.\windows\stb.ps1 restore` |
| `sudo bash scripts/cleanup.sh` | `.\windows\stb.ps1 cleanup` |

`setup` and `cleanup` ask for administrator rights. Docker Desktop must be in
**Linux container** mode. The helper must run as a normal Windows process on the
physical adapter; WSL2 NAT cannot serve DHCP/DNS to the box.

To check the port without hardware, run `.\windows\stb.ps1 doctor` and
`.\windows\tests\queue-test.ps1` (mock GenieACS, no Docker or box needed). CI
runs both on `windows-latest`.

---

## The procedure

Run from the repo root. Every command is on the laptop.

### 1. Prepare the laptop

```bash
sudo bash scripts/setup-laptop.sh
```

- Detects the wired interface automatically (`IFACE=enpXsY` overrides it).
- Installs `docker`, `adb`, `python-pycryptodome` if missing.
- Pulls the ACS images **before** switching the cable to the lab address.
- Creates a NetworkManager profile `jio-stb-direct` with `192.168.10.1/24`,
  `never-default`, autoconnect off.

If the laptop has no Wi-Fi, the pull must happen before the switch — the script
already does this. Do not reorder it.

### 2. Start the local ACS

```bash
sudo bash scripts/start-acs.sh
```

Starts GenieACS + MongoDB in Docker, then `eth_server.py` (DHCP, DNS, captive
portal) which itself starts `pass_front.py` (TLS on 8443/9443).

Check: `curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:7557/devices/`
returns `200`.

### 3. Cold-boot the box

Ask the user to **unplug the power plug, wait 5 seconds, plug it back in**.
Standby on the remote is not enough.

Check the log for a DHCP lease and DNS resolution:

```bash
tail -n 40 "vendor/STB-Comprehensive-Guide/Enable DeveloperOptions/eth_server.log"
```

Then confirm the box registered:

```bash
curl -s http://127.0.0.1:7557/devices/ | python3 -m json.tool
```

### 4. Enable ADB

```bash
bash scripts/unlock-adb.sh
```

This is where most attempts fail. The script already encodes the workarounds:

- It **deletes every queued task** for the box first. On `JMSD200A`, parameters
  `Device.JioSTB.FOTA.*` and `Device.JioSTB.USB.DebugValidityDate` fault with
  **9007 (Invalid parameter value)** and block the rest of the queue.
- It queues **only** `Device.JioSTB.USB.USBDebugging = true`.
- It **restarts the `genieacs` container** so the CWMP process reloads the queue.
  GenieACS caches tasks at startup; tasks added afterwards have been observed to
  vanish without being delivered.
- It then asks for a **second cold boot**. The box's connection-request port
  (7547) is closed and its periodic Inform interval is 24 h, so boot is the only
  reliable trigger.

If ADB still does not open:

1. Confirm the task is gone from `/tasks/` after the boot (it means it was
   delivered).
2. Check `tls/pass_front.log` for a `SetParameterValues` request containing
   `USBDebugging`.
3. Cold-boot once more. Do not queue extra parameters "to be safe".

### 5. Clean the box

```bash
bash scripts/jio-clean-home.sh 192.168.10.2:5555
```

Runs `install-launcher.sh` (CleanYourTV, home, Home-key guard, clock screensaver,
stock launcher removed for user 0) and `jio-ads-off.sh` (packages + OTA freeze).

Verify:

```bash
adb -s 192.168.10.2:5555 shell getprop ro.product.model
adb -s 192.168.10.2:5555 shell 'pm list packages -d' | wc -l
adb -s 192.168.10.2:5555 shell 'cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME'
```

The last command must resolve to `com.gathin.tvhome/.MainActivity`.

### 6. Restore the laptop and move the cable

```bash
sudo bash scripts/cleanup.sh
```

Stops the stack, removes the ufw rule, deletes `jio-stb-direct`, and
re-activates the profile that was active before.

---

## Model behaviour

| Model | Notes |
|---|---|
| `JMSC200A` | Tested, firmware `25.1.23`. Clean result is persistent. ADB works while the ACS is reachable at boot. |
| `JMSD200A` | Tested, firmware `25.1.9`. Same result, but **ADB does not survive a boot without the ACS**. Re-run the cable procedure to get it back. Also rejects the FOTA/validity parameters with 9007. |
| `JMSK200A` | Listed as supported upstream, **not tested**. Expect the `JMSC200A` path. |
| JHS / other families | Different certificate chain. **Stop** and tell the user it is unsupported. |

Identify the model before starting:

```bash
adb shell getprop ro.product.model
adb shell getprop ro.build.display.id
```

Before ADB exists, the model is printed on the box or in Settings → About.

---

## After ADB is gone

If the box reboots without the ACS, ADB closes. That is normal and does **not**
affect the clean home. Do not re-run the cleanup scripts to "fix" it.

To restore ADB later: plug the cable back into the laptop, run
`scripts/setup-laptop.sh`, `scripts/start-acs.sh`, `scripts/unlock-adb.sh`,
cold-boot, then `scripts/cleanup.sh`.

---

## Rollback

```bash
bash scripts/jio-restore-home.sh <ip>:5555
```

Restores the stock launcher, re-enables all packages, and unfreezes OTA.
A factory reset also undoes everything, but wipes the user's apps and logins.

---

## Communication

- One physical action at a time. Wait for the user to confirm before continuing.
- Say what you are about to run and why, in plain language.
- When a step is slow (Docker pull, boot), say so instead of going quiet.
- Report the model and firmware you detected, but never the serial or device ID.
- If you are unsure whether a package is safe to disable, leave it enabled.
