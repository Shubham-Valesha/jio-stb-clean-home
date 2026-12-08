# 3. Clean home and ad removal

```bash
bash scripts/jio-clean-home.sh 192.168.10.2:5555
```

This runs two scripts in order. You can also run them separately.

---

## `install-launcher.sh`

Installs **CleanYourTV** (`com.gathin.tvhome`) and makes it the home screen.

| Action | Detail |
|---|---|
| Install APK | `adb install -r vendor/.../app-release.apk` |
| Set as home | `cmd package set-home-activity --user 0 com.gathin.tvhome/.MainActivity` |
| Home-key guard | enables `com.gathin.tvhome/.HomeKeyService` accessibility service |
| Screensaver | `ClockDream` — a minimal clock instead of Jio's promo screensaver |
| Stock launcher | `pm uninstall --user 0 com.iwedia.ui.rjio.launcher.reliance` |

`--user 0` means it is removed **for the current user only**. The APK stays in
the system partition, so `jio-restore-home.sh` can restore it.

---

## `jio-ads-off.sh`

### Default (recommended)

Disables the ad, analytics, telemetry, diagnostics and OTA services:

| Package | What it is |
|---|---|
| `com.jio.stbadservice` | ad service |
| `com.jio.bioscopecontentservice` | promo content |
| `com.jio.systemstats` | telemetry |
| `com.rjil.podlogservice` | telemetry |
| `com.jio.adc.aka`, `com.jio.adc.embedded` | analytics |
| `com.jio.backgroundscheduler` | telemetry scheduler |
| `com.jio.stb.remotediagnose` | remote diagnostics |
| `com.jio.stb.bot` | promo bot |
| `com.jio.screensaver` | Jio screensaver (replaced by ClockDream) |
| `com.jio.httpupdate`, `com.jio.usbupdate` | OTA updaters |

Plus `settings put global ota_disable_automatic_update 1`.

### `--strict`

Also disables:

| Package | What it is |
|---|---|
| `com.jio.store` | the app store |
| `com.jio.media.jionewsstb` | Jio News |
| `com.jio.jiocloudpc` | cloud PC promo |
| `com.jiostb.jiogames`, `com.aksys.jiogamepad` | games and gamepad promo |

> **This box has no Play Store.** With `--strict`, you cannot install new apps.
> Existing apps keep working. Use `--strict` only if you are sure.

---

## Verify

```bash
T=192.168.10.2:5555

# home must be CleanYourTV
adb -s $T shell 'cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME'

# count of disabled packages
adb -s $T shell 'pm list packages -d' | wc -l

# OTA freeze
adb -s $T shell 'settings get global ota_disable_automatic_update'   # 1

# streaming apps still installed
adb -s $T shell 'pm list packages' | grep -E 'netflix|jiotvplus|livetv|hotstar|prime|sunnxt'
```

Then reboot and watch it land on the clean home.

---

## Reboot persistence

The changes live in `/data` and in the package manager. They survive reboots on
both tested models. Nothing on the laptop is required after this point.

The one exception is ADB itself on `JMSD200A` — see
[06-models.md](06-models.md).
