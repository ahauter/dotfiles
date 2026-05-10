#!/bin/bash
SESSION=$(tmux display-message -p '#S' 2>/dev/null)
PANE_PATH=$(tmux display-message -p '#{pane_current_path}' 2>/dev/null)
GIT_ABS=$(git -C "$PANE_PATH" rev-parse --absolute-git-dir 2>/dev/null)

if [ -n "$GIT_ABS" ]; then
  BASE=$(echo "$GIT_ABS" | sed 's|/worktrees/.*$||')
  REPO="${BASE%/.git}"
fi

[ -z "$REPO" ] && exit 1

EXISTING=$(git -C "$REPO" worktree list --porcelain 2>/dev/null \
  | grep "^worktree" | awk '{print $2}' | grep -v "^${REPO}$")

# Show relative paths so slashed branches display fully
CHOICE=$(echo "$EXISTING" | while IFS= read -r wt; do
  [ -z "$wt" ] && continue
  echo "${wt#$REPO/}"
done | fzf --reverse --prompt="Remove worktree > ")

[ -z "$CHOICE" ] && exit 0

SELECTED_PATH=$(echo "$EXISTING" | grep -F "$REPO/$CHOICE")
[ -z "$SELECTED_PATH" ] && exit 1

WINDOW_NAME=$(basename "$CHOICE")

CONFIRM=$(printf "no\nyes" | fzf --reverse --prompt="Remove '$CHOICE'? > ")
[ "$CONFIRM" != "yes" ] && exit 0

# Run git cleanup before killing the tmux window so the popup isn't terminated mid-script
git -C "$REPO" worktree remove --force "$SELECTED_PATH"
git -C "$REPO" branch -d "$CHOICE" 2>/dev/null

tmux kill-window -t "$SESSION:$WINDOW_NAME" 2>/dev/null

exit 0
