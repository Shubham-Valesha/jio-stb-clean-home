# 5. Restore

Everything here is reversible. Pick the smallest option that does what you want.

---

## Keep the clean home, just undo the package blocks

```bash
bash scripts/jio-restore-home.sh <ip>:5555
```

This:

- reinstalls the stock Jio launcher for user 0 and makes it the home screen,
- re-enables every package the toolkit disabled (including Jio Store),
- clears the accessibility binding and screensaver override,
- sets `ota_disable_automatic_update` back to `0`.

CleanYourTV stays installed. Remove it if you want:

```bash
adb -s <ip>:5555 uninstall com.gathin.tvhome
```

---

## Undo one package only

```bash
adb -s <ip>:5555 shell pm enable com.jio.store
```

---

## Put the laptop back

```bash
sudo bash scripts/cleanup.sh
```

Stops the stack, removes the firewall rule, deletes the `jio-stb-direct`
profile, and re-activates whatever wired profile was active before.

If you only want to stop the server:

```bash
sudo bash scripts/stop-acs.sh
```

---

## Factory reset

A pin-hole reset wipes `/data`: the clean home, the disabled packages and ADB all
go away. It also removes the user's streaming-app logins.

After a reset, just run the procedure again from `START-HERE.md`.

---

## What is *not* changed

- Firmware and bootloader — untouched.
- The system partition — the stock launcher APK is still there, only uninstalled
  for user 0.
- Your Wi-Fi credentials on the box.
- Your streaming-app accounts.
