# Notices and third-party credits

This project is a wrapper and a field guide. The hard parts were built by other
people, and their licences are kept with their code.

## STB-Comprehensive-Guide

- Source: <https://github.com/ramneet4002/STB-Comprehensive-Guide>
- Author: Romy
- Licence: MIT (see `vendor/STB-Comprehensive-Guide/LICENSE`)
- Vendored at commit `2c0d705` under `vendor/STB-Comprehensive-Guide/`

It packages the JFC-Group/Housekeeping-PoC work by **ak_0o7** and **Otus9051**,
including the TLS front-end, the DHCP/DNS helper and the ADB task scripts.

Local changes made in this repository (all small and documented in the commit
history):

- `tls/docker-compose.yml`: the GenieACS admin/API ports (`7547`, `7557`, `3000`)
  are bound to `127.0.0.1` instead of all interfaces.
- `eth_server.py`: the HTTP 204 captive portal binds to `192.168.10.1:80`
  instead of `0.0.0.0:80`, so it cannot clash with another local web server.
- The ADB task queueing was rewritten as `scripts/acs.py` so the Linux and
  Windows front-ends share the same safe logic (clear tasks, queue only
  `USBDebugging`).

## CleanYourTV

- Package: `com.gathin.tvhome`
- Author: gathin
- The APK is redistributed unmodified from the upstream guide above, which ships
  it under its MIT licence.

## GenieACS

- <https://genieacs.com/>
- Open-source TR-069/CWMP ACS, used here as the local server.
- Pulled as the Docker image `drumsergio/genieacs:1.2.13.2`; not vendored.

## MongoDB

- Pulled as `mongo:8.0`; not vendored.

## Trademarks

Jio, JioFiber, JioTV+, JioHotstar and related marks belong to Reliance
Industries Limited. Netflix, Prime Video, YouTube, SonyLIV, Zee5, Sun NXT and
Hoichoi belong to their respective owners. This project is unofficial and is
not affiliated with or endorsed by any of them.
