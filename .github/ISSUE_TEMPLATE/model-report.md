---
name: Model report
about: Report whether this worked on your Jio STB model
title: "[Model] "
labels: compatibility
---

Thanks for testing. This is how the compatibility table grows.

**Please do not paste your serial number, MAC address, device ID, Wi-Fi name or
LAN IPs.** The model and firmware strings are enough.

### Model and firmware

- Model (`ro.product.model` or Settings → About):
- Firmware (`ro.build.display.id`, e.g. `JioSTB-XXXX-25.1.9`):
- Android version:

### What happened

- [ ] The clean home works
- [ ] The ads are gone
- [ ] ADB worked
- [ ] ADB still works after a reboot
- [ ] A streaming app stopped working (which one?)

### Anything different you had to do?

<!-- e.g. a package name that did not exist, a different port, a parameter that faulted -->

### Logs

<!--
Paste the relevant lines only. Remove serials, MACs, IPs and Wi-Fi names first.
  vendor/STB-Comprehensive-Guide/Enable DeveloperOptions/eth_server.log
  vendor/STB-Comprehensive-Guide/Enable DeveloperOptions/tls/pass_front.log
  bash scripts/stb.sh doctor
-->
