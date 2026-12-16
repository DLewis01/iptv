#!/usr/bin/env bash

# IPTV channel picker with VLC or mpv.
# Requirements: curl, fzf, and at least one of VLC or mpv.

set -u

CONFIG_DIR="${HOME}/.config/iptv"
CHANNELS_FILE="${CONFIG_DIR}/channels"
M3U_URL_FILE="${CONFIG_DIR}/m3u_url"
TMP_DIR="${TMPDIR:-/tmp}"
TMP_PLAYLIST="${TMP_DIR%/}/iptvplaylist"

# Optional overrides, for example:
# VLC_PATH="/Applications/VLC.app/Contents/MacOS/VLC" ./iptv.sh
VLC_PATH="${VLC_PATH:-$(command -v vlc 2>/dev/null || true)}"
MPV_PATH="${MPV_PATH:-$(command -v mpv 2>/dev/null || true)}"
ACTIVE_PLAYER_PID=""
ACTIVE_CHANNEL_INDEX=""
PLAYER_KIND=""
PLAYER_PATH=""

usage() {
    cat <<'EOF'
Usage: ./iptv.sh [M3U_URL]

First run:
  ./iptv.sh https://iptv-org.github.io/iptv/index.m3u

Subsequent runs:
  ./iptv.sh

Select a channel to start playback. The picker stays open so you can select
another channel. Select the currently playing channel again to stop it, or
press Esc to exit and stop playback.

Set VLC_PATH or MPV_PATH to override executable discovery.
EOF
}

error() {
    printf 'Error: %s\n' "$*" >&2
}

stop_active_player() {
    if [[ -n "$ACTIVE_PLAYER_PID" ]] &&
       kill -0 "$ACTIVE_PLAYER_PID" 2>/dev/null; then
        kill "$ACTIVE_PLAYER_PID" 2>/dev/null || true
        wait "$ACTIVE_PLAYER_PID" 2>/dev/null || true
    fi

    ACTIVE_PLAYER_PID=""
}

cleanup() {
    stop_active_player
    rm -f "$TMP_PLAYLIST"
}

save_channels() {
    local m3u_url current_name line url count=0

    if [[ ! -f "$M3U_URL_FILE" ]]; then
        error "No M3U URL configured. Run: ./iptv.sh PLAYLIST_URL"
        return 1
    fi

    IFS= read -r m3u_url < "$M3U_URL_FILE" || true

    if [[ -z "$m3u_url" ]]; then
        error "The configured M3U URL is empty."
        return 1
    fi

    printf 'Downloading playlist...'

    if ! curl --fail --location --silent --show-error \
        "$m3u_url" --output "$TMP_PLAYLIST"; then
        printf ' Failed\n'
        error "Could not download playlist."
        return 1
    fi

    printf ' Done\nParsing channels...'

    : > "$CHANNELS_FILE"
    current_name=""

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"

        # IPTV-Org entries can include attributes before the channel name.
        if [[ "$line" == "#EXTINF:"* && "$line" == *,* ]]; then
            current_name="${line##*,}"
            current_name="${current_name#"${current_name%%[![:space:]]*}"}"
            current_name="${current_name%"${current_name##*[![:space:]]}"}"
        elif [[ "$line" =~ ^https?://[^[:space:]]+ ]] &&
             [[ -n "$current_name" ]]; then
            url="${BASH_REMATCH[0]}"
            printf '%s|%s\n' "$current_name" "$url" >> "$CHANNELS_FILE"
            current_name=""
            count=$((count + 1))
        fi
    done < "$TMP_PLAYLIST"

    if (( count == 0 )); then
        error "No valid channels found in playlist."
        return 1
    fi

    printf ' Done (%d valid channels)\n' "$count"
}

choose_player() {
    local choice

    if [[ -n "$VLC_PATH" && ! -x "$VLC_PATH" ]]; then
        VLC_PATH=""
    fi

    if [[ -n "$MPV_PATH" && ! -x "$MPV_PATH" ]]; then
        MPV_PATH=""
    fi

    if [[ -n "$VLC_PATH" && -n "$MPV_PATH" ]]; then
        printf 'Both VLC and mpv are installed. Which player should be used?\n'
        printf '  1) VLC\n  2) mpv\n'

        while true; do
            read -r -p 'Choose 1 or 2: ' choice

            case "$choice" in
                1)
                    PLAYER_KIND="vlc"
                    PLAYER_PATH="$VLC_PATH"
                    return 0
                    ;;
                2)
                    PLAYER_KIND="mpv"
                    PLAYER_PATH="$MPV_PATH"
                    return 0
                    ;;
                *)
                    printf 'Enter 1 or 2.\n'
                    ;;
            esac
        done
    elif [[ -n "$VLC_PATH" ]]; then
        PLAYER_KIND="vlc"
        PLAYER_PATH="$VLC_PATH"
    elif [[ -n "$MPV_PATH" ]]; then
        PLAYER_KIND="mpv"
        PLAYER_PATH="$MPV_PATH"
    else
        error "Neither VLC nor mpv was found. Install one, or set VLC_PATH/MPV_PATH."
        return 1
    fi
}

mkdir -p "$CONFIG_DIR" || {
    error "Could not create $CONFIG_DIR"
    exit 1
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
fi

for command_name in curl fzf; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        error "Required command not found: $command_name"
        exit 1
    fi
done

if [[ -n "${1:-}" ]]; then
    printf '%s\n' "$1" > "$M3U_URL_FILE"
    save_channels || exit 1
elif [[ -f "$CHANNELS_FILE" ]] &&
     find "$CHANNELS_FILE" -mmin +1440 -print -quit | grep -q .; then
    printf 'Updating channel list...\n'
    save_channels || exit 1
fi

if [[ ! -f "$CHANNELS_FILE" ]]; then
    error "No channels found. First run with an M3U URL."
    exit 1
fi

if ! choose_player; then
    exit 1
fi

trap cleanup EXIT INT TERM

channel_names=()
channel_urls=()

while IFS='|' read -r name url || [[ -n "${name:-}" ]]; do
    if [[ -n "${name:-}" && "${url:-}" =~ ^https?://.+ ]]; then
        channel_names+=("$name")
        channel_urls+=("$url")
    fi
done < "$CHANNELS_FILE"

if (( ${#channel_names[@]} == 0 )); then
    error "No valid channels in playlist. Update the playlist URL and try again."
    exit 1
fi

while true; do
    menu_items=("${channel_names[@]}" "[Quit]")

    selected="$(
        printf '%s\n' "${menu_items[@]}" |
            fzf --height 40% --reverse --prompt='Channel (Esc to quit): '
    )" || break

    [[ -n "$selected" ]] || break
    [[ "$selected" == "[Quit]" ]] && break

    selected_index=""

    for i in "${!channel_names[@]}"; do
        if [[ "${channel_names[$i]}" == "$selected" ]]; then
            selected_index="$i"
            break
        fi
    done

    if [[ -z "$selected_index" ]]; then
        error "Could not identify the selected channel."
        continue
    fi

    selected_url="${channel_urls[$selected_index]}"

    if [[ -z "$selected_url" || ! "$selected_url" =~ ^https?:// ]]; then
        error "Invalid URL for selected channel."
        continue
    fi

    # Selecting the playing channel again stops playback.
    if [[ -n "$ACTIVE_PLAYER_PID" ]] &&
       kill -0 "$ACTIVE_PLAYER_PID" 2>/dev/null &&
       [[ "$ACTIVE_CHANNEL_INDEX" == "$selected_index" ]]; then
        stop_active_player
        ACTIVE_CHANNEL_INDEX=""
        printf 'Playback stopped.\n'
        continue
    fi

    # Stop the current channel before starting the selected one.
    stop_active_player

    printf 'Playing with %s: %s\n' "$PLAYER_KIND" "$selected"

    if [[ "$PLAYER_KIND" == "vlc" ]]; then
        "$PLAYER_PATH" --no-one-instance --no-video-title-show \
            "$selected_url" >/dev/null 2>&1 &
    else
        "$PLAYER_PATH" --no-terminal --force-window=yes \
            "$selected_url" >/dev/null 2>&1 &
    fi

    ACTIVE_PLAYER_PID=$!
    ACTIVE_CHANNEL_INDEX="$selected_index"
done

exit 0
