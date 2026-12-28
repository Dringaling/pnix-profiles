# shellcheck shell=bash
# QA & pnix-doctor contract for profile: tmux (void/xbps)

VERIFY_BINS="tmux tailscale ssh cloudflared pnix-tailscale-login"
VERIFY_SERVICES=""
VERIFY_ENV=""
QA_NEEDS_REBOOT=0
QA_NEEDS_GUI=0
QA_SCENARIOS="default"
QA_LAUNCH_CMD="tmux -L pnix-qa new-session -d -s qa 'sleep 1' && tmux -L pnix-qa list-sessions >/dev/null && tmux -L pnix-qa kill-server"

verify() {
  if tmux -V > /dev/null 2>&1; then
    pnix_check_pass "tmux.version" "$(tmux -V 2> /dev/null)"
  else
    pnix_check_fail "tmux.version" "tmux -V failed" "Reinstall profile: pnix-install -f tmux"
  fi
  if [ -f "${HOME}/.tmux.conf" ] && grep -Fq "pnix" "${HOME}/.tmux.conf"; then
    pnix_check_pass "tmux.conf" "${HOME}/.tmux.conf deployed by pnix"
  else
    pnix_check_warn "tmux.conf" "${HOME}/.tmux.conf missing pnix block" "Run: pnix-install -f tmux"
  fi
}
