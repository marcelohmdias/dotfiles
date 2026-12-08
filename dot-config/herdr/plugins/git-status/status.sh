#!/bin/sh

# --- Symbols ---
SYM_BRANCH=' '
SYM_HASH=':'
SYM_INSERTIONS=' '
SYM_DELETIONS=' '
SYM_MODIFIED=' '
SYM_AHEAD=' '
SYM_BEHIND=' '
SYM_UNTRACKED=' '
SYM_STAGED=' '
SYM_CONFLICT=' '
SYM_STASHED=' '

load_status() {
  porcelain=$(git status --porcelain=v2 --branch 2>/dev/null) || return 1
  IFS=' ' read -r ahead behind staged conflicts modified untracked <<EOF
$(printf "%s\n" "$porcelain" | awk '
  /^# branch\.ab / { ahead=$3; behind=$4; gsub(/\+/, "", ahead); gsub(/-/, "", behind) }
  /^[12] [MARCDU]./ { staged++ }
  /^[12] .[MARCDU]/ { modified++ }
  /^u / { conflicts++ }
  /^\? / { untracked++ }
  END { print ahead+0, behind+0, staged+0, conflicts+0, modified+0, untracked+0 }
')
EOF
}

format_branch() {
  branch=$(git symbolic-ref --short HEAD 2>/dev/null)
  [ -n "$branch" ] || branch="${SYM_HASH}$(git rev-parse --short HEAD 2>/dev/null)"
  printf '%s%s' "$SYM_BRANCH" "$branch"
}

format_divergence() {
  div=""
  [ "$behind" -gt 0 ] && div="${div}${SYM_BEHIND}${behind} "
  [ "$ahead" -gt 0 ] && div="${div}${SYM_AHEAD}${ahead} "
  [ -n "$div" ] && printf ' %s' "${div% }"
}

format_diff_stats() {
  IFS=' ' read -r ins del <<EOF
$(git diff --numstat HEAD 2>/dev/null | awk '{ins+=$1; del+=$2} END {print ins+0, del+0}')
EOF
  stats=""
  [ "$ins" -gt 0 ] && stats="${stats}${SYM_INSERTIONS}${ins} "
  [ "$del" -gt 0 ] && stats="${stats}${SYM_DELETIONS}${del} "
  [ -n "$stats" ] && printf ' %s' "${stats% }"
}

format_flags() {
  stashed=$(git rev-list --walk-reflogs --count refs/stash 2>/dev/null || echo 0)
  flags=""
  [ "$staged" -gt 0 ] && flags="${flags}${SYM_STAGED}${staged} "
  [ "$conflicts" -gt 0 ] && flags="${flags}${SYM_CONFLICT}${conflicts} "
  [ "$modified" -gt 0 ] && flags="${flags}${SYM_MODIFIED}${modified} "
  [ "$untracked" -gt 0 ] && flags="${flags}${SYM_UNTRACKED}${untracked} "
  [ "$stashed" -gt 0 ] && flags="${flags}${SYM_STASHED}${stashed} "
  [ -n "$flags" ] && printf ' %s' "${flags% }"
}

main() {
  cd "$HERDR_ACTIVE_PANE_CWD" 2>/dev/null || return 0
  load_status || return 0
  printf '%s%s%s%s\n' \
    "$(format_branch)" \
    "$(format_divergence)" \
    "$(format_diff_stats)" \
    "$(format_flags)"
}

main
