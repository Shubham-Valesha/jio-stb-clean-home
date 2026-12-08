# 4. Troubleshooting

Work top to bottom. Most failures are in the first three rows.

| Symptom | Cause | Fix |
|---|---|---|
| `No wired Ethernet interface found` | no cable/adapter, or the port is named oddly | plug the cable, or run `IFACE=enp3s0 sudo bash scripts/setup-laptop.sh` |
| Setup dies at `docker compose pull` | no internet on the laptop | connect Wi-Fi and re-run |
| `does not have 192.168.10.1/24` | profile not active | `sudo nmcli connection up jio-stb-direct` |
| No DHCP lines after boot | cable in the wrong port, or box not power-cycled by the plug | check the LAN port, unplug power 5 s |
| DHCP works, no DNS line | firewall | `sudo ufw status`; re-run `setup-laptop.sh` |
| DNS works, no Inform in `pass_front.log` | box cached the old server, or TLS chain rejected | cold-boot again; check the log for `certificate` errors |
| `unlock-adb.sh` says no box checked in | the box never Informed | boot it while the stack is running |
| ADB port never opens | task missed the boot, or queue blocked | re-run `unlock-adb.sh` and boot again |
| `adb` says `unauthorized` | dialog not accepted | wake the TV, accept "Always allow" |
| `adb` says `offline` | stale transport | `adb kill-server && adb connect 192.168.10.2:5555` |
| `more than one device` | old Wi-Fi transport still listed | `adb disconnect <old-ip>:5555` |
| Home screen unchanged after cleanup | stock launcher still default | re-run `install-launcher.sh`, then reboot |
| Ads return after an update | OTA installed | re-run `jio-ads-off.sh`, check `ota_disable_automatic_update` |
| CleanYourTV not found by mDNS | box on a different network | use the box's IP: `adb connect <ip>:5555` |

---

## Reading the two logs

```bash
G="vendor/STB-Comprehensive-Guide/Enable DeveloperOptions"

# DHCP / DNS / captive portal
tail -f "$G/eth_server.log"

# what the box sent to the ACS and what it got back
tail -f "$G/tls/pass_front.log"
```

A healthy boot, in order:

```
DHCP Discover  →  Offer 192.168.10.2  →  ACK
HTTP 204 (connectivity check)
DNS acs.oss.jio.com → 192.168.10.1
TLS connect :8443
POST /ftacs-digest/ACS  (Inform)
```

A `9007 Invalid parameter value` fault means a bad parameter was queued. Delete
all tasks and queue only `USBDebugging` (`unlock-adb.sh` does this).

---

## Check the task queue directly

```bash
# all tasks, all boxes
curl -s http://127.0.0.1:7557/tasks/ | python3 -m json.tool

# faults
curl -s http://127.0.0.1:7557/faults/ | python3 -m json.tool
```

If the queue is empty after a boot and ADB is still closed, the task was
delivered but rejected — look for a fault entry, then check the parameter name
and type.

---

## Start over

```bash
sudo bash scripts/cleanup.sh
# replug the cable into the box, then
sudo bash scripts/setup-laptop.sh
sudo bash scripts/start-acs.sh
bash scripts/unlock-adb.sh
```

Re-running is safe. Nothing on the box is damaged by a failed attempt.
