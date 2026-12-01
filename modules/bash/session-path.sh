if [ -n "${WSL_DISTRO_NAME:-}" ]; then
  PATH=$(printf '%s' "$PATH" | tr ':' '\n' | grep -v '^/mnt/[a-z]/' | paste -sd ':')
  export PATH
fi
