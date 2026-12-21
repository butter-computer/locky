#!/bin/zsh
# Exercise the installer's real launch policy with a throwaway process in this GUI session.
set -eu
cd "${0:A:h:h}"
source Scripts/session.zsh
probe="com.buttercomputer.Witty.Test.$(uuidgen)"
scratch=$(mktemp -d)
cleanup_probe() {
    launchctl bootout "$domain/$probe" 2>/dev/null || true
    rm -rf "$scratch"
}
trap cleanup_probe EXIT
cat > "$scratch/probe" <<'SCRIPT'
#!/bin/zsh
cd "${0:A:h}"
echo $$ >> starts
while [[ ! -f quit ]]; do sleep 0.2; done
exit 0
SCRIPT
chmod +x "$scratch/probe"
write_launch_agent "$scratch/test.plist" "$probe" "$scratch/probe"
launchctl bootstrap "$domain" "$scratch/test.plist"
wait_for_launch() {
    for i in {1..120}; do
        if [[ -f "$scratch/starts" ]] && (( $(wc -l < "$scratch/starts") >= $1 )); then return 0; fi
        sleep 0.25
    done
    echo "Timed out waiting for launch $1" >&2
    return 1
}
wait_for_launch 1
launchctl kill SIGKILL "$domain/$probe"
wait_for_launch 2
[[ "$(head -1 "$scratch/starts")" != "$(tail -1 "$scratch/starts")" ]]
touch "$scratch/quit"
sleep 18
(( $(wc -l < "$scratch/starts") == 2 ))
launchctl print "$domain/$probe" | grep 'last exit code = 0'
echo "Restart passed. New PID after forced termination and no restart after clean exit."
