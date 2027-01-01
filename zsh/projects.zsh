_projects_command_not_found() {
  if (( $# == 2 )) && [[ "$2" == codex && "$1" =~ '^[a-zA-Z0-9][a-zA-Z0-9._-]*$' ]] && whence -p projects >/dev/null; then
    command projects open "$1"
    return $?
  fi
  if (( $+functions[_projects_previous_command_not_found] )); then
    _projects_previous_command_not_found "$@"
    return $?
  fi
  print -ru2 -- "zsh: command not found: $1"
  return 127
}

if [[ ${functions[command_not_found_handler]-} != ${functions[_projects_command_not_found]} ]]; then
  if (( $+functions[command_not_found_handler] )); then
    functions -c command_not_found_handler _projects_previous_command_not_found || return
  fi
  functions -c _projects_command_not_found command_not_found_handler
fi
