#!/bin/bash
# AI-generated
# Script to show peer configuration and QR code

if [ -z "$1" ]; then
    echo "Usage: show-peer <peer_name_or_number>"
    echo ""
    echo "Available peers:"
    ls -1 /config/peer_configs/
    exit 1
fi

PEER_ID=$1

# Check if it's a number (peer1, peer2, etc.) or a name
if [[ "$PEER_ID" =~ ^[0-9]+$ ]]; then
    PEER_NAME="peer$PEER_ID"
else
    PEER_NAME="$PEER_ID"
fi

PEER_DIR="/config/peer_configs/$PEER_NAME"

if [ ! -d "$PEER_DIR" ]; then
    echo "Error: Peer '$PEER_NAME' not found!"
    echo ""
    echo "Available peers:"
    ls -1 /config/peer_configs/
    exit 1
fi

# Find the config file
CONF_FILE=$(find "$PEER_DIR" -name "*.conf" -type f | head -1)

if [ -z "$CONF_FILE" ]; then
    echo "Error: Configuration file not found for peer '$PEER_NAME'"
    exit 1
fi

echo "============================================"
echo "Peer: $PEER_NAME"
echo "============================================"
echo ""
cat "$CONF_FILE"
echo ""
echo "QR Code:"
echo ""
qrencode -t ansiutf8 < "$CONF_FILE"
echo ""
echo "============================================"
echo "Configuration file location: $CONF_FILE"
echo "============================================"
