# shellcheck shell=bash
# QA & pnix-doctor contract for profile: syncthing (void/xbps)

VERIFY_BINS="syncthing"
VERIFY_SERVICES=""
VERIFY_ENV=""
QA_NEEDS_REBOOT=0
QA_NEEDS_GUI=0
QA_SCENARIOS="default"
QA_LAUNCH_CMD="syncthing generate"
QA_LAUNCH_WAIT=10
