#!/bin/bash
# AI-generated
# WireGuard VPN Docker Container Entrypoint Script

set -e

# Default values
PUID=${PUID:-1000}
PGID=${PGID:-1000}
TZ=${TZ:-Etc/UTC}
SERVERPORT=${SERVERPORT:-51820}
PEERS=${PEERS:-5}
PEERDNS=${PEERDNS:-auto}
INTERNAL_SUBNET=${INTERNAL_SUBNET:-10.13.13.0}
ALLOWEDIPS=${ALLOWEDIPS:-0.0.0.0/0}
LOG_CONFS=${LOG_CONFS:-true}

# Set timezone
ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

echo "============================================"
echo "WireGuard VPN Server Starting..."
echo "============================================"

# Enable IP forwarding (ignore errors if already set via sysctls in docker-compose)
sysctl -w net.ipv4.ip_forward=1 2>/dev/null || echo "Note: IP forwarding via sysctl requires privileged mode or host network"
sysctl -w net.ipv6.conf.all.forwarding=1 2>/dev/null || true

# Detect server public IP if SERVERURL is set to auto
if [ "$SERVERURL" = "auto" ]; then
    SERVERURL=$(curl -s ifconfig.me)
    if [ -z "$SERVERURL" ]; then
        echo "ERROR: Could not detect public IP. Please set SERVERURL manually."
        exit 1
    fi
    echo "Detected public IP: $SERVERURL"
fi

# Generate server keys if they don't exist
if [ ! -f /config/server/privatekey ]; then
    echo "Generating server keys..."
    mkdir -p /config/server
    wg genkey | tee /config/server/privatekey | wg pubkey > /config/server/publickey
    chmod 600 /config/server/privatekey
fi

SERVER_PRIVKEY=$(cat /config/server/privatekey)
SERVER_PUBKEY=$(cat /config/server/publickey)

# Determine DNS server
if [ "$PEERDNS" = "auto" ]; then
    PEERDNS="1.1.1.1, 1.0.0.1"  # Cloudflare DNS as default
fi

# Generate server configuration
echo "Generating server configuration..."
cat > /config/wg0.conf << EOF
[Interface]
Address = ${INTERNAL_SUBNET%.*}.1/24
ListenPort = $SERVERPORT
PrivateKey = $SERVER_PRIVKEY
PostUp = iptables -A FORWARD -i %i -j ACCEPT; iptables -A FORWARD -o %i -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -D FORWARD -o %i -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE

EOF

# Generate peer configurations
echo "Generating peer configurations..."
for i in $(seq 1 $PEERS); do
    PEER_DIR="/config/peer_configs/peer$i"
    mkdir -p "$PEER_DIR"
    
    # Generate peer keys if they don't exist
    if [ ! -f "$PEER_DIR/privatekey" ]; then
        wg genkey | tee "$PEER_DIR/privatekey" | wg pubkey > "$PEER_DIR/publickey"
        wg genpsk > "$PEER_DIR/presharedkey"
        chmod 600 "$PEER_DIR/privatekey" "$PEER_DIR/presharedkey"
    fi
    
    PEER_PRIVKEY=$(cat "$PEER_DIR/privatekey")
    PEER_PUBKEY=$(cat "$PEER_DIR/publickey")
    PEER_PSK=$(cat "$PEER_DIR/presharedkey")
    PEER_IP="${INTERNAL_SUBNET%.*}.$((i + 1))"
    
    # Add peer to server config
    cat >> /config/wg0.conf << EOF
[Peer]
# peer$i
PublicKey = $PEER_PUBKEY
PresharedKey = $PEER_PSK
AllowedIPs = $PEER_IP/32

EOF

    # Generate peer configuration file
    cat > "$PEER_DIR/peer$i.conf" << EOF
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

    # Generate QR code for easy mobile device setup
    qrencode -t ansiutf8 < "$PEER_DIR/peer$i.conf" > "$PEER_DIR/peer$i.qr.txt"
    
    if [ "$LOG_CONFS" = "true" ]; then
        echo ""
        echo "============================================"
        echo "Peer $i Configuration:"
        echo "============================================"
        cat "$PEER_DIR/peer$i.conf"
        echo ""
        echo "QR Code for peer$i:"
        cat "$PEER_DIR/peer$i.qr.txt"
        echo "============================================"
    fi
done

echo "Server configuration complete!"
echo "Public Key: $SERVER_PUBKEY"
echo "Listening on port: $SERVERPORT"
echo ""

# Copy configuration to /etc/wireguard/ for wg-quick
echo "Setting up WireGuard configuration..."
mkdir -p /etc/wireguard
cp /config/wg0.conf /etc/wireguard/wg0.conf
chmod 600 /etc/wireguard/wg0.conf

# Start WireGuard
echo "Starting WireGuard interface..."
wg-quick up wg0

echo "WireGuard VPN is running!"
echo "Use 'docker exec wireguard-vpn wg' to check status"
echo "Use 'docker exec wireguard-vpn show-peer <peer_number>' to see peer config"

# Keep container running and show logs
wg show
tail -f /dev/null
