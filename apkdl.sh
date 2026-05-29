#!/bin/bash

query="$1"

if [ -z "$query" ]; then
    echo "Usage: $0 <package-name-part>"
    echo "Downloads APK/split-APK files from a connected Android device."
    exit 1
fi

if ! command -v adb &>/dev/null; then
    echo "Error: adb not found"
    exit 1
fi

state=$(adb get-state 2>/dev/null | tr -d '\r\n')
if [ "$state" != "device" ]; then
    echo "Error: No Android device connected"
    exit 1
fi

packages=$(adb shell pm list packages --user 0 2>/dev/null \
    | grep -i "$query" \
    | sed 's/^package://' \
    | tr -d '\r' \
    | grep -v '^$')

if [ -z "$packages" ]; then
    echo "Error: No packages found matching '$query'"
    exit 1
fi

count=$(echo "$packages" | wc -l)

if [ "$count" -eq 1 ]; then
    pkg="$packages"
elif command -v dialog &>/dev/null; then
    items=()
    while IFS= read -r p; do
        items+=("$p" "")
    done <<< "$packages"
    pkg=$(dialog --stdout --menu "Select package:" 20 60 10 "${items[@]}")
    clear
    if [ -z "$pkg" ]; then
        echo "Cancelled"
        exit 1
    fi
else
    echo "Multiple packages found:"
    i=1
    while IFS= read -r p; do
        printf "  %d) %s\n" "$i" "$p"
        i=$((i + 1))
    done <<< "$packages"
    echo -n "Select number: "
    read -r sel
    pkg=$(echo "$packages" | sed -n "${sel}p")
    if [ -z "$pkg" ]; then
        echo "Invalid selection"
        exit 1
    fi
fi

paths=$(adb shell pm path "$pkg" 2>/dev/null \
    | sed 's/^package://' \
    | tr -d '\r' \
    | grep -v '^$')

if [ -z "$paths" ]; then
    echo "Error: Could not find APK paths for $pkg"
    exit 1
fi

dir="./$pkg"
mkdir -p "$dir"

if command -v dialog &>/dev/null; then
    while IFS= read -r apk; do
        name=$(basename "$apk")
        {
            echo "0"
            adb pull "$apk" "$dir/" 2>&1 \
                | tr '\r' '\n' \
                | sed -u -n 's/.*\[ *\([0-9][0-9]*\)%\].*/\1/p'
            echo "100"
        } | dialog --gauge "Downloading $name..." 6 60 0
    done <<< "$paths"
else
    echo "Downloading to $dir/..."
    while IFS= read -r apk; do
        echo "  Pulling $apk..."
        adb pull "$apk" "$dir/"
    done <<< "$paths"
fi

clear
echo "Done! Files saved to $dir/"
