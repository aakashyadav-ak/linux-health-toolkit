# RHEL Web Hosting and Incident Troubleshooting Lab

A WordPress site hosted on RHEL 10 with Apache, PHP-FPM, and MySQL 8.4, built to practice what a Linux support engineer does: keep a web application running, find the cause when it breaks, and document the fix.

**Author:** Aakash Yadav | [GitHub](https://github.com/aakashyadav-ak)

## What this project shows

- Hosting a real web application on RHEL with Apache, PHP-FPM, and MySQL
- LVM storage for the web root, with room to extend it live
- firewalld and SELinux kept enabled (Enforcing), not disabled
- Reading logs and troubleshooting step by step: service, port, firewall, SELinux, logs, config, disk
- Writing short incident reports with symptom, diagnosis, root cause, and fix
- Basic monitoring with a health check script run by a systemd timer

## Architecture

```
  Browser
     |
     |  port 80 (firewalld allows http)
     v
+------------------------------------------------+
| RHEL 10 VM (SELinux Enforcing)                 |
|                                                |
|  Apache (httpd) --> PHP-FPM --> MySQL 8.4      |
|        |                         (127.0.0.1)   |
|  WordPress files                               |
|  /var/www on LVM volume (vg_web / lv_www)      |
|                                                |
|  health_check.sh + systemd timer (hourly)      |
+------------------------------------------------+
```

## Tech stack

| Tool | Purpose |
|---|---|
| RHEL 10 on VMware Workstation | Server operating system |
| Apache (httpd) | Web server |
| PHP-FPM, php-mysqlnd | Runs WordPress code |
| MySQL 8.4 (`mysqld`) | Database |
| WordPress | The web application |
| LVM, XFS | Storage for `/var/www` |
| firewalld | Firewall |
| SELinux | Mandatory access control |
| systemd timer, Bash | Hourly health check |
| `journalctl`, `ss`, `curl`, `ausearch` | Troubleshooting tools |

## Repository structure

```
.
├── README.md
├── docs/
│   └── 01-setup.md          full setup steps and the problems I hit
├── scripts/
│   └── health_check.sh      disk, memory, load, failed services, SSH failures
├── systemd/
│   ├── health-check.service
│   └── health-check.timer   runs the health check every hour
├── incidents/               one report per incident
└── screenshots/
```

## Setup

The full steps, commands, and expected output are in [docs/01-setup.md](docs/01-setup.md).

Summary:
1. Install Apache, PHP-FPM, and MySQL 8.4; open http in firewalld.
2. Create the WordPress database and a limited database user. MySQL listens on `127.0.0.1` only.
3. Move `/var/www` onto its own LVM volume and mount it with `/etc/fstab`.
4. Install WordPress and set the correct SELinux labels.
5. Allow Apache to reach the database with `setsebool -P httpd_can_network_connect_db 1`.

## Monitoring

`scripts/health_check.sh` reports disk, memory, load, failed services, and failed SSH logins. It writes alerts to `/var/log/toolkit/alerts.log` when disk usage is high or a service has failed. A systemd timer runs it every hour.

## Incidents

Each incident has its own report in `incidents/` with: symptom, commands used, root cause, fix, and how to prevent it.

| # | Incident | Main skill | Status |
|---|---|---|---|
| 1 | Site down (connection refused) | systemd, ports | Planned |
| 2 | Site times out while Apache is running | firewalld | Planned |
| 3 | 403 Forbidden | SELinux labels, permissions | Planned |
| 4 | Database connection error | MySQL service, credentials, logs | Planned |
| 5 | Disk full on /var/www | LVM, extend a live volume | Planned |
| 6 | HTTP 500 after a config change | Reading `error_log` | Planned |

Update the status column as each report is added.

## Troubleshooting order I follow

1. Is the service running? (`systemctl status`)
2. Is it listening on the right port? (`ss -tlnp`)
3. Can the client reach it? (`firewall-cmd --list-all`, `curl`)
4. What do the logs say? (`error_log`, `journalctl`)
5. Is SELinux blocking it? (`ausearch -m avc -ts recent`)
6. Is the configuration correct? (`httpd -t`, config files)
7. Is there free disk space? (`df -h`)

## Screenshots

Add screenshots to the `screenshots/` folder, then remove the comment marks around the lines below.


![WordPress site running](screenshots/01-site.png)
![LVM volume for /var/www](screenshots/02-lvm.png)
![Hourly health check timer](screenshots/03-timer.png)


## What I learned

- A running service does not always mean a reachable site: the firewall, SELinux, or the database can still block it.
- SELinux booleans and labels fix many "access denied" problems without turning SELinux off.
- Putting the web root on LVM makes it possible to fix a full disk without downtime.
- Short, honest incident notes are as important as the fix itself.

## Notes

- This is a learning lab on virtual machines, not a production server.
- Passwords and private keys are never stored in this repository.



