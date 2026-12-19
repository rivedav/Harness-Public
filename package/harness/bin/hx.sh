#!/usr/bin/env bash
# harness/bin/hx.sh — one entry point, used by hx.cmd on Windows.
#   hx.sh init [--brief] | status [--json] | feature ... | learn ... | recall ... | catalog ...
#         | curate ... | score ... | doctor | role ... | skills [plan|apply --yes] | hook-stop | hook-secrets
set -u
case "${BASH_SOURCE[0]}" in */*) BIN="${BASH_SOURCE[0]%/*}";; *) BIN=.;; esac   # no process start (1.7.0)
cmd="${1:-init}"; [ $# -gt 0 ] && shift
case "$cmd" in
  init)         exec bash "$BIN/../init.sh" "$@";;
  status|feature|learn|recall|catalog|curate|score|doctor|role|skills) exec bash "$BIN/$cmd.sh" "$@";;
  hook-stop)    exec bash "$BIN/../hooks/stop_until_green.sh" "$@";;
  hook-secrets) exec bash "$BIN/../hooks/secrets_guardian.sh" "$@";;
  *) echo "hx: unknown command '$cmd' (init | status | feature | learn | recall | catalog | curate | score | doctor | role | skills | hook-stop | hook-secrets)" >&2; exit 1;;
esac
