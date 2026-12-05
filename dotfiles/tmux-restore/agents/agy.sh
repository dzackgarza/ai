agy_value_flags="--agent --conversation --effort --log-file --mode --model --project --prompt-interactive -r --resume --settings"
agy_drop_flags="--continue --conversation --log-file --new-project --prompt-interactive -r --resume"

agy_exact=1

agy_match() {
	[[ $(proc_comm "$1") == agy || $(proc_name "$1") == agy ]] && proc_args "$1" || return 1
	case $(first_word agy "${ARGV[@]}") in
	changelog | conversations | help | version) return 1 ;;
	esac
	local arg
	for arg in "${ARGV[@]}"; do
		case $arg in -p | --prompt | --prompt=* | --print | -v | --version | -h | --help) return 1 ;; esac
	done
}

agy_log_session() {
	awk '
		match($0, /(Streaming conversation |Starting conversation update stream for )([0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})/, m) {
			seen = 1
			sid = m[2]
			next
		}
		match($0, /Full redraw completed \([^)]*\) for conversation ([0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})?[[:space:]]*\(epoch/, m) {
			seen = 1
			sid = m[1]
		}
		END {
			if (seen) {
				print "SEEN:" sid
			}
		}
	' "$1" 2> /dev/null
}

agy_session() {
	local f log_arg cwd="" res seen=0 sid=""
	proc_args "$1" || return 1
	log_arg=$(flag_value "--log-file" "${ARGV[@]}" 2> /dev/null || true)
	if [[ -n $log_arg && $log_arg != /* ]]; then
		cwd=$(proc_cwd "$1" 2> /dev/null || true)
		[[ -n $cwd ]] && log_arg="$cwd/$log_arg"
	fi
	while IFS= read -r f; do
		f=${f% (deleted)}
		[[ -f $f ]] || continue
		if [[ $f == */antigravity-cli/log/cli-*.log || ( -n $log_arg && $f == "$log_arg" ) ]]; then
			res=$(agy_log_session "$f")
			if [[ $res == SEEN:* ]]; then
				seen=1
				sid=${res#SEEN:}
				break
			fi
		fi
	done < <(proc_open_files "$1")
	if ((seen)); then
		[[ -n $sid ]] && printf '%s\n' "$sid"
		return 0
	fi
	flag_value "--conversation --resume -r" "${ARGV[@]}" | grep -E '^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$'
}

agy_resume() {
	proc_args "$1" || return 1
	printf 'agy --conversation %s%s' "$2" "$(keep_flags agy "${ARGV[@]}")"
}

agy_continue() {
	proc_args "$1" || return 1
	printf 'agy%s' "$(keep_flags agy "${ARGV[@]}")"
}
