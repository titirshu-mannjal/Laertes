# Heat and power protection — 6 December 2026

On the ASUS TUF Gaming F15 FX507ZE with Intel i5-12450H, Arch's signed
`thermald` 2:2.5.13-1 is installed and its packaged service is enabled/running.
It runs `--systemd --dbus-enable --adaptive`, with no custom thermal XML,
temperature target, voltage setting, fan curve or permanent power cap added.
ASUS firmware fan management, asusd and power-profiles-daemon remain in use.
Do not add competing TLP, auto-cpufreq or fan-control services blindly.

Performance mode remains selected for AC and battery. Turbo remains enabled,
Intel max_perf_pct is 100, and the CPU's observed PL1/PL2 remain 90/115 W before
and after installation. The NVIDIA default power limit reports 60 W; the driver
does not expose its current power limit. These are observations, not settings
to copy to another laptop. No GPU limit was changed.

Thermal management can reduce power/speed when cooling requires it. Preserving
unlimited performance during overheating would defeat protection. No benchmark
or long-term performance equivalence is claimed. thermald manages supported
Intel thermal controls; it does not protect every motherboard component or
replace firmware/hardware emergency protection. Kernel thermal monitoring was
enabled, and the ACPI critical trip was exposed at 100°C. No trip was triggered.

## Apply on another laptop

First inspect its CPU, existing thermal services and vendor guidance. thermald
is not a universal laptop requirement, especially on AMD or unsupported systems.
On a supported Intel target, after reviewing its normal Arch update plan:

```bash
sudo pacman -Syu --needed thermald
sudo systemctl enable --now thermald.service
systemctl status thermald.service --no-pager
journalctl -u thermald -b --no-pager
sensors
```

Keep the target's own power profile and factory limits. Confirm supported
sensors, normal logs and performance settings after installation and reboot.
If it misbehaves, `sudo systemctl disable --now thermald.service` disables this
added service; retain firmware/kernel protection and investigate the logs.
The general desktop restore script intentionally does not enable hardware
services on an unknown target.

## Electrical protection needs hardware

Software cannot interrupt a mains surge before it reaches the charger, or
predict an I/O controller failure. The reported repair does not establish
whether voltage, temperature, a peripheral, or a component fault caused it.
Battery/USB voltage readings from sensors are not mains-voltage protection.

For recurring voltage fluctuations, use a properly grounded line-interactive
UPS with AVR and surge protection, rated in watts for the laptop adapter plus
connected monitor/peripherals, with headroom. A plain power strip is insufficient.
Have an electrician check the outlet/earthing and have the repairer check the
original correctly rated ASUS adapter, DC input, repaired board and suspect
USB-C dock/cables. Those checks matter more than another Linux daemon.
Keep vents clear on a hard surface and have abnormal fan/heat behavior serviced.
No BIOS flash was attempted after the repair; firmware suitability needs the
exact board/model and ASUS support guidance.

## Security checks and practical limits

The service package integrity check reported 22 files, zero altered. Its D-Bus
policy permits control only by root; ordinary-user introspection was denied,
as intended. No remote listener, web dashboard, sudo exception or authentication
change was added. At the observation time, the only TCP listener was Codex on
127.0.0.1; DHCPv6 used its link-local UDP socket. sshd and nftables services were
disabled; no inbound firewall is claimed. Recheck after installing network apps.
No full OS security audit, stress test, electrical test or failure diagnosis was
performed. No software setup can guarantee against permanent hardware damage.

## Sources read

- [Intel thermal daemon](https://github.com/intel/thermal_daemon): Intel thermal
  control, adaptive platform support and power/performance behavior.
- [Upstream service](https://raw.githubusercontent.com/intel/thermal_daemon/master/data/thermald.service.in):
  packaged adaptive service pattern; the installed Arch unit was also inspected.
- [Linux thermal framework](https://cdn.kernel.org/doc/html/latest/driver-api/thermal/sysfs-api.html):
  critical-trip handling and shutdown.
- [ASUS controls](https://opengamingcollective.github.io/asusctl/usage/asusctl.html):
  firmware-linked fan and platform profiles.
- [ASUS overheating guidance](https://www.asus.com/support/faq/1015064/): ventilation,
  fan and servicing guidance; its Windows-specific steps were not applied.
- [Schneider Electric AVR explanation](https://www.se.com/uk/en/faqs/FA158913/):
  external voltage regulation, distinct from software thermal management.
