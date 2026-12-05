copilot_value_flags="-r --resume --session-id --connect --model --agent --config-dir --add-dir -p --prompt -i --interactive --name"
copilot_drop_flags="-r --resume --session-id --connect --continue -p --prompt -i --interactive --name"

copilot_exact=1

copilot_match() {
	[[ $(proc_comm "$1") == copilot || $(proc_name "$1") == copilot ]] && proc_args "$1" || return 1
	case $(first_word copilot "${ARGV[@]}") in
	sessions | login | logout | help | version) return 1 ;;
	esac
	local arg
	for arg in "${ARGV[@]}"; do
		case $arg in -p | --prompt | --prompt=* | -v | --version | -h | --help) return 1 ;; esac
	done
}

copilot_home() {
	local dir
	proc_args "$1" && dir=$(flag_value "--config-dir" "${ARGV[@]}" 2> /dev/null) && [[ -n $dir ]] && { printf '%s\n' "$dir"; return 0; }
	dir=$(proc_env "$1" COPILOT_HOME 2> /dev/null || true)
	printf '%s\n' "${dir:-$HOME/.copilot}"
}

copilot_resumable() {
	[[ -s $1/events.jsonl || -f $1/session.db ]]
}

copilot_session() {
	local home p lock dir sid m best="" best_m=0
	home=$(copilot_home "$1")
	for p in "$1" $(proc_descendants "$1"); do
		for lock in "$home/session-state"/*/"inuse.$p.lock"; do
			[[ -f $lock ]] || continue
			dir=${lock%/*}
			sid=${dir##*/}
			[[ $sid =~ ^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$ ]] || continue
			copilot_resumable "$dir" || continue
			m=$(file_mtime "$lock") || continue
			if ((m >= best_m)); then
				best=$sid
				best_m=$m
			fi
		done
	done
	if [[ -n $best ]]; then
		printf '%s\n' "$best"
		return 0
	fi
	proc_args "$1" || return 1
	sid=$(flag_value "-r --resume --session-id" "${ARGV[@]}" | grep -E '^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$') || return 1
	copilot_resumable "$home/session-state/$sid" && printf '%s\n' "$sid"
}

copilot_resume() {
	proc_args "$1" || return 1
	printf 'copilot --resume=%s%s' "$2" "$(keep_flags copilot "${ARGV[@]}")"
}

copilot_continue() {
	proc_args "$1" || return 1
	printf 'copilot%s' "$(keep_flags copilot "${ARGV[@]}")"
}
