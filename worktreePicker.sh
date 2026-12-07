#!/bin/bash
CD_MODE=false
SWITCH_CLIENT=true

if [ "$1" = "--no-switch" ]; then
  SWITCH_CLIENT=false
  shift
fi

_repo_from_git_dir() {
  local git_abs="$1"
  local base
  base=$(echo "$git_abs" | sed 's|/worktrees/.*$||')
  echo "${base%/.git}"
}

if [ "$1" = "--cd" ]; then
  CD_MODE=true
  SESSION=$(tmux display-message -p '#S' 2>/dev/null)
  GIT_ABS=$(git rev-parse --absolute-git-dir 2>/dev/null)
  [ -n "$GIT_ABS" ] && REPO=$(_repo_from_git_dir "$GIT_ABS")
elif [ -n "$1" ]; then
  REPO="$1"
  SESSION=$(basename "$REPO")
else
  SESSION=$(tmux display-message -p '#S' 2>/dev/null)
  PANE_PATH=$(tmux display-message -p '#{pane_current_path}' 2>/dev/null)
  GIT_ABS=$(git -C "$PANE_PATH" rev-parse --absolute-git-dir 2>/dev/null)
  [ -n "$GIT_ABS" ] && REPO=$(_repo_from_git_dir "$GIT_ABS")
fi

[ -z "$REPO" ] && exit 1

EXISTING=$(git -C "$REPO" worktree list --porcelain 2>/dev/null \
  | grep "^worktree" | awk '{print $2}' | grep -v "^${REPO}$")

DISPLAY=$(echo "$EXISTING" | while IFS= read -r wt; do
  [ -z "$wt" ] && continue
  echo "${wt#$REPO/}"
done)

CHOICE=$(printf "%s\n[+ new]" "$DISPLAY" \
  | fzf --reverse --prompt="Worktree > ")

[ -z "$CHOICE" ] && exit 0

if [ "$CHOICE" = "[+ new]" ]; then
  BRANCH_RESULT=$(git -C "$REPO" branch --format='%(refname:short)' 2>/dev/null \
    | fzf --reverse --print-query --prompt="Branch (type to create new) > ")
  QUERY=$(echo "$BRANCH_RESULT" | head -1)
  SELECTED=$(echo "$BRANCH_RESULT" | sed -n '2p')
  BRANCH=${SELECTED:-$QUERY}
  [ -z "$BRANCH" ] && exit 0

  WORKTREE_PATH="$REPO/$BRANCH"
  if [ ! -d "$WORKTREE_PATH" ]; then
    if git -C "$REPO" show-ref --verify --quiet "refs/heads/$BRANCH"; then
      git -C "$REPO" worktree add "$WORKTREE_PATH" "$BRANCH"
    else
      git -C "$REPO" worktree add -b "$BRANCH" "$WORKTREE_PATH"
    fi
  fi
  SELECTED_PATH="$WORKTREE_PATH"
  WINDOW_NAME=$(basename "$BRANCH")
else
  SELECTED_PATH=$(echo "$EXISTING" | grep -F "$REPO/$CHOICE")
  WINDOW_NAME=$(basename "$CHOICE")
fi

[ -z "$SELECTED_PATH" ] && exit 1

if $CD_MODE; then
  echo "$SELECTED_PATH"
  exit 0
fi

if ! tmux select-window -t "$SESSION:$WINDOW_NAME" 2>/dev/null; then
  tmux new-window -t "$SESSION" -n "$WINDOW_NAME" -c "$SELECTED_PATH"
fi
tmux set-option -w -t "$SESSION:$WINDOW_NAME" @base_path "$SELECTED_PATH"

if $SWITCH_CLIENT; then
  # Get the real (non-popup) client to switch after the popup closes
  CLIENT=$(tmux list-clients -F '#{client_flags}|#{client_name}' 2>/dev/null \
    | grep -v 'popup' | cut -d'|' -f2 | head -1)

  tmux switch-client -c "$CLIENT" -t "$SESSION:$WINDOW_NAME"
fi
