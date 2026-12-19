# SPDX-License-Identifier: GPL-2.0-only
# Text modifiers. Needs TERM set. RESET also clears colors.

BOLD=$(tput bold)
DIM=$(tput dim)
REVERSE=$(tput rev)
BLINK=$(tput blink)
INVISIBLE=$(tput invis)

ITALIC=$(tput sitm)
ITALIC_OFF=$(tput ritm)

UNDERLINE=$(tput smul)
UNDERLINE_OFF=$(tput rmul)

STANDOUT=$(tput smso)
STANDOUT_OFF=$(tput rmso)

STRIKE=$(tput smxx)
STRIKE_OFF=$(tput rmxx)

ALTCHARSET=$(tput smacs)
ALTCHARSET_OFF=$(tput rmacs)

RESET=$(tput sgr0)
