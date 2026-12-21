# Shared by the per-user installer and uninstaller. Refuse unrelated files.
label=com.buttercomputer.Witty
domain="gui/$(id -u)"
app="$HOME/Applications/Witty.app"
agent="$HOME/Library/LaunchAgents/$label.plist"

validate_install() {
    local bundle="$1" job="$2" identifier="$3" executable="$4"
    if [[ -L "$bundle" || -L "$job" ]]; then
        echo "Refusing to replace a symlink at $bundle or $job" >&2
        return 1
    fi
    if [[ -e "$bundle" && "$(plutil -extract CFBundleIdentifier raw "$bundle/Contents/Info.plist")" != "$identifier" ]]; then
        echo "Unexpected application at $bundle" >&2
        return 1
    fi
    if [[ -e "$job" && ( "$(plutil -extract Label raw "$job")" != "$identifier" ||
        "$(plutil -extract ProgramArguments.0 raw "$job")" != "$bundle/Contents/MacOS/$executable" ) ]]; then
        echo "Unexpected launch agent at $job" >&2
        return 1
    fi
}

job_loaded() {
    launchctl print "$domain/$1" >/dev/null 2>&1
}

stop_install() {
    local identifier="$1" executable="$2" pid
    if job_loaded "$identifier"; then
        launchctl bootout "$domain/$identifier" || return 1
    fi
    # A Finder launch may be independent of the login agent.
    for pid in $(pgrep -u "$(id -u)" -x "${executable:t}" || true); do
        if [[ "$(ps -p "$pid" -o comm=)" == "$executable" ]]; then
            kill -TERM "$pid" 2>/dev/null || true
        fi
    done
}

write_launch_agent() {
    local plist="$1" identifier="$2" executable="$3"
    plutil -create xml1 "$plist"
    plutil -insert Label -string "$identifier" "$plist"
    plutil -insert ProgramArguments -json '[]' "$plist"
    plutil -insert ProgramArguments.0 -string "$executable" "$plist"
    plutil -insert ProgramArguments.1 -string "--login-agent" "$plist"
    plutil -insert LimitLoadToSessionType -string Aqua "$plist"
    plutil -insert RunAtLoad -bool true "$plist"
    plutil -insert KeepAlive -json '{"SuccessfulExit":false}' "$plist"
    plutil -insert ThrottleInterval -integer 15 "$plist"
    plutil -lint "$plist"
}
