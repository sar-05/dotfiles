# shellcheck shell=bash
#
# ~/.bashrc
#

# User specific environment
if ! [[ "$PATH" =~ "$HOME/.local/bin:$HOME/bin:" ]]; then
    PATH="$HOME/.local/bin:$HOME/bin:$PATH"
fi
export PATH

# Source global definitions
if [ -f /etc/bashrc ]; then
    . /etc/bashrc
fi

# If not running interactively, don't source the next part
[[ $- != *i* ]] && return

# vi mode
set -o vi

# coreutil aliases
alias ls='ls --color=auto'
alias grep='grep --color=auto'

# interactive prompt coloring based on last exit code
PROMPT_DIRTRIM=2
PROMPT_COMMAND='PS1="\[\e[01;32m\]\u@\h \[$([ $? -eq 0 ] && echo "\e[34m" || echo "\e[31m")\]\w \$\[\e[0m\] "'

# drop-in configuration files
if [ ! -d ~/.bashrc.d ]; then
	mkdir ~/.bashrc.d
fi
for rc in ~/.bashrc.d/*; do
    if [ -f "$rc" ]; then
        . "$rc"
    fi
done
unset rc
