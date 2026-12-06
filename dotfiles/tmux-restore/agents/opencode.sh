opencode_exact=1

opencode_session() {
    local id db
    proc_args "$1" || return 1
    id=$(flag_value "-s --session" "${ARGV[@]}") || return 1
    [[ $id =~ ^ses_[[:alnum:]_-]+$ ]] || return 1
    db=$(opencode_db "$1") || return 1
    sqlite3 -readonly -cmd ".timeout 2000" "$db"         "SELECT id FROM session_v2 WHERE id = '$id' AND time_archived IS NULL;" |
        unique_line
}

opencode_continue() {
    printf '%s' "printf '%s\n' 'OpenCode: no recoverable pinned session ID; use the native session list.'"
}
