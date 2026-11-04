#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'Usage: %s <programme-directory> <term> [term ...]\n' "${0##*/}" >&2
  printf 'Example: %s "Demo Config V2/Demo Configs/demo-originator.mannjal/TASKS - Lender Eligibility Program" "CIBIL" "credit_score"\n' "${0##*/}" >&2
  exit 64
}

[[ $# -ge 2 ]] || usage

programme_dir=$1
shift

[[ -d "$programme_dir" ]] || {
  printf 'Programme directory not found: %s\n' "$programme_dir" >&2
  exit 66
}

command -v rg >/dev/null 2>&1 || {
  printf 'ripgrep (rg) is required.\n' >&2
  exit 69
}

classify() {
  case $1 in
    */udc.exs) printf 'UDC / stages / task bindings -> dash-udc-authoring, dash-task-authoring' ;;
    */rbac/*) printf 'RBAC -> dash-rbac-authoring' ;;
    *summary*.exs|*bre*.exs) printf 'BRE or summary action -> dash-summary-action-authoring' ;;
    *extract*.exs|*cam*.exs) printf 'Action / extraction -> dash-action-authoring' ;;
    *) printf 'Inspect family and route from source evidence' ;;
  esac
}

printf '# Dash change-impact discovery\n\n'
printf 'Programme: `%s`\n\n' "$programme_dir"
printf 'This output identifies candidates. Read the source before marking a relationship as confirmed.\n\n'
printf '## Source-family inventory\n\n'
while IFS= read -r source_file; do
  printf -- '- `%s` — %s\n' "$source_file" "$(classify "$source_file")"
done < <(find "$programme_dir" -type f \( -name '*.exs' -o -name '*.ex' -o -name '*.json' \) | sort)

for term in "$@"; do
  printf '\n## Exact matches: `%s`\n\n' "$term"
  matches=$(rg -n -i -F --glob '*.exs' --glob '*.ex' --glob '*.json' --glob '*.md' --max-count 30 "$term" "$programme_dir" || true)

  if [[ -z "$matches" ]]; then
    printf 'No exact source match. Search aliases and the policy term before treating this as unaffected.\n'
  else
    printf '%s\n' "$matches"
  fi
done

printf '\n## Required manual checks\n\n'
printf '%s\n' '- Trace each matched value from capture/extraction to decision and display.'
printf '%s\n' '- Inspect duplicate rules, UI labels, task/stage bindings, exports, and access controls.'
printf '%s\n' '- Classify candidates as must change, verify, or unaffected; record source evidence and confidence.'
