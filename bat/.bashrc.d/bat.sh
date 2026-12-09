if command -v bat >/dev/null; then
  export BAT_THEME=vague
  export LESSCOLORIZER='bat --color=always --style=plain'
  export LESS=-R
fi

