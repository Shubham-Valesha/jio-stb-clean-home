# 6. Models

## Tested

| Model | Android | Firmware tested | Result | ADB persistence |
|---|---|---|---|---|
| `JMSC200A` | 11 | `25.1.23` | clean home, ads off, all apps working | works while the local ACS is reachable at boot |
| `JMSD200A` | 11 | `25.1.9`  | clean home, ads off, all apps working | does **not** survive a boot without the ACS |

### `JMSC200A`

- The straightforward path. `USBDebugging=true` is accepted without complaints.
- ADB over Wi-Fi works after the box joins the LAN.
- Treats the FOTA/validity parameters normally.

### `JMSD200A`

- Rejects these with **9007 Invalid parameter value**:
  `Device.JioSTB.FOTA.Disable`, `Device.JioSTB.FOTA.DowngradeEnable`,
  `Device.JioSTB.FOTA.DowngradeValidityDate`, `Device.JioSTB.USB.DebugValidityDate`.
- Queue **only** `USBDebugging`, otherwise the queue stalls.
- ADB over TCP is not persisted. After a reboot without the ACS, port 5555 is
  closed. The clean home is unaffected.
- To get ADB back: cable to the laptop, `setup-laptop.sh`, `start-acs.sh`,
  `unlock-adb.sh`, cold boot, then `cleanup.sh`.

## Untested

| Model | Status |
|---|---|
| `JMSK200A` | listed as supported by the upstream guide; expect the `JMSC200A` path |
| JHS-series and other Jio boxes | **unsupported** — different certificate chain |

## Identify the box

Before ADB:

- Settings → About → Model, or the label on the bottom.
- Firmware looks like `JioSTB-<MODEL>-<version>`.

After ADB:

```bash
adb -s <ip>:5555 shell getprop ro.product.model
adb -s <ip>:5555 shell getprop ro.build.display.id
adb -s <ip>:5555 shell getprop ro.build.version.release
adb -s <ip>:5555 shell getprop ro.build.version.security_patch
```

## Common to all supported models

- Android 11 / AOSP with Jio services.
- No Google Play Store. Jio Store is the only installer.
- TR-069 client pointed at `acs.oss.jio.com`.
- ADB over TCP is gated by `Device.JioSTB.USB.USBDebugging`.
