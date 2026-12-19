#!/usr/bin/env bash
# bin/hm.sh — one entry point for the main harness, used by hm.cmd on Windows.
#   hm.sh scan | install | install-all | install-main | uninstall | sync | status [--json] | report | scorecard
#         | learn "..." | curate ... | catalog [add "..."] | skills [--json]
set -u
BIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cmd="${1:-status}"; [ $# -gt 0 ] && shift
case "$cmd" in
  install|install-all|install-main|scan|uninstall|sync|status|learn|report|curate|scorecard|catalog|skills) exec bash "$BIN/$cmd.sh" "$@";;
  *) echo "hm: unknown command '$cmd' (scan | install | install-all | install-main | uninstall | sync | status | report | scorecard | learn | curate | catalog | skills)" >&2; exit 1;;
esac
