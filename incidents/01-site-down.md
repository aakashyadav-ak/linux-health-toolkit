# Incident 01: Site down (connection refused)

| | |
|---|---|
| **Priority** | P1 (website not reachable) |
| **Server** | RHEL 10, Apache 2.4.63, PHP 8.3, MySQL 8.4 |
| **Affected service** | `httpd` |
| **Result** | Site restored. Apache now restarts itself after a crash. |

## 1. Symptom

The ticket says: "website is not opening". The browser shows "This site can't be reached". From the server, `curl` cannot connect to port 80.

## 2. Baseline (before breaking anything)

Everything works first, so I can compare later.

```bash
curl -I http://localhost
systemctl is-active httpd php-fpm mysqld
```

```
HTTP/1.1 200 OK
Date: Sun, 06 Dec 2026 09:01:57 GMT
Server: Apache/2.4.63 (Red Hat Enterprise Linux)
X-Powered-By: PHP/8.3.37
Link: <http://192.168.118.130/index.php?rest_route=/>; rel="https://api.w.org/"
Content-Type: text/html; charset=UTF-8
```

## 3. How I caused the incident

```bash
sudo systemctl stop httpd
```

`stop` is a normal, clean shutdown of the service. Nothing is listening on port 80 after that.

## 4. Diagnosis (in order)

**Step 1: Test the site from the server**

```bash
curl -I http://localhost
```

Result: `curl: (7) Failed to connect to localhost port 80 ... Couldn't connect to server`.
"Failed to connect" (not a timeout) means nothing is listening on the port.
<!-- replace this line with your own output from the failed curl -->

**Step 2: Check the service**

```bash
systemctl status httpd
```

```
○ httpd.service - The Apache HTTP Server
     Loaded: loaded (/usr/lib/systemd/system/httpd.service; enabled; ...)
    Drop-In: /etc/systemd/system/httpd.service.d
             └─override.conf, php-fpm.conf
     Active: inactive (dead) since Sun 2026-12-06 14:33:47 IST; ...
   Duration: 3min 25.275s
       Docs: man:httpd.service(8)
    Process: 8290 ExecStart=/usr/sbin/httpd $OPTIONS -DFOREGROUND (code=exited, status=0/SUCCESS)
   Main PID: 8290 (code=exited, status=0/SUCCESS)
```

`inactive (dead)` and `status=0/SUCCESS` mean the service was stopped normally. It did not crash.

**Step 3: Check the port**

```bash
ss -tlnp | grep ':80 '
```

Result: no output. Nothing is listening on port 80.

**Step 4: Check the logs**

```bash
journalctl -u httpd -n 10 --no-pager
```

```
Dec 06 14:22:06 rhel systemd[1]: Stopping httpd.service - The Apache HTTP Server...
Dec 06 14:22:07 rhel systemd[1]: httpd.service: Deactivated successfully.
Dec 06 14:22:07 rhel systemd[1]: Stopped httpd.service - The Apache HTTP Server.
```

The log shows a clean stop, not an error.

**Step 5: Rule out other causes**

```bash
systemctl is-active mysqld php-fpm
firewall-cmd --list-services
```

```
active
active
cockpit dhcpv6-client http ssh
```

The database and PHP-FPM are running, and the firewall allows `http`. Only Apache is stopped.

## 5. Root cause

The Apache (`httpd`) service was stopped, so nothing was listening on port 80.

## 6. Fix

```bash
sudo systemctl start httpd
systemctl is-active httpd
curl -I http://localhost
```

```
active
HTTP/1.1 200 OK
```

## 7. Prevention

### 7.1 Make sure Apache starts at boot

```bash
systemctl is-enabled httpd
```

```
enabled
```

If it says `disabled`, run `sudo systemctl enable httpd`.

### 7.2 Make systemd restart Apache after a crash

I created a drop-in file. A drop-in changes one service setting without editing the original unit file in `/usr/lib/systemd/system/`.

```bash
sudo mkdir -p /etc/systemd/system/httpd.service.d
sudo vim /etc/systemd/system/httpd.service.d/override.conf
```

Content of `override.conf`:

```
[Service]
Restart=on-failure
RestartSec=5
```

- `Restart=on-failure`: restart the service if it exits with an error or is killed by a signal.
- `RestartSec=5`: wait 5 seconds before the restart.

(`sudo systemctl edit httpd` also works, but you must type the lines **above** the "Anything below this line will be discarded" marker, or it says the new contents are empty.)

**Because I edited the file by hand, systemd must be told to re-read it:**

```bash
sudo systemctl daemon-reload
```

Check that systemd loaded the setting:

```bash
systemctl cat httpd | tail -8
systemctl show httpd -p Restart -p RestartUSec
```

```
Restart=on-failure
RestartUSec=5s
```

### 7.3 Test the automatic restart

`systemctl stop` is a normal stop, so systemd will **not** restart the service. To test the restart, simulate a crash:

```bash
sudo systemctl kill -s SIGKILL httpd
sleep 8
systemctl is-active httpd
systemctl status httpd --no-pager | head -5
```

```
active
```

The service came back by itself after about 5 seconds.

## 8. What I learned

- "Connection refused" means nothing is listening. "Timeout" usually means a firewall is dropping packets.
- Check in order: service, port, logs, then the other dependencies (database, PHP, firewall).
- `daemon-reload` is needed after editing a unit file or drop-in by hand.
- `Restart=on-failure` does not restart a service that an admin stopped on purpose.
- Harmless warning seen in the logs: `AH00558: Could not reliably determine the server's fully qualified domain name`. It can be removed by setting `ServerName` in `/etc/httpd/conf/httpd.conf`.
