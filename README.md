 # Personal Resume Website - ICT171 Cloud Server Project

**Student:** Oscar | **Student ID:** 34759635
**Unit:** ICT171 Introduction to Server Environments and Architectures
**Live Site:** [171oh.site](https://171oh.site)
**Server IP:** `98.85.246.55`
**DNS Entry:** `171oh.site -> 98.85.246.55`
**Video Explainer:** [Link to video](https://youtu.be/WiiQo3DGJ_w)

---

## Project Overview

A self-hosted personal resume website deployed on an Amazon EC2 Ubuntu instance using Apache as the web server. The site is publicly accessible via a custom domain with HTTPS enabled through Let's Encrypt (Certbot). The goal is to give recruiters a live URL rather than a static PDF.

**Stack:**
- **Cloud Provider:** Amazon Web Services (AWS) - EC2 (IaaS)
- **OS:** Ubuntu 24.04 LTS
- **Web Server:** Apache2
- **SSL/TLS:** Let's Encrypt via Certbot
- **Domain Registrar:** Namecheap
- **Workflow:** SFTP via VS Code for file edits

---

## Table of Contents

1. [EC2 Instance Setup](#1-ec2-instance-setup)
2. [Connecting via SSH](#2-connecting-via-ssh)
3. [Installing Apache](#3-installing-apache)
4. [Deploying the Website](#4-deploying-the-website)
5. [Domain & DNS Configuration](#5-domain--dns-configuration)
6. [SSL/TLS with Certbot](#6-ssltls-with-certbot)
7. [SFTP Workflow via VS Code](#7-sftp-workflow-via-vs-code)
8. [Automation Script](#8-automation-script)
9. [Keeping the Site Updated](#9-keeping-the-site-updated)
10. [References](#10-references)

---

## 1. EC2 Instance Setup

1. Log in to the [AWS Console](https://console.aws.amazon.com/).
2. Navigate to **EC2 -> Launch Instance**.
3. Configure the instance with the following settings:

| Setting | Value |
|---|---|
| Name | `resume-server` |
| AMI | Ubuntu Server 24.04 LTS (64-bit) |
| Instance Type | `t2.micro` (Free Tier eligible) |
| Key Pair | Create new -> download `.pem` file |
| Storage | 8 GB gp3 (default) |

4. Under **Network Settings**, create a Security Group with the following inbound rules:

| Type | Protocol | Port | Source |
|---|---|---|---|
| SSH | TCP | 22 | My IP |
| HTTP | TCP | 80 | Anywhere (0.0.0.0/0) |
| HTTPS | TCP | 443 | Anywhere (0.0.0.0/0) |

5. Launch the instance and note the **Public IPv4 address**.

---

## 2. Connecting via SSH

Locate your private key file (`ubuntukey.pem`). If necessary, move it to a safe location and set correct permissions to ensure it is not publicly viewable:

```bash
chmod 400 "ubuntukey.pem"
```

Connect to the instance:

```bash
ssh -i "ubuntukey.pem" ubuntu@ec2-98-85-246-55.compute-1.amazonaws.com
```

Once connected, update the system:

```bash
sudo apt update && sudo apt upgrade -y
```

---

## 3. Installing Apache

Install Apache2:

```bash
sudo apt install apache2 -y
```

Verify Apache is running:

```bash
sudo systemctl status apache2
```

Enable Apache to start on boot:

```bash
sudo systemctl enable apache2
```

Test by navigating to `http://98.85.246.55` in a browser. You should see the default Apache page.

---

## 4. Deploying the Website

The web root for Apache is `/var/www/html/`. Replace the default page with the resume site.

Remove the default Apache page:

```bash
sudo rm /var/www/html/index.html
```

Place your `index.html` (and any CSS/JS/assets) in the web root:

```bash
sudo cp ~/index.html /var/www/html/index.html
```

Set correct ownership so Apache can serve the files:

```bash
sudo chown -R www-data:www-data /var/www/html/
sudo chmod -R 755 /var/www/html/
```

Verify the site loads at `http://98.85.246.55`.

---

## 5. Domain & DNS Configuration

A custom domain was registered through Namecheap. The following DNS records were configured to point the domain to the EC2 instance.

### DNS Records

Log in to your registrar's DNS management panel and create the following **A records**:

| Type | Name | Value | TTL |
|---|---|---|---|
| A | `@` | `98.85.246.55` | 300 |
| A | `www` | `98.85.246.55` | 300 |

> **Note:** DNS propagation can take up to 48 hours, but typically resolves within 15-30 minutes.

Verify propagation using:

```bash
nslookup 171oh.site
```

Or use an online tool like [whatsmydns.net](https://www.whatsmydns.net/).

---

## 6. SSL/TLS with Certbot

HTTPS is configured using Let's Encrypt certificates via Certbot. This enables encrypted connections and removes browser security warnings.

### Install Certbot

```bash
sudo apt install certbot python3-certbot-apache -y
```

### Obtain and Install Certificate

Run Certbot with the Apache plugin. Replace `171oh.site` with your actual domain:

```bash
sudo certbot --apache -d 171oh.site -d www.171oh.site
```

Certbot will:
- Verify domain ownership via HTTP challenge
- Obtain a certificate from Let's Encrypt
- Automatically configure Apache to use HTTPS
- Set up a redirect from HTTP -> HTTPS

When prompted:
- Enter your email address (for renewal notices)
- Agree to the Terms of Service
- Choose option **2** to redirect all HTTP traffic to HTTPS

### Verify Certificate

```bash
sudo certbot certificates
```

### Auto-Renewal

Let's Encrypt certificates expire after 90 days. Certbot installs a cron job to auto-renew. Test renewal without making changes:

```bash
sudo certbot renew --dry-run
```

Verify the site loads at `https://171oh.site` with a valid padlock in the browser.

---

## 7. SFTP Workflow via VS Code

Rather than SSHing in for every edit, files are managed using the **Remote - SSH** extension in VS Code, which enables direct editing of server files.

### Setup

1. Install the [Remote - SSH](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-ssh) extension in VS Code.
2. Open the Command Palette (`Ctrl+Shift+P`) -> **Remote-SSH: Open SSH Configuration File**.
3. Add the following entry:

```
Host resume-server
    HostName ec2-98-85-246-55.compute-1.amazonaws.com
    User ubuntu
    IdentityFile ~/.ssh/ubuntukey.pem
```

4. Connect via **Remote-SSH: Connect to Host** -> `resume-server`.
5. Navigate to `/var/www/html/` and edit `index.html` directly.

Changes are saved and served immediately - no manual file transfer required.

---

## 8. Automation Script

A Bash script (`setup.sh`) automates the full server setup from a fresh Ubuntu EC2 instance. This means the server can be rebuilt from scratch in minutes if it is ever lost, deleted, or needs to be redeployed.

```bash
#!/bin/bash
# setup.sh - ICT171 Resume Server Setup Script
# Author: Oscar (34759635)
# Description: Automates the full setup of an Apache web server on Ubuntu.
#              Installs Apache, configures the web root, sets permissions,
#              and installs Certbot for SSL. Run as root or with sudo.

set -e  # Exit immediately if any command fails

DOMAIN="171oh.site"
EMAIL="34759635@student.murdoch.edu.au"
WEB_ROOT="/var/www/html"

echo "=== [1/5] Updating system packages ==="
apt update && apt upgrade -y

echo "=== [2/5] Installing Apache ==="
apt install apache2 -y
systemctl enable apache2
systemctl start apache2

echo "=== [3/5] Setting up web root ==="
rm -f "$WEB_ROOT/index.html"
# Place your index.html file here before running this script, or copy it in:
# cp /home/ubuntu/index.html "$WEB_ROOT/index.html"
echo "<h1>Server is live. Upload index.html to replace this.</h1>" > "$WEB_ROOT/index.html"
chown -R www-data:www-data "$WEB_ROOT"
chmod -R 755 "$WEB_ROOT"

echo "=== [4/5] Installing Certbot and obtaining SSL certificate ==="
apt install certbot python3-certbot-apache -y
certbot --apache -d "$DOMAIN" -d "www.$DOMAIN" --non-interactive --agree-tos -m "$EMAIL" --redirect

echo "=== [5/5] Done ==="
echo "Server is running at https://$DOMAIN"
echo "Edit your site at: $WEB_ROOT/index.html"
```

### How to Use

Upload the script to the server and run it:

```bash
scp -i "ubuntukey.pem" setup.sh ubuntu@ec2-98-85-246-55.compute-1.amazonaws.com:~/
ssh -i "ubuntukey.pem" ubuntu@ec2-98-85-246-55.compute-1.amazonaws.com
sudo bash setup.sh
```

> The script will fail loudly (`set -e`) if any step encounters an error, making it easy to diagnose issues.

**Output verification:** After running, visit `https://171oh.site` to confirm the server is live with a valid SSL certificate.

---

## 9. Keeping the Site Updated

To update the resume content, connect via VS Code Remote-SSH and edit `/var/www/html/index.html` directly. Changes are live immediately - no server restart required for static HTML changes.

To restart Apache if configuration changes are made:

```bash
sudo systemctl reload apache2
```

---

## 10. References

- Amazon Web Services. (n.d.). *Amazon EC2 documentation*. https://docs.aws.amazon.com/ec2/
- Apache Software Foundation. (n.d.). *Apache HTTP server documentation*. https://httpd.apache.org/docs/
- Canonical. (n.d.). *Ubuntu server documentation*. https://ubuntu.com/server/docs
- Electronic Frontier Foundation. (n.d.). *Certbot documentation*. https://certbot.eff.org/
- Let's Encrypt. (n.d.). *Getting started*. https://letsencrypt.org/getting-started/
- Open Source Initiative. (n.d.). *The MIT license*. https://opensource.org/licenses/MIT
- Microsoft. (n.d.). *Remote - SSH extension*. https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-sshcode-remote.remote-ssh/MIT
- Microsoft. (n.d.). *Remote - SSH extension*. https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-ssh
