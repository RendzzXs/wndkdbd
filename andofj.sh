
#!/usr/bin/env bash
set -Eeuo pipefail

DOMAIN="payment.duckdns.top"

echo "=== REN CLOUD PHONE WEB INSTALLER ==="

# Install Caddy dari repository resmi
apt-get update -qq
apt-get install -y ca-certificates curl gnupg debian-keyring debian-archive-keyring apt-transport-https openssl

rm -f /usr/share/keyrings/caddy-stable-archive-keyring.gpg

curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' \
  | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg

curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' \
  > /etc/apt/sources.list.d/caddy-stable.list

chmod o+r /usr/share/keyrings/caddy-stable-archive-keyring.gpg
chmod o+r /etc/apt/sources.list.d/caddy-stable.list

apt-get update -qq
apt-get install -y caddy

# Docker network khusus
docker network inspect ren-cloud-net >/dev/null 2>&1 || \
  docker network create ren-cloud-net

docker network connect ren-cloud-net ren-android 2>/dev/null || true

# Download web controller
docker pull ghcr.io/crunkazcanbe/scrcpy-web:4.0

docker rm -f ren-scrcpy-web 2>/dev/null || true

# Start browser controller
mkdir -p /opt/ren-cloudphone/adb
cp -an /root/.android/. /opt/ren-cloudphone/adb/ 2>/dev/null || true

docker run -d \
  --name ren-scrcpy-web \
  --restart unless-stopped \
  --network ren-cloud-net \
  --memory 2g \
  -p 127.0.0.1:8080:8080 \
  -e PHONE=ren-android:5555 \
  -v /opt/ren-cloudphone/adb:/root/.android \
  ghcr.io/crunkazcanbe/scrcpy-web:4.0

# Generate login credentials
PASS="$(openssl rand -hex 12)"
HASH="$(caddy hash-password --plaintext "$PASS")"

cat > /etc/caddy/Caddyfile <<EOF
${DOMAIN} {
    encode gzip
    basic_auth {
        rencloud ${HASH}
    }
    reverse_proxy 127.0.0.1:8080
}
EOF

caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile

systemctl enable caddy
systemctl restart caddy

# Save credentials privately
cat > /root/REN-CLOUD-LOGIN.txt <<EOF
REN CLOUD PHONE
URL: https://${DOMAIN}
USERNAME: rencloud
PASSWORD: ${PASS}
EOF

chmod 600 /root/REN-CLOUD-LOGIN.txt

echo
echo "===== INSTALLATION COMPLETE ====="
docker ps --filter name=ren-scrcpy-web
systemctl is-active caddy
cat /root/REN-CLOUD-LOGIN.txt
