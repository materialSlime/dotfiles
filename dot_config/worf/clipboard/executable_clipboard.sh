#!/bin/bash

# Toggle: if a Worf menu is already open, close it instead of opening another.
pkill -x worf && exit 0
exec /usr/bin/python3 "$HOME/.config/worf/clipboard/clipboard.py" "${1:-paste}"
