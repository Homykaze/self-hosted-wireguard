#!/bin/bash
# AI-generated
# Script to add a new peer to the WireGuard VPN

if [ -z "$1" ]; then
    echo "Usage: add-peer <peer_name>"
    exit 1
fi

PEER_NAME=$1
PEER_DIR="/config/peer_configs/$PEER_NAME"

if [ -d "$PEER_DIR" ]; then
    echo "Error: Peer '$PEER_NAME' already exists!"
    exit 1
fi

# Get configuration from environment or use defaults
SERVERURL=${SERVERURL:-auto}
SERVERPORT=${SERVERPORT:-51820}
PEERDNS=${PEERDNS:-"1.1.1.1, 1.0.0.1"}
INTERNAL_SUBNET=${INTERNAL_SUBNET:-10.13.13.0}
ALLOWEDIPS=${ALLOWEDIPS:-0.0.0.0/0}

# Detect server public IP if needed
if [ "$SERVERURL" = "auto" ]; then
    SERVERURL=$(curl -s ifconfig.me)
fi

# Read server keys
SERVER_PUBKEY=$(cat /config/server/publickey)

# Find next available IP
LAST_IP=$(grep -oP 'AllowedIPs = \K[0-9.]+' /config/wg0.conf | cut -d'.' -f4 | sort -n | tail -1)
NEXT_IP=$((LAST_IP + 1))
PEER_IP="${INTERNAL_SUBNET%.*}.$NEXT_IP"

echo "Creating new peer: $PEER_NAME"
echo "IP Address: $PEER_IP"

# Create peer directory
mkdir -p "$PEER_DIR"

# Generate peer keys
wg genkey | tee "$PEER_DIR/privatekey" | wg pubkey > "$PEER_DIR/publickey"
wg genpsk > "$PEER_DIR/presharedkey"
chmod 600 "$PEER_DIR/privatekey" "$PEER_DIR/presharedkey"

PEER_PRIVKEY=$(cat "$PEER_DIR/privatekey")
PEER_PUBKEY=$(cat "$PEER_DIR/publickey")
PEER_PSK=$(cat "$PEER_DIR/presharedkey")

# Add peer to server config
cat >> /config/wg0.conf << EOF
[Peer]
# $PEER_NAME
PublicKey = $PEER_PUBKEY
PresharedKey = $PEER_PSK
AllowedIPs = $PEER_IP/32

EOF

# Generate peer configuration file
cat > "$PEER_DIR/$PEER_NAME.conf" << EOF
[Interface]
PrivateKey = $PEER_PRIVKEY
Address = $PEER_IP/24
DNS = $PEERDNS

[Peer]
PublicKey = $SERVER_PUBKEY
PresharedKey = $PEER_PSK
Endpoint = $SERVERURL:$SERVERPORT
AllowedIPs = $ALLOWEDIPS
PersistentKeepalive = 25
EOF

# Generate QR code
qrencode -t ansiutf8 < "$PEER_DIR/$PEER_NAME.conf" > "$PEER_DIR/$PEER_NAME.qr.txt"

# Reload WireGuard configuration
wg syncconf wg0 <(wg-quick strip wg0)

echo ""
echo "============================================"
echo "Peer '$PEER_NAME' created successfully!"
echo "============================================"
echo "Configuration file: $PEER_DIR/$PEER_NAME.conf"
echo ""
cat "$PEER_DIR/$PEER_NAME.conf"
echo ""
echo "QR Code:"
cat "$PEER_DIR/$PEER_NAME.qr.txt"
echo "============================================"
