#!/bin/sh
# UB05 Runbook S1 – Server-Grundlage auf urbown-prod. Läuft als root, vom PC über Tailscale-SSH:
#   tailscale ssh ubuntu@urbown-prod "sudo sh -s" < docker/scripts/server-s1.sh
# Wiederholbar: formatiert das Volume NUR, wenn es leer ist (kein Dateisystem, keine Partition), sonst Abbruch.
# Prüft danach, was cloud-init gesetzt hat (Swap, swappiness, sshd, unattended-upgrades, UTC). Gibt keine IP aus.
set -eu
MNT=/mnt/data
echo "== cloud-init"; cloud-init status --long | sed -n '1,4p'
ROOT=$(lsblk -no PKNAME "$(findmnt -no SOURCE /)")
# Kandidat: ganze Platte, nicht die Systemplatte, ohne Kinder; erwartet genau eine (urbown-prod-data, 10 GiB)
DISKS=$(lsblk -dnpo NAME,TYPE | awk '$2 == "disk" {print $1}' | grep -v "/dev/$ROOT\$" || true)
[ "$(echo "$DISKS" | grep -c .)" = 1 ] || { echo "Abbruch: nicht genau eine Zusatzplatte: $DISKS"; exit 1; }
DEV=$DISKS
SIZE=$(lsblk -bdno SIZE "$DEV"); echo "== Volume $DEV $((SIZE / 1073741824)) GiB"
[ "$SIZE" -ge 9663676416 ] && [ "$SIZE" -le 11811160064 ] || { echo "Abbruch: Grösse passt nicht zu 10 GiB"; exit 1; }
if findmnt -no SOURCE "$MNT" >/dev/null 2>&1; then
  echo "bereits eingehängt: $(findmnt -no SOURCE,FSTYPE "$MNT")"
else
  if [ -z "$(blkid -o value -s TYPE "$DEV" || true)" ] && [ "$(lsblk -no NAME "$DEV" | wc -l)" = 1 ]; then
    echo "leer → mkfs.ext4"; mkfs.ext4 -q -L urbown-data "$DEV"
  fi
  [ "$(blkid -o value -s TYPE "$DEV")" = ext4 ] || { echo "Abbruch: $DEV hat ein anderes Dateisystem"; exit 1; }
  UUID=$(blkid -o value -s UUID "$DEV")
  mkdir -p "$MNT"
  grep -q "UUID=$UUID" /etc/fstab || echo "UUID=$UUID $MNT ext4 defaults,nofail,noatime 0 2" >> /etc/fstab
  systemctl daemon-reload; mount "$MNT"
fi
mkdir -p "$MNT/urbown"; chown ubuntu:ubuntu "$MNT/urbown"
echo "== Prüfung"
grep " $MNT " /etc/fstab | sed 's/UUID=[^ ]*/UUID=…/'
findmnt --verify --tab-file /etc/fstab 2>&1 | grep -E "errors|[[EW]]"  # erwartet: 0 errors; Warnung zu /swapfile ist normal
df -h "$MNT" | tail -1
swapon --show --noheadings
echo "swappiness $(cat /proc/sys/vm/swappiness)"
[ -d /run/sshd ] || install -d -m 0755 /run/sshd  # Ubuntu 24.04: ssh per Socket, Verzeichnis fehlt bis zur ersten Verbindung
sshd -T | grep -E '^(passwordauthentication|kbdinteractiveauthentication|permitrootlogin) '
echo "unattended-upgrades $(systemctl is-active unattended-upgrades) / $(systemctl is-enabled unattended-upgrades)"
timedatectl show -p Timezone -p NTPSynchronized | tr '\n' ' '; echo
free -m | awk 'NR==2 {print "RAM gesamt " $2 " MB"}'
