#!/bin/bash
SEARCH_DIR="${1:-$HOME/Repos}"
REPO=$(find "$SEARCH_DIR" -maxdepth 2 -mindepth 2 -type d 2>/dev/null | \
  while IFS= read -r dir; do
    git -C "$dir" rev-parse --git-dir &>/dev/null && echo "$dir"
  done | fzf --reverse --prompt="Project > ")

[ -z "$REPO" ] && exit 0

SESSION=$(basename "$REPO")

IS_NEW=false
if ! tmux has-session -t "=$SESSION" 2>/dev/null; then
  tmux new-session -d -s "$SESSION" -n _init
  IS_NEW=true
fi
tmux set-option -t "$SESSION" @repo_path "$REPO"

if [ -n "$TMUX" ]; then
  ~/.worktreePicker "$REPO"
else
  ~/.worktreePicker --no-switch "$REPO"
fi
WK_STATUS=$?

[ $WK_STATUS -eq 0 ] && $IS_NEW && tmux kill-window -t "$SESSION:_init" 2>/dev/null
[ $WK_STATUS -eq 0 ] && [ -z "$TMUX" ] && tmux attach-session -t "$SESSION"
