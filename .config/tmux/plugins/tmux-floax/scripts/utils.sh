#!/usr/bin/env bash

envvar_value() {
    tmux showenv -g "$1" | cut -d '=' -f 2-
}

tmux_option_or_fallback() {
	local option_value
	option_value="$(tmux show-option -gqv "$1")"
	if [ -z "$option_value" ]; then
		option_value="$2"
	fi
	echo "$option_value"
}

FLOAX_WIDTH=$(envvar_value FLOAX_WIDTH)
FLOAX_HEIGHT=$(envvar_value FLOAX_HEIGHT)
FLOAX_BORDER_COLOR=$(envvar_value FLOAX_BORDER_COLOR)
FLOAX_TEXT_COLOR=$(envvar_value FLOAX_TEXT_COLOR)
CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLOAX_CHANGE_PATH=$(envvar_value FLOAX_CHANGE_PATH)
FLOAX_TITLE=$(envvar_value FLOAX_TITLE)
DEFAULT_TITLE=' FloaX: C-M-f 󰊓   C-M-r 󰑓   C-M-e 󱂬   C-M-u  '
FLOAX_SESSION_NAME=$(envvar_value FLOAX_SESSION_NAME)
DEFAULT_SESSION_NAME='scratch'
LOCKED_TITLE='Bindings locked. Unlock with [Ctrl-Alt-u]'

current_session_name() {
    tmux display-message -p '#{session_name}'
}

cleanup_bindings_if_inactive() {
    if [ -z "$FLOAX_SESSION_NAME" ]; then
        FLOAX_SESSION_NAME="$DEFAULT_SESSION_NAME"
    fi
    if [ "$(current_session_name)" != "$FLOAX_SESSION_NAME" ]; then
        unset_bindings
        tmux setenv -gu ORIGIN_SESSION 2>/dev/null || true
        tmux display-message -d 2000 "FloaX: inactive; bindings removed"
        return 1
    fi
    return 0
}

require_origin_session() {
    local origin
    origin="$(envvar_value ORIGIN_SESSION)"
    if [ -z "$origin" ]; then
        unset_bindings
        tmux display-message -d 2000 "FloaX: missing ORIGIN_SESSION; bindings removed"
        return 1
    fi
    return 0
}

set_bindings() {
    tmux bind -n C-M-f run "$CURRENT_DIR/zoom-options.sh full"
    tmux bind -n C-M-r run "$CURRENT_DIR/zoom-options.sh reset"
    tmux bind -n C-M-e run "$CURRENT_DIR/embed.sh embed"
    tmux bind -n C-M-u run "$CURRENT_DIR/zoom-options.sh toggle"
}

unset_bindings() {
    tmux unbind -n C-M-f
    tmux unbind -n C-M-r
    tmux unbind -n C-M-e
    tmux unbind -n C-M-u
    tmux setenv -gu FLOAX_TITLE_SAVED
    tmux setenv -g FLOAX_TITLE "$DEFAULT_TITLE"
}

tmux_version() {
  tmux -V | cut -d ' ' -f 2 | sed 's/[^0-9.]//g'
}

# Checks whether tmux version is >= 3.3
is_tmux_version_supported() {
    local version
    IFS='.' read -r -a version < <(tmux_version)

    if [ "${version[0]}" -gt 3 ]; then
        return 0
    fi

    # Minor version can be a number or alphanumeric, e.g. 3.3 vs 3.3a
    if [ "${version[0]}" -eq 3 ] && [ "${version[1]//[!0-9]}" -ge 3 ]; then
        return 0
    fi

    return 1
}

tmux_popup() {
    if [ -z "$FLOAX_SESSION_NAME" ]; then
        FLOAX_SESSION_NAME="$DEFAULT_SESSION_NAME"
    fi
    if is_tmux_version_supported; then
        if ! pop; then
            tmux setenv -g FLOAX_WIDTH "$(tmux_option_or_fallback '@floax-width' '80%')" 
            tmux setenv -g FLOAX_HEIGHT "$(tmux_option_or_fallback '@floax-height' '80%')"
            pop
        fi
    else
        tmux display-message \
            -d 2000 \
            "FloaX requires tmux version 3.3 or newer"
    fi
}

pop() {
    FLOAX_WIDTH=$(envvar_value FLOAX_WIDTH)
    FLOAX_HEIGHT=$(envvar_value FLOAX_HEIGHT)

    FLOAX_TITLE=$(envvar_value FLOAX_TITLE)
    if [ -z "$FLOAX_TITLE" ]; then
        FLOAX_TITLE="$DEFAULT_TITLE"
    fi

    FLOAX_SESSION_NAME=$(envvar_value FLOAX_SESSION_NAME)
    if [ -z "$FLOAX_SESSION_NAME" ]; then
        FLOAX_SESSION_NAME="$DEFAULT_SESSION_NAME"
    fi

    ORIGIN_SESSION=$(envvar_value ORIGIN_SESSION)
    POPUP_CLIENT=$(envvar_value FLOAX_POPUP_CLIENT)
    if [ -n "$POPUP_CLIENT" ] && ! tmux list-clients -F '#{client_name}' 2>/dev/null | grep -qx "$POPUP_CLIENT"; then
        POPUP_CLIENT=""
    fi
    if [ -z "$POPUP_CLIENT" ] && [ -n "$ORIGIN_SESSION" ]; then
        POPUP_CLIENT=$(tmux list-clients -t "$ORIGIN_SESSION" -F '#{client_activity} #{client_name}' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
    fi
    popup_args=()
    if [ -n "$POPUP_CLIENT" ]; then
        popup_args+=(-c "$POPUP_CLIENT")
    fi

    tmux set-option -t "$FLOAX_SESSION_NAME" detach-on-destroy on
    tmux popup "${popup_args[@]}" \
        -S fg="$FLOAX_BORDER_COLOR" \
        -s fg="$FLOAX_TEXT_COLOR" \
        -T "$FLOAX_TITLE" \
        -w "$FLOAX_WIDTH" \
        -h "$FLOAX_HEIGHT" \
        -b rounded \
        -E \
        "tmux attach-session -t \"$FLOAX_SESSION_NAME\"" 
}
