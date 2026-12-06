# Incident 01: Site down (connection refused)

**Priority:** P1 (website not reachable)

## Symptom
Browser showed "This site can't be reached". `curl -I http://localhost` returned "Failed to connect ... port 80".

## Simulation
`sudo systemctl stop httpd`

## Diagnosis
1. `curl -I http://localhost` -> connection failed
2. `systemctl status httpd` -> inactive (dead)
3. `ss -tlnp | grep ':80 '` -> nothing listening
4. `journalctl -u httpd` -> service was stopped
5. `systemctl is-active mysqld php-fpm` and `firewall-cmd --list-services` -> both fine

1.root@rhel:~# curl -I http://localhost
HTTP/1.1 200 OK
Date: Sun, 06 Dec 2026 09:01:57 GMT
Server: Apache/2.4.63 (Red Hat Enterprise Linux)
X-Powered-By: PHP/8.3.37
Link: <http://192.168.118.130/index.php?rest_route=/>; rel="https://api.w.org/"
Content-Type: text/html; charset=UTF-8

2.root@rhel:~# systemctl status httpd
○ httpd.service - The Apache HTTP Server
     Loaded: loaded (/usr/lib/systemd/system/httpd.service; ena>
    Drop-In: /etc/systemd/system/httpd.service.d
             └─override.conf, php-fpm.conf
     Active: inactive (dead) since Sun 2026-12-06 14:33:47 IST;>
   Duration: 3min 25.275s
 Invocation: c0675d70df9e409d9af31b3b395393be
       Docs: man:httpd.service(8)
    Process: 8290 ExecStart=/usr/sbin/httpd $OPTIONS -DFOREGROU>
   Main PID: 8290 (code=exited, status=0/SUCCESS)
     Status: "Total requests: 1; Idle/Busy workers 100/0;Reques>
   Mem peak: 14.7M
        CPU: 359ms

3.root@rhel:~# ss -tlnp | grep ':80 '
root@rhel:~# 

4.root@rhel:~# journalctl -u httpd
Dec 06 14:20:36 rhel systemd[1]: Starting httpd.service - The Apache HTTP Server...
Dec 06 14:20:36 rhel (httpd)[1217]: httpd.service: Referenced but unset environment variable evaluates to an empty string: OPTIONS
Dec 06 14:20:51 rhel httpd[1217]: AH00558: httpd: Could not reliably determine the server's fully qualified domain name, using fe80::20c:29ff:fe1a:e82e%ens160. Set >
Dec 06 14:21:02 rhel systemd[1]: Started httpd.service - The Apache HTTP Server.
Dec 06 14:21:02 rhel httpd[1217]: Server configured, listening on: port 80
Dec 06 14:22:06 rhel systemd[1]: Stopping httpd.service - The Apache HTTP Server...
Dec 06 14:22:07 rhel systemd[1]: httpd.service: Deactivated successfully.
Dec 06 14:22:07 rhel systemd[1]: Stopped httpd.service - The Apache HTTP Server.

5.root@rhel:~# systemctl is-active mysqld php-fpm
active
active

6.root@rhel:~# firewall-cmd --list-services
cockpit dhcpv6-client http ssh


## Root cause
The Apache (httpd) service was stopped, so nothing was listening on port 80.

## Fix
`sudo systemctl start httpd`, then verified with `curl -I http://localhost` (200 OK).

## Prevention
- `systemctl is-enabled httpd` -> enabled (starts at boot)
- Added `Restart=on-failure` and `RestartSec=5` with `systemctl edit httpd`
- Tested with `systemctl kill -s SIGKILL httpd`; the service came back active
