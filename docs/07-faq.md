# 7. FAQ

**Will Netflix / Prime / Hotstar / JioTV+ still work?**
Yes. No streaming app is touched. The cleanup only disables Jio's ad, analytics,
telemetry, diagnostics and update services.

**Does this root the box?**
No. Everything runs over ADB as the `shell` user. No `su`, no firmware changes.

**Does it survive a reboot?**
Yes. The launcher and the disabled packages are stored on the box and have been
verified across reboots on both tested models. ADB is the exception on
`JMSD200A` (see [06-models.md](06-models.md)).

**Do I need the laptop after setup?**
No. Only if you want ADB back on `JMSD200A`, or to change something later.

**Can I install new apps?**
Yes, through Jio Store — which the default cleanup keeps. This box has no Play
Store. If you ran `--strict`, Jio Store is disabled; re-enable it with
`adb shell pm enable com.jio.store`.

**Will an OTA update bring the ads back?**
The updaters are disabled and `ota_disable_automatic_update=1`. If an update
slips through, re-run `scripts/jio-ads-off.sh`.

**Why does the box need two cold boots?**
The first boot makes it check in, so we learn it exists and can queue a task.
The second boot delivers the task. The box has no way to be poked remotely.

**Why is the cable needed at all? Can it be done over Wi-Fi?**
The first unlock needs the box to talk to *our* server instead of Jio's. That
requires controlling DHCP and DNS, which means being the network it boots onto.
Afterwards, ADB over Wi-Fi works normally.

**Can I use a Raspberry Pi instead of a laptop?**
Yes, if it runs Docker and can do the DHCP/DNS/TLS part. The scripts assume
NetworkManager for the wired interface; you would set `192.168.10.1/24`
manually.

**Is this legal?**
It is your device. You are changing settings, not breaking DRM or redistributing
firmware. Local rules vary; this is not legal advice.

**Will Jio know?**
The box stops reporting telemetry. That is the point. Nothing here hides the
device from Jio's network or bypasses a subscription.

**The box is a different model. Will it work?**
Only `JMSC200A`, `JMSD200A` (tested) and likely `JMSK200A` (untested). Other
families use a different certificate chain. Check
[06-models.md](06-models.md) first.

**I broke something.**
Run `scripts/jio-restore-home.sh <ip>:5555`. If ADB is gone, do a factory reset
and start over. Nothing here is permanent.
