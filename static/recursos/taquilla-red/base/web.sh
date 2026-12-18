#!/bin/bash
# Datos de usuario de los servidores web de TaquillaAlacant (Debian 13).
# Instala nginx y publica una página que dice qué servidor ha respondido,
# para ver el balanceo y la caché en acción.
set -euo pipefail
apt-get update -q
apt-get install -y -q nginx curl
# Agente de Systems Manager (UD03): administración sin puerto 22
curl -fsSLo /tmp/ssm.deb https://s3.amazonaws.com/ec2-downloads-windows/SSMAgent/latest/debian_amd64/amazon-ssm-agent.deb
apt-get install -y -q /tmp/ssm.deb && rm -f /tmp/ssm.deb
TOKEN=$(curl -sX PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
meta() { curl -s -H "X-aws-ec2-metadata-token: $TOKEN" "http://169.254.169.254/latest/meta-data/$1"; }
ID=$(meta instance-id); AZ=$(meta placement/availability-zone); IP=$(meta local-ipv4)
mkdir -p /var/www/html/entradas /var/www/html/carteles
cat > /var/www/html/index.html <<HTML
<!doctype html><meta charset="utf-8"><title>TaquillaAlacant</title>
<h1>TaquillaAlacant · venta de entradas</h1>
<p>Te ha atendido <b>$ID</b> ($IP) en la zona <b>$AZ</b>.</p>
HTML
echo "<h1>Entradas</h1><p>Servidor $ID</p>" > /var/www/html/entradas/index.html
echo "<h1>Carteles</h1><p>Servidor $ID · $(date -u +%H:%M:%S)</p>" > /var/www/html/carteles/index.html
echo ok > /var/www/html/salud
systemctl enable --now nginx
