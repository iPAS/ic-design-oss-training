#!/bin/bash
#
# Source this before doing any course work:
#
#     source tools/env.sh
#
# It puts the locally built toolchain in tools/root ahead of the apt-installed
# copies and points the tools at the PDK chosen by PDK below.  Nothing here is global.

_TOOLS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_PROJ_DIR="$(dirname "${_TOOLS_DIR}")"

# The install tree.  This is the ONE definition of where the toolchain lives:
# build.sh reads it back from here, so the two can never disagree.
export EDA_ROOT="${_TOOLS_DIR}/root"

export PATH="${EDA_ROOT}/usr/bin:${PATH}"
export MANPATH="${EDA_ROOT}/usr/share/man:${MANPATH}"

# magic's launcher script resolves its Tcl startup files under ${CAD_ROOT}/magic/tcl.
# Set it explicitly so it can never fall back to the hardcoded /usr/local default.
export CAD_ROOT="${EDA_ROOT}/usr/lib"

# Where the PDKs live: ciel's own default.  If yours are elsewhere, do not edit
# this line -- put the override in tools/env.local.sh (git-ignored), e.g.
#     export PDK_ROOT=/data/pdk
export PDK_ROOT="${HOME}/.ciel"
#export PDK="sky130A"
export PDK="gf180mcuC"

# ciel and the other python helpers live in the project venv.  This is the ONE
# definition of where it lives; tools/venv_install.sh reads it back from here.
export VENV="${_PROJ_DIR}/venv"

# Settings for this machine only (PDK_ROOT, PDK, ...); never committed.
if [[ -f "${_TOOLS_DIR}/env.local.sh" ]]; then
    source "${_TOOLS_DIR}/env.local.sh"
fi

if [[ -f "${VENV}/bin/activate" ]]; then
    source "${VENV}/bin/activate"
else
    echo "NOTE: no python environment at ${VENV} -- run tools/venv_install.sh" >&2
fi

if [[ ! -d "${PDK_ROOT}/${PDK}" ]]; then
    echo "WARNING: PDK not found at ${PDK_ROOT}/${PDK}" >&2
    echo "         Is PDK_ROOT right (tools/env.local.sh), and its disk mounted?  xschem and magic will start" >&2
    echo "         but show no PDK libraries." >&2
fi

unset _TOOLS_DIR _PROJ_DIR
