#!/bin/bash
# =============================================================================
# setup.sh - ICT171 Resume Server Automated Setup
# Author:      Oscar (Student ID: 34759635)
# Unit:        ICT171 Introduction to Server Environments and Architectures
# Description: Automates the full setup of an Apache web server on a fresh
#              Ubuntu EC2 instance. Installs Apache2, configures the web root,
#              sets file permissions, and installs Certbot for SSL/TLS via
#              Let's Encrypt. Designed so the server can be rebuilt from
#              scratch in minutes.
#
# Usage:
#   sudo bash setup.sh
#
# Prerequisites:
#   - Fresh Ubuntu 24.04 EC2 instance
#   - Port 80 and 443 open in EC2 Security Group
#   - Domain DNS A records already pointing to this server's IP
#   - Edit DOMAIN and EMAIL variables below before running
# =============================================================================

set -e  # Exit immediately if any command fails
set -u  # Treat unset variables as errors

# --- CONFIGURATION -----------------------------------------------------------
# Edit these two values before running the script
DOMAIN="171oh.site"
EMAIL="34759635@student.murdoch.edu.au"
# -----------------------------------------------------------------------------

WEB_ROOT="/var/www/html"
LOG_FILE="/var/log/server-setup.log"

# Helper function for section headers
section() {
    echo ""
    echo "============================================="
    echo "  $1"
    echo "============================================="
}

# Redirect all output to log file as well as terminal
exec > >(tee -a "$LOG_FILE") 2>&1

echo "Setup started at: $(date)"
echo "Domain: $DOMAIN"
echo "Email:  $EMAIL"

# --- STEP 1: System Update ---------------------------------------------------
section "[1/5] Updating system packages"
apt update && apt upgrade -y
echo "System update complete."

# --- STEP 2: Install Apache --------------------------------------------------
section "[2/5] Installing Apache2"
apt install apache2 -y

# Enable Apache to start automatically on boot
systemctl enable apache2

# Start Apache now
systemctl start apache2

echo "Apache2 installed and running."
echo "Status:"
systemctl is-active apache2

# --- STEP 3: Configure Web Root ----------------------------------------------
section "[3/5] Configuring web root at $WEB_ROOT"

# Remove the default Apache placeholder page
rm -f "$WEB_ROOT/index.html"

# If an index.html was uploaded to the home directory, copy it in
# Otherwise, create a temporary placeholder
if [ -f "/home/ubuntu/index.html" ]; then
    echo "Found index.html in /home/ubuntu - copying to web root."
    cp /home/ubuntu/index.html "$WEB_ROOT/index.html"
else
    echo "No index.html found in /home/ubuntu - creating placeholder."
    cat > "$WEB_ROOT/index.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <title>Oscar | Resume</title>
</head>
<body>
    <h1>Server is live.</h1>
    <p>Upload your index.html to replace this placeholder.</p>
</body>
</html>
EOF
fi

# Set correct ownership (www-data is the Apache user)
chown -R www-data:www-data "$WEB_ROOT"

# Set correct permissions: directories 755, files 644
find "$WEB_ROOT" -type d -exec chmod 755 {} \;
find "$WEB_ROOT" -type f -exec chmod 644 {} \;

echo "Web root configured. Files:"
ls -lah "$WEB_ROOT"

# --- STEP 4: Install Certbot and Configure SSL -------------------------------
section "[4/5] Installing Certbot and configuring SSL/TLS"

apt install certbot python3-certbot-apache -y

echo "Requesting Let's Encrypt certificate for $DOMAIN and www.$DOMAIN ..."

# --non-interactive: no prompts (suitable for scripted runs)
# --agree-tos:       agree to Let's Encrypt terms of service
# --redirect:        automatically redirect HTTP to HTTPS
certbot --apache \
    -d "$DOMAIN" \
    -d "www.$DOMAIN" \
    --non-interactive \
    --agree-tos \
    --email "$EMAIL" \
    --redirect

echo "SSL certificate installed."
echo "Certificate details:"
certbot certificates

# Verify auto-renewal is configured (Certbot installs a systemd timer)
echo "Certbot renewal timer status:"
systemctl status certbot.timer --no-pager || echo "Note: certbot.timer not found - renewal may use cron instead."

# --- STEP 5: Final Checks ----------------------------------------------------
section "[5/5] Final checks"

echo "Apache status:"
systemctl is-active apache2

echo "Enabled ports:"
ss -tlnp | grep apache2 || true

echo ""
echo "============================================="
echo "  SETUP COMPLETE"
echo "============================================="
echo "Your server is live at: https://$DOMAIN"
echo "Web root:               $WEB_ROOT"
echo "Setup log:              $LOG_FILE"
echo "To edit your site, connect via VS Code Remote-SSH"
echo "and navigate to: $WEB_ROOT/index.html"
echo ""
echo "Setup finished at: $(date)"
