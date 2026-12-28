# shellcheck shell=bash
# QA & pnix-doctor contract for profile: wine (void/xbps)

VERIFY_BINS="wine wineboot"
VERIFY_SERVICES=""
VERIFY_ENV=""
QA_NEEDS_REBOOT=0
QA_NEEDS_GUI=0
QA_SCENARIOS="default"
QA_LAUNCH_CMD="WINEDLLOVERRIDES='mscoree,mshtml=' wineboot --init"
QA_LAUNCH_WAIT=15
