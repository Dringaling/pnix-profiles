# shellcheck shell=bash
# QA & pnix-doctor contract for profile: copy-image-to-clipboard (void/xbps)
# Demonstrates multi-scenario VM seeding (qa_setup before T0), read-only verify(),
# and post-remove user-config preservation verification (qa_verify_remove).

VERIFY_BINS="pnix-copy-image"
VERIFY_SERVICES=""
VERIFY_ENV=""
QA_NEEDS_REBOOT=0
QA_NEEDS_GUI=1
QA_SCENARIOS="clean thunar nemo dolphin thunar+nemo thunar+dolphin nemo+dolphin all"

_copy_image_scenario_has() {
  local sc="$1" fm="$2"
  case "$sc" in
    all) return 0 ;;
    clean) return 1 ;;
    *"$fm"*) return 0 ;;
    *) return 1 ;;
  esac
}

qa_setup() {
  local sc="${1:-${PNIX_QA_SCENARIO:-clean}}"
  local -a pkgs=()
  _copy_image_scenario_has "$sc" thunar && pkgs+=(Thunar)
  _copy_image_scenario_has "$sc" nemo && pkgs+=(nemo)
  _copy_image_scenario_has "$sc" dolphin && pkgs+=(dolphin)

  if [ "${#pkgs[@]}" -gt 0 ]; then
    sudo xbps-install -Sy "${pkgs[@]}"
  fi

  # Seed an existing user custom action in Thunar uca.xml so T2 proves it survives removal.
  if _copy_image_scenario_has "$sc" thunar; then
    mkdir -p "${HOME}/.config/Thunar"
    cat > "${HOME}/.config/Thunar/uca.xml" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<actions>
<action>
  <icon>utilities-terminal</icon>
  <name>User custom keep</name>
  <unique-id>user-custom-keep</unique-id>
  <command>echo keep</command>
  <description>Pre-existing user action</description>
  <range>*</range>
  <patterns>*</patterns>
</action>
</actions>
EOF
  fi
}

qa_install() {
  local sc="${1:-${PNIX_QA_SCENARIO:-clean}}"
  if [ "$sc" = "clean" ]; then
    PNIX_COPY_IMAGE_MANAGERS=none pnix-install -y "$PNIX_QA_PROFILE"
  else
    pnix-install -y "$PNIX_QA_PROFILE"
  fi
}

verify() {
  local helper="${HOME}/.local/bin/pnix-copy-image"
  local uca="${HOME}/.config/Thunar/uca.xml"
  local nemo_act="${HOME}/.local/share/nemo/actions/pnix-copy-image.nemo_action"
  local dolphin_act="${HOME}/.local/share/kio/servicemenus/pnix-copy-image.desktop"
  local sc="${PNIX_QA_SCENARIO:-}"

  if [ -x "$helper" ] && bash -n "$helper" 2> /dev/null; then
    pnix_check_pass "copy_image.helper" "Helper script exists and passes bash -n"
  else
    pnix_check_fail "copy_image.helper" "Missing or invalid helper: ${helper}" "Run: pnix-install -f copy-image-to-clipboard"
  fi

  local expect_thunar=0 expect_nemo=0 expect_dolphin=0
  if [ "$sc" = "clean" ]; then
    expect_thunar=0
    expect_nemo=0
    expect_dolphin=0
  else
    if [ -n "$sc" ]; then
      _copy_image_scenario_has "$sc" thunar && expect_thunar=1
      _copy_image_scenario_has "$sc" nemo && expect_nemo=1
      _copy_image_scenario_has "$sc" dolphin && expect_dolphin=1
    fi
    # Also reflect any file manager already pre-installed on the base image (e.g. XFCE Thunar).
    command -v thunar > /dev/null 2>&1 && expect_thunar=1
    command -v nemo > /dev/null 2>&1 && expect_nemo=1
    command -v dolphin > /dev/null 2>&1 && expect_dolphin=1
  fi

  if [ "$expect_thunar" -eq 1 ]; then
    if [ -f "$uca" ] && grep -Fq '<unique-id>pnix-copy-image</unique-id>' "$uca"; then
      pnix_check_pass "copy_image.thunar" "Thunar custom action registered in uca.xml"
    else
      pnix_check_fail "copy_image.thunar" "Thunar custom action missing in ${uca}" "Run: pnix-install -f copy-image-to-clipboard"
    fi
  else
    if [ ! -f "$uca" ] || ! grep -Fq '<unique-id>pnix-copy-image</unique-id>' "$uca"; then
      pnix_check_pass "copy_image.thunar_absent" "No unexpected Thunar action when thunar is absent"
    else
      pnix_check_fail "copy_image.thunar_absent" "Unexpected Thunar action found in ${uca}" "Remove stale action"
    fi
  fi

  if [ "$expect_nemo" -eq 1 ]; then
    if [ -f "$nemo_act" ]; then
      pnix_check_pass "copy_image.nemo" "Nemo action created at ${nemo_act}"
    else
      pnix_check_fail "copy_image.nemo" "Expected Nemo action missing: ${nemo_act}" "Run: pnix-install -f copy-image-to-clipboard"
    fi
  else
    if [ ! -e "$nemo_act" ]; then
      pnix_check_pass "copy_image.nemo_absent" "No unexpected Nemo action when nemo is absent"
    else
      pnix_check_fail "copy_image.nemo_absent" "Unexpected Nemo action found: ${nemo_act}" "Remove stale action"
    fi
  fi

  if [ "$expect_dolphin" -eq 1 ]; then
    if [ -f "$dolphin_act" ]; then
      pnix_check_pass "copy_image.dolphin" "Dolphin service menu created at ${dolphin_act}"
    else
      pnix_check_fail "copy_image.dolphin" "Expected Dolphin action missing: ${dolphin_act}" "Run: pnix-install -f copy-image-to-clipboard"
    fi
  else
    if [ ! -e "$dolphin_act" ]; then
      pnix_check_pass "copy_image.dolphin_absent" "No unexpected Dolphin action when dolphin is absent"
    else
      pnix_check_fail "copy_image.dolphin_absent" "Unexpected Dolphin action found: ${dolphin_act}" "Remove stale action"
    fi
  fi
}

qa_verify_remove() {
  local sc="${1:-${PNIX_QA_SCENARIO:-clean}}"
  local uca="${HOME}/.config/Thunar/uca.xml"
  if _copy_image_scenario_has "$sc" thunar; then
    if [ -f "$uca" ] && grep -Fq '<unique-id>user-custom-keep</unique-id>' "$uca" \
      && ! grep -Fq '<unique-id>pnix-copy-image</unique-id>' "$uca"; then
      pnix_check_pass "copy_image.thunar_preserved" "Pre-existing user action preserved and pnix action stripped"
    else
      pnix_check_fail "copy_image.thunar_preserved" "Thunar uca.xml damaged or pnix action left behind" "Inspect ${uca}"
    fi
  fi
}
