if command -v git >/dev/null; then
	alias gr='cd $(git rev-parse --show-toplevel)'
fi

