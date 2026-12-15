#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_NAME="${BASH_SOURCE[0]##*/}"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
readonly SCRIPT_DIR SCRIPT_NAME XDG_CONFIG_HOME XDG_DATA_HOME

die() {
	printf '\033[31mError: %s\033[0m\n' "$*" >&2
	return 1
}

warn() {
	printf '\033[33mWarning: %s\033[0m\n' "$*" >&2
}

usage() {
	cat <<-EOF
		Usage: ./$SCRIPT_NAME <deploy|remove> <--all | MODULE ...>
		       ./$SCRIPT_NAME help
	EOF
}

if [[ "$HOME" != /* ]]; then
	die 'HOME must be set to an absolute path'
fi

if [[ "$XDG_CONFIG_HOME" != /* ]]; then
	die 'XDG_CONFIG_HOME must be an absolute path'
fi

if [[ "$XDG_DATA_HOME" != /* ]]; then
	die 'XDG_DATA_HOME must be an absolute path'
fi

declare -Ar REGISTRY=(
	[CONFIG_DIRS]="$XDG_CONFIG_HOME"
	[BASH_DROP_IN_FILES]="$HOME/.bashrc.d"
	[HOME_FILES]="$HOME"
	[DESKTOP_FILES]="$XDG_DATA_HOME/applications"
)

MODULES=()
for dir in "$SCRIPT_DIR"/*; do
	if [[ -f "$dir/.module" ]]; then
		MODULES+=("${dir##*/}")
	fi
done
unset dir
readonly MODULES

is_module() {
	local requested=$1
	local module

	for module in "${MODULES[@]}"; do
		if [[ "$requested" == "$module" ]]; then
			return 0
		fi
	done

	die "Module $requested wasn't found in the repo"
}

SELECTED_MODULES=()

select_modules() {
	local requested selected duplicate

	SELECTED_MODULES=()

	if (($# == 0)); then
		die 'No modules selected; use --all or specify at least one module'
	fi

	if [[ "$1" == '--all' ]]; then
		if (($# != 1)); then
			die '--all cannot be combined with module names or other selections'
		fi
		SELECTED_MODULES=("${MODULES[@]}")
		return 0
	fi

	for requested in "$@"; do
		if [[ "$requested" == '--all' ]]; then
			die '--all cannot be combined with module names or other selections'
		fi

		is_module "$requested"
		duplicate=0

		for selected in "${SELECTED_MODULES[@]}"; do
			if [[ "$requested" == "$selected" ]]; then
				warn "Module $requested was selected more than once; skipping duplicate"
				duplicate=1
				break
			fi
		done

		if ((duplicate == 0)); then
			SELECTED_MODULES+=("$requested")
		fi
	done
}

validate_module() {
	local array_name declaration item
	local item_count=0

	for array_name in "${!REGISTRY[@]}"; do
		if ! declaration=$(declare -p "$array_name" 2>/dev/null); then
			continue
		fi

		if [[ "$declaration" != declare\ -a* ]]; then
			die "Module $MODULE_NAME must define $array_name as an indexed array"
		fi

		local -n items="$array_name"
		item_count=$((item_count + ${#items[@]}))

		for item in "${items[@]}"; do
			if [[ -z "$item" ]]; then
				die "Module $MODULE_NAME contains an empty path in $array_name"
			fi

			if [[ "$item" == /* ]]; then
				die "Module $MODULE_NAME contains an absolute path in $array_name: $item"
			fi

			if [[ "/$item/" == *"/./"* || "/$item/" == *"/../"* ]]; then
				die "Module $MODULE_NAME contains an invalid path in $array_name: $item"
			fi
		done
	done

	if ((item_count == 0)); then
		die "Module $MODULE_NAME does not declare any configuration items"
	fi
}

load_module() {
	if (($# != 1)); then
		die 'load_module expects one module name'
	fi

	MODULE_NAME=$1
	MODULE_DIR="$SCRIPT_DIR/$MODULE_NAME"
	readonly MODULE_NAME MODULE_DIR

	# shellcheck disable=SC1091
	source "$MODULE_DIR/.module"
	validate_module
}

deploy_item() {
	local source=$1
	local target=$2

	if [[ -L "$target" ]]; then
		if [[ "$(readlink -- "$target")" == "$source" ]]; then
			printf 'Already linked: %s\n' "$target"
			return 0
		fi
		die "$target is a symlink to another location"
	fi

	if [[ -e "$target" ]]; then
		die "$target already exists and is not managed by this script"
	fi

	mkdir -p -- "$(dirname -- "$target")"
	ln -s -- "$source" "$target"
	printf 'Linked: %s -> %s\n' "$target" "$source"
}

remove_item() {
	local source=$1
	local target=$2

	if [[ -L "$target" ]]; then
		if [[ "$(readlink -- "$target")" == "$source" ]]; then
			rm -- "$target"
			printf 'Removed: %s\n' "$target"
		else
			warn "Skipped (not managed by this script): $target"
		fi
	elif [[ -e "$target" ]]; then
		warn "Skipped (not managed by this script): $target"
	else
		printf 'Already absent: %s\n' "$target"
	fi
}

process_item() {
	local action=$1
	local array_name=$2
	local item=$3
	local source="$MODULE_DIR/$item"
	local target="${REGISTRY[$array_name]}/$item"

	if [[ "$action" == deploy ]]; then
		case "${array_name##*_}" in
		FILES)
			if [[ ! -f "$source" ]]; then
				die "Required file is missing or invalid: $source"
			fi
			;;
		DIRS)
			if [[ ! -d "$source" ]]; then
				die "Required directory is missing or invalid: $source"
			fi
			;;
		*)
			die "Cannot determine source kind for $array_name"
			;;
		esac
	fi

	case "$action" in
	deploy) deploy_item "$source" "$target" ;;
	remove) remove_item "$source" "$target" ;;
	*)
		die "Unsupported item action: $action"
		;;
	esac
}

apply_module() {
	local action=$1
	local array_name item

	for array_name in "${!REGISTRY[@]}"; do
		declare -p "$array_name" &>/dev/null || continue
		local -n items="$array_name"

		for item in "${items[@]}"; do
			process_item "$action" "$array_name" "$item"
		done
	done
}

op="${1:-}"
if (($# > 0)); then
	shift
fi

case "$op" in
deploy | remove)
	select_modules "$@"
	for module in "${SELECTED_MODULES[@]}"; do
		(
			load_module "$module"
			apply_module "$op"
		)
	done
	;;
-h | --help | help)
	usage
	;;
*)
	usage >&2
	exit 1
	;;
esac
