#!/usr/bin/env bash
# Installs the pinned bake image's packages in a cloud session, on demand (P656c2a), so that
# scripts/prerender.sh --preflight passes there. NOT part of scripts/cloud/setup.sh, a hook or CI.
# The pins have one home, scripts/prerender.sh (read with --pins); nothing is pinned twice here.
# Idempotent: a package already at its pin is left alone. Installs:
#   apt packages   every pinned Debian package not at its pin, as name=version
#   Python         numpy and Pillow at their pins (pip, for the python3 that prerender.sh uses)
# It cannot change the OS, the Godot binary or the Python version: a mismatch there is exit 4.
# Usage: bash scripts/cloud/install-prerender.sh
# Needs: root for apt-get and pip, network access to archive.ubuntu.com and pypi.org.
# Exit:  0 ok (the preflight passes)
#        2 an argument was given
#        3 a tool is missing (apt-get, dpkg-query, python3)
#        4 an install failed, a pin it cannot install differs, or the preflight still fails
# Bash 3.2 compatible.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

[ "$#" -eq 0 ] || { echo "usage: bash scripts/cloud/install-prerender.sh" >&2; exit 2; }
for tool in apt-get dpkg-query python3; do
  command -v "$tool" >/dev/null 2>&1 || { echo "install-prerender: TOOL MISSING: $tool" >&2; exit 3; }
done

apt_wanted=()
pip_wanted=()
while IFS='|' read -r name want; do
  case "$name" in
    os | godot | python) ;;  # The preflight reports these; this script cannot install them.
    numpy | pillow)
      have="$(python3 -I -c "import importlib.metadata as m; print(m.version('$name'))" 2>/dev/null || true)"
      [ "$have" = "$want" ] || pip_wanted+=("$name==$want")
      ;;
    *)
      have="$(dpkg-query -W -f='${Version}' "$name" 2>/dev/null || true)"
      [ "$have" = "$want" ] || apt_wanted+=("$name=$want")
      ;;
  esac
done < <(bash scripts/prerender.sh --pins)

if [ "${#apt_wanted[@]}" -gt 0 ]; then
  echo "install-prerender: apt-get install ${apt_wanted[*]}"
  DEBIAN_FRONTEND=noninteractive apt-get update -qq || { echo "install-prerender: apt-get update failed" >&2; exit 4; }
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "${apt_wanted[@]}" \
    || { echo "install-prerender: apt-get install failed" >&2; exit 4; }
fi
if [ "${#pip_wanted[@]}" -gt 0 ]; then
  echo "install-prerender: pip install ${pip_wanted[*]}"
  python3 -m pip install -q --break-system-packages "${pip_wanted[@]}" \
    || { echo "install-prerender: pip install failed" >&2; exit 4; }
fi
bash scripts/prerender.sh --preflight || exit 4
