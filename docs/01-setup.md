# 01 - Setup: WordPress on RHEL 10 (Apache, PHP-FPM, MySQL 8.4, LVM)

This document records how I built the lab server. Every incident in this repo starts from this working setup.

> Passwords are not stored in this repo. `<DB_PASSWORD>` and `<VM_IP>` are placeholders.

## 1. Lab environment

| Item | Value |
|---|---|
| Hypervisor | VMware Workstation |
| OS | RHEL 10 |
| RAM | 2 GB or more |
| Disks | 1 system disk + 1 extra 5 GB disk (for LVM) |
| SELinux | Enforcing |
| Firewall | firewalld (http allowed) |
| Web server | Apache (httpd) |
| PHP | PHP-FPM with `php-mysqlnd` |
| Database | MySQL 8.4 (`mysql8.4-server`, service `mysqld`) |
| Application | WordPress |

MariaDB and MySQL cannot be installed on the same host, so only MySQL is used.

## 2. Pre-checks

```bash
cat /etc/redhat-release
free -h
lsblk
sudo dnf repolist
getenforce
systemctl is-active firewalld
rpm -q mariadb-server mysql8.4-server
ip -br a
```

What I checked: RHEL 10, enough RAM, the extra disk is visible in `lsblk`, repositories work, SELinux is `Enforcing`, firewalld is `active`, and MariaDB is not installed.

## 3. Install the packages and open the firewall

```bash
sudo dnf install -y httpd mysql8.4-server php php-fpm php-mysqlnd php-gd php-xml php-mbstring policycoreutils-python-utils
sudo systemctl enable --now httpd php-fpm mysqld
sudo firewall-cmd --permanent --add-service=http
sudo firewall-cmd --reload
curl -I http://localhost
```

- `enable --now` starts the service now and at every boot.
- A `403 Forbidden` before WordPress is installed is normal. Apache has no site files yet and shows the default test page.

## 4. Secure MySQL and create the WordPress database

```bash
sudo mysql_secure_installation
sudo mysql -u root -p
```

```sql
CREATE DATABASE wordpress CHARACTER SET utf8mb4;
CREATE USER 'wpuser'@'localhost' IDENTIFIED BY '<DB_PASSWORD>';
GRANT ALL PRIVILEGES ON wordpress.* TO 'wpuser'@'localhost';
FLUSH PRIVILEGES;
EXIT;
```

Check the new user can log in:

```bash
mysql -u wpuser -p wordpress -e "SHOW TABLES;"
```

Make MySQL listen only on the local machine. In `/etc/my.cnf.d/mysql-server.cnf`, under `[mysqld]`, add:

```
bind-address=127.0.0.1
```

```bash
sudo systemctl restart mysqld
sudo ss -tlnp | grep -E ':80 |:3306'
```

Expected: Apache listens on port 80 for all addresses, and MySQL listens on `127.0.0.1:3306` only.

## 5. Put /var/www on its own LVM volume

The volume is 3 GB on purpose. About 2 GB stays free in the volume group so I can extend it live in the disk-full incident.

```bash
sudo pvcreate /dev/sdb
sudo vgcreate vg_web /dev/sdb
sudo lvcreate -L 3G -n lv_www vg_web
sudo mkfs.xfs /dev/vg_web/lv_www
sudo vgs
```

Copy the existing web files onto the new volume:

```bash
sudo systemctl stop httpd
sudo mkdir /mnt/www_tmp
sudo mount /dev/vg_web/lv_www /mnt/www_tmp
sudo cp -a /var/www/. /mnt/www_tmp/
sudo umount /mnt/www_tmp
```

Add this line at the bottom of `/etc/fstab`:

```
/dev/mapper/vg_web-lv_www  /var/www  xfs  defaults  0 0
```

Mount it and fix the SELinux labels:

```bash
sudo systemctl daemon-reload
sudo mount -a
sudo restorecon -Rv /var/www
df -h /var/www
sudo systemctl start httpd
```

`restorecon` resets SELinux labels to the defaults. It is needed after mounting a new filesystem over `/var/www`.

## 6. Install WordPress

```bash
cd /tmp
curl -LO https://wordpress.org/latest.tar.gz
tar xzf latest.tar.gz
sudo cp -a wordpress/. /var/www/html/
sudo chown -R apache:apache /var/www/html
```

Allow WordPress to write uploads (this is an SELinux label, not only a permission):

```bash
sudo semanage fcontext -a -t httpd_sys_rw_content_t "/var/www/html/wp-content(/.*)?"
sudo restorecon -Rv /var/www/html/wp-content
```

Create and edit the config file:

```bash
sudo cp /var/www/html/wp-config-sample.php /var/www/html/wp-config.php
sudo vi /var/www/html/wp-config.php
```

Set these four lines:

```php
define( 'DB_NAME', 'wordpress' );
define( 'DB_USER', 'wpuser' );
define( 'DB_PASSWORD', '<DB_PASSWORD>' );
define( 'DB_HOST', 'localhost' );
```

Then open `http://<VM_IP>` in a browser and finish the WordPress install page.

## 7. Problem I hit: "access denied" in the browser

**Symptom:** after setting up WordPress, the web page showed an access denied error instead of the site.

**Cause I fixed:** SELinux does not let Apache (`httpd`) connect to a database over the network by default. A boolean controls this.

**Fix:**

```bash
sudo setsebool -P httpd_can_network_connect_db 1
getsebool httpd_can_network_connect_db
```

Expected output:

```
httpd_can_network_connect_db --> on
```

`-P` makes the change permanent after reboot.

**How to confirm SELinux was the cause (do this first next time):**

```bash
sudo ausearch -m avc -ts recent
sudo tail -n 20 /var/log/httpd/error_log
```

An SELinux block shows up as an `avc: denied` line. If the message instead says `Access denied for user 'wpuser'`, that is a MySQL password or privilege problem, not SELinux.

**Lesson:** when a service is running and the config is correct but it still gets denied, check SELinux before changing permissions. I kept SELinux in Enforcing mode and fixed the cause instead of disabling it.

## 8. Final checks

```bash
systemctl is-active httpd php-fpm mysqld
curl -I http://localhost
df -h /var/www
sudo ls /var/log/httpd/
```

Expected: all three services `active`, `HTTP/1.1 200 OK` (or a redirect to the site), and `/var/www` mounted from `vg_web-lv_www`.

## 9. Useful log locations

| What | Where |
|---|---|
| Apache access log | `/var/log/httpd/access_log` |
| Apache error log | `/var/log/httpd/error_log` |
| Service logs | `journalctl -u httpd`, `journalctl -u mysqld`, `journalctl -u php-fpm` |
| SELinux denials | `ausearch -m avc -ts recent` |

## 10. Snapshot

I took a VMware snapshot named `working-site` after this setup, so I can restore a clean server before every incident.

## Screenshots

Add your screenshots to the `screenshots/` folder and link them here, for example:

```
![Site running](../screenshots/01-site.png)
![LVM volume mounted](../screenshots/02-lvm.png)
```
