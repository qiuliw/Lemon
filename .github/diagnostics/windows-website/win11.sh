#!/usr/bin/env bash
set -euo pipefail
umask 077
test -n "$MILI_QA_ACCOUNT"
root=$(mktemp -d "$RUNNER_TEMP/mili-win11.XXXXXXXX")
receiver=''
cleanup() {
    docker logs --tail 65 mili-win11 2>&1 || true
    docker rm -f mili-win11 >/dev/null 2>&1 || true
    docker network rm mili-win11-net >/dev/null 2>&1 || true
    if [ -n "$receiver" ]; then kill "$receiver" 2>/dev/null || true; fi
}
trap cleanup EXIT
mkdir -p "$root/oem" "$root/storage" win11-evidence
test -c /dev/kvm || sudo modprobe kvm_intel
test -c /dev/kvm
test -c /dev/net/tun || sudo modprobe tun
sudo chmod a+rw /dev/kvm
df -h "$root"
if [ "$(df -Pk "$root" | awk 'NR==2 {print $4}')" -lt 39000000 ]; then
    sudo rm -rf /usr/local/lib/android /opt/ghc /usr/share/dotnet /usr/local/share/boost
fi
docker network create --subnet 172.27.41.0/24 mili-win11-net >/dev/null
cp .github/diagnostics/windows-website/verify.ps1 "$root/oem/verify.ps1"
cp .github/diagnostics/windows-website/win11-guest.ps1 "$root/oem/run.ps1"
printf '%s' "$MILI_QA_ACCOUNT" > "$root/oem/account.json"
unset MILI_QA_ACCOUNT
python3 -c 'import secrets;print(secrets.token_urlsafe(24))' > "$root/oem/result-key"
printf '%s\r\n' '@echo off' 'cd /d C:\OEM' 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\OEM\run.ps1' > "$root/oem/install.bat"
python3 .github/diagnostics/windows-website/receive.py "$root" &
receiver=$!
image=docker.io/dockurr/windows@sha256:59f8bed19cfd49cf1701debe34f9df6311e61a4e2ae68aa9f41206e2184e31cc
docker run -d --name mili-win11 --network mili-win11-net \
  --device /dev/kvm --device /dev/net/tun --cap-add NET_ADMIN \
  -e VERSION=11 -e CPU_CORES=3 -e RAM_SIZE=6G -e DISK_SIZE=64G \
  -e USERNAME=MiliQA -e "PASSWORD=$(python3 -c 'import secrets;print(secrets.token_urlsafe(18))')" \
  -v "$root/storage:/storage" -v "$root/oem:/oem:ro" "$image" >/dev/null
for ((tick=0; tick<84; tick++)); do
    if test -f "$root/result.zip"; then
        unzip -jo "$root/result.zip" -d win11-evidence
        cat win11-evidence/exit.txt
        if test -f win11-evidence/result.json; then cat win11-evidence/result.json; fi
        if test -f win11-evidence/guest.log; then tail -60 win11-evidence/guest.log; fi
        test "$(tr -d '\r\n ' < win11-evidence/exit.txt)" = 0
        exit
    fi
    if ! docker inspect --format '{{.State.Running}}' mili-win11 | grep -qx true; then
        echo 'The Windows 11 VM stopped before returning evidence'
        exit 1
    fi
    if (( tick % 3 == 0 )); then docker logs --tail 8 mili-win11 2>&1; fi
    sleep 20
done
echo 'Windows 11 VM did not return test evidence before the deadline'
exit 1
