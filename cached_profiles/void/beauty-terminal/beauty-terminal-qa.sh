# shellcheck shell=bash
# QA & pnix-doctor contract for profile: beauty-terminal (void/xbps)

VERIFY_BINS="zsh"
VERIFY_SERVICES=""
VERIFY_ENV=""
QA_NEEDS_REBOOT=0
QA_NEEDS_GUI=0
QA_SCENARIOS="default"
QA_LAUNCH_CMD="zsh -c 'echo pnix-zsh-ok'"
QA_LAUNCH_WAIT=5
