#!/bin/sh
printf '\033c\033]0;%s\a' Rush
base_path="$(dirname "$(realpath "$0")")"
"$base_path/Rush.x86_64" "$@"
