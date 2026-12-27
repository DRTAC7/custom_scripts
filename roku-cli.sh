#!/bin/bash

# FUNCTIONS

roku_menu() {
    while true; do
        echo
        echo "======================"
        echo "   ROKU REMOTE v0.1   "
        echo "======================"
        echo "1) Scan network"
        echo "2) Enter IP manually"
        echo "3) Exit"
        echo

        read -rp "Select option: " choice

        case "$choice" in
            1)
                roku_scan && roku_connect && return 0
                ;;
            2)
                roku_manual && roku_connect && return 0
                ;;
            3)
                exit 0
                ;;
            *)
                echo "Invalid option."
                ;;
        esac
    done
}

text_input() {
    echo
    echo -n ":> "
    IFS= read -r text

    for (( i=0; i<${#text}; i++ )); do
            char="${text:i:1}"

            if [[ "$char" == " " ]]; then
                curl -s -d '' "http://${roku_ip}:8060/keypress/Lit_%20"
            else
                curl -s -d '' "http://${roku_ip}:8060/keypress/Lit_${char}"
            fi
    done
}

roku_scan() {
    echo "Searching for Roku devices..."

    mapfile -t roku_devices < <(python3 - <<'PY'
    import socket
    import re

    message = (
        'M-SEARCH * HTTP/1.1\r\n'
        'HOST: 239.255.255.250:1900\r\n'
        'MAN: "ssdp:discover"\r\n'
        'MX: 3\r\n'
        'ST: roku:ecp\r\n\r\n'
    )

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.settimeout(4)
    sock.sendto(message.encode(), ('239.255.255.250', 1900))

    devices = set()

    try:
        while True:
            data, addr = sock.recvfrom(4096)
            response = data.decode(errors='replace')

            if 'roku:ecp' in response.lower():
                match = re.search(r'(?im)^LOCATION:\s*http://([^:/\s]+)', response)
                devices.add(match.group(1) if match else addr[0])
    except socket.timeout:
        pass

    sock.close()

    for ip in sorted(devices):
        print(ip)
    PY
    )

    if [[ ${#roku_devices[@]} -eq 0 ]]; then
        echo "No Roku devices found."
        return 1
    fi

    echo
    for i in "${!roku_devices[@]}"; do
    ip="${roku_devices[i]}"

        name=$(curl -s --connect-timeout 2 \
            "http://$ip:8060/query/device-info" |
            sed -n 's:.*<friendly-device-name>\(.*\)</friendly-device-name>.*:\1:p')

        name=${name:-"Unknown Roku"}
        
       echo "$((i+1))) $name ($ip)"
    done

    echo
    read -rp "Select Roku: " selection

    if [[ "$selection" =~ ^[0-9]+$ ]] &&
       (( selection >= 1 && selection <= ${#roku_devices[@]} )); then
        roku_ip="${roku_devices[$((selection-1))]}"
        return 0
    fi

    echo "Invalid selection."
    return 1
}

roku_manual() {
    read -rp "Enter Roku IP address: " roku_ip

    if [[ ! "$roku_ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
        echo "Invalid IP address."
        return 1
    fi
}

roku_connect() {
    if curl -fsS --connect-timeout 2 \
        "http://${roku_ip}:8060/query/device-info" > /dev/null; then
        echo "Connected to Roku: ${roku_ip}"
        sleep 3
        return 0
    else
        echo "Unable to connect to Roku: ${roku_ip}"
        sleep 3
        return 1
    fi
}

clear

# MAIN SCRIPT

while ! roku_menu; do
    echo
    read -rp "Try again? (y/n): " retry
    [[ "$retry" =~ ^[Yy]$ ]] || exit 1
done

# REMOTE

clear
echo
echo "=========================================="
echo "              ROKU REMOTE"
echo "=========================================="
echo
echo "  NAVIGATION"
echo "  ----------------------------------------"
echo "       W / ↑       : Up"
echo "       S / ↓       : Down"
echo "       A / ←       : Left"
echo "       D / →       : Right"
echo "       ENTER       : Select"
echo "       B           : Back"
echo
echo "  PLAYBACK"
echo "  ----------------------------------------"
echo "       P           : Play / Pause"
echo "       < / [       : Rewind"
echo "       > / ]       : Fast Forward"
echo
echo "  REMOTE CONTROLS"
echo "  ----------------------------------------"
echo "       H           : Home"
echo "       +           : Volume Up"
echo "       -           : Volume Down"
echo "       M           : Mute"
echo
echo "  TEXT INPUT"
echo "  ----------------------------------------"
echo "       T           : Enter Text Mode"
echo
echo "  CONNECTION"
echo "  ----------------------------------------"
echo "       C           : Change Roku"
echo "       Q           : Quit"
echo
echo "=========================================="
echo "  Press a key to control your Roku"
echo "=========================================="
echo

    while true; do
    read -n 1 -r -s keypress

if [[ "$keypress" == $'\e' ]]; then
    read -n 2 -r -s keypress
fi

case "$keypress" in
   w|W|'[A') curl -d '' "http://${roku_ip}:8060/keypress/Up";;
   s|S|'[B') curl -d '' "http://${roku_ip}:8060/keypress/Down";;
   d|D|'[C') curl -d '' "http://${roku_ip}:8060/keypress/Right";;
   a|A|'[D') curl -d '' "http://${roku_ip}:8060/keypress/Left";;
         '') curl -d '' "http://${roku_ip}:8060/keypress/Select";;
        h|H) curl -d '' "http://${roku_ip}:8060/keypress/Home";;
        b|B) curl -d '' "http://${roku_ip}:8060/keypress/Back";;
        p|P) curl -d '' "http://${roku_ip}:8060/keypress/Play";;
        +|=) curl -d '' "http://${roku_ip}:8060/keypress/VolumeUp";;
        -|_) curl -d '' "http://${roku_ip}:8060/keypress/VolumeDown";;
  .|'>'|']') curl -d '' "http://${roku_ip}:8060/keypress/Fwd";;
  ,|'<'|'[') curl -d '' "http://${roku_ip}:8060/keypress/Rev";;
        m|M) curl -d '' "http://${roku_ip}:8060/keypress/VolumeMute";; 
        q|Q) exit;;
        c|C) roku_scan;;
        t|T) text_input;;
esac

done
