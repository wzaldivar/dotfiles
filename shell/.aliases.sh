if command -v lsd >/dev/null 2>&1; then
  alias ls=lsd

  alias la='lsd -a'
  alias ll='lsd -l'
  alias lla='lsd -la'
  alias lr='lsd -R'
  alias llr='lsd -lR'
  alias lar='lsd -aR'
  alias llar='lsd -laR'
fi

if command -v nvim >/dev/null 2>&1; then
  alias vi=nvim
  alias vim=nvim
fi

alias ..='cd ..'
alias ..2='cd ../..'
alias ..3='cd ../../..'
alias home='cd "$HOME"'
alias dev='go_dir "$HOME/dev"'
alias rmdirf='rm -rfv'

alias clone='git clone'
alias fetch='git fetch'
alias pull='git pull'
alias push='git push'
alias merge='git merge'
alias branch='git checkout -b'
alias lsb='git branch -l'
alias rmbranch='git branch -D'
alias checkout='git checkout'
alias rebase='git rebase'
alias stash='git stash'
alias stage='git add'
alias hard='git reset --hard'
alias commit='git commit'
alias commitm='git commit -m'

# A function, not an alias: zsh-syntax-highlighting can't statically resolve
# $EDITOR to a command and would mark the whole alias as unknown (red).
# Falls back to nvim, or vi when nvim isn't installed.
zshconf() {
  local editor=$EDITOR
  if [[ -z $editor ]]; then
    if command -v nvim >/dev/null 2>&1; then editor=nvim; else editor=vi; fi
  fi
  $editor "$HOME/.zshrc"
}

if command -v docker >/dev/null 2>&1; then
  alias compose='docker compose'
  alias cup='docker compose up'
  alias cdown='docker compose down'
  alias clogs='docker compose logs'
fi

repo() {
  local RED='\033[0;31m'
  local NC='\033[0m'

  local directory=${1:-.}
  local target="$directory"

  while [[ ! -d "$target" ]]; do
    target=$(dirname "$target")
  done

  if git -C "$target" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "${RED}Error:${NC} Already inside a git repository" >&2
    return 1
  fi

  mkdir -p "$directory" && cd "$directory" && git init
}

mkcd() {
  mkdir -p "$1" && cd "$1"
}

go_dir() {
  cd "$1" || return 1

  if command -v lsd >/dev/null 2>&1; then
    lsd -la
  else
    ls -la
  fi
}

groot() {
  local RED='\033[0;31m'
  local NC='\033[0m'

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "${RED}Error:${NC} Not inside a git repository" >&2
    return 1
  fi

  go_dir "$(git rev-parse --show-toplevel)"
}

lsbranches() {
  local RED='\033[0;31m'
  local GREEN='\033[0;32m'
  local YELLOW='\033[0;33m'
  local BLUE='\033[0;34m'
  local NC='\033[0m'

  local fetch=0 directory
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --fetch) fetch=1 ;;
      -*) echo "${RED}Error:${NC} unknown option '$1'" >&2; return 1 ;;
      *) directory=$1 ;;
    esac
    shift
  done
  directory=${directory:-.}

  if [[ ! -d "$directory" ]]; then
    echo "${RED}Error:${NC} '$directory' is not a directory" >&2
    return 1
  fi

  local dir toplevel name branch upstream track state color entry
  local entries=()
  local name_width=0 branch_width=0

  while IFS= read -r dir; do
    toplevel=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || continue
    [[ "$toplevel" == "$(cd "$dir" && pwd -P)" ]] || continue

    name=$(basename "$dir")
    if [[ $fetch -eq 1 ]]; then
      git -C "$dir" fetch --quiet --prune 2>/dev/null ||
        echo "${YELLOW}Warning:${NC} fetch failed for $name" >&2
    fi
    if branch=$(git -C "$dir" symbolic-ref --quiet --short HEAD 2>/dev/null); then
      # Tracking state as git knows it locally (fresh only with --fetch): upstream and ahead/behind/gone.
      IFS=$'\t' read -r upstream track < <(git -C "$dir" for-each-ref \
        --format='%(upstream:short)%09%(upstream:track,nobracket)' "refs/heads/$branch")
      if [[ -z "$upstream" ]]; then
        state="no upstream"; color=$YELLOW
      elif [[ -z "$track" ]]; then
        state="up to date with $upstream"; color=$GREEN
      elif [[ "$track" == gone ]]; then
        state="$upstream gone"; color=$RED
      elif [[ "$track" == *behind* ]]; then
        state="$track $upstream"; color=$RED
      else
        state="$track $upstream"; color=$YELLOW
      fi
    else
      branch="detached@$(git -C "$dir" rev-parse --short HEAD 2>/dev/null)"
      state="detached"; color=$YELLOW
    fi

    entries+=("$name"$'\t'"$branch"$'\t'"$color"$'\t'"$state")
    [[ ${#name} -gt $name_width ]] && name_width=${#name}
    [[ ${#branch} -gt $branch_width ]] && branch_width=${#branch}
  done < <(find "$directory" -mindepth 1 -maxdepth 1 -type d | sort)

  if [[ ${#entries[@]} -eq 0 ]]; then
    echo "${YELLOW}No git repositories found in${NC} $directory"
    return 0
  fi

  for entry in "${entries[@]}"; do
    IFS=$'\t' read -r name branch color state <<< "$entry"
    printf "${GREEN}%-*s${NC}  ${BLUE}%-*s${NC}  ${color}%s${NC}\n" \
      "$name_width" "$name" "$branch_width" "$branch" "$state"
  done
}

initial_git() {
  local RED='\033[0;31m'
  local GREEN='\033[0;32m'
  local BLUE='\033[0;34m'
  local NC='\033[0m'
  local response

  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "${RED}Error:${NC} Already inside a git repository" >&2
    return 1
  fi

  echo "Are you sure you want to add all files in ${BLUE}$(pwd)${NC} to a git repo? ${GREEN}(y/N)${NC}"
  read -r response
  if [[ ! "$response" =~ ^[Yy]$ ]]; then
    echo "Cancelled"
    return 0
  fi

  git init
  git add -A
  git commit -m "initial"
}

init_python() {
  local py_version="$1"
  local venv_path="${2:-.venv}"
  local file="${3:-mise.toml}"

  if [ -z "$py_version" ]; then
    echo "Usage: init_python <python_version> [venv_path] [file]"
    return 1
  fi

  if ! command -v mise >/dev/null 2>&1; then
    echo "Error: mise is not installed" >&2
    return 1
  fi

  {
    echo "[tools]"
    echo "python = \"$py_version\""
    echo
    echo "[env]"
    echo "_.python.venv = { path = \"$venv_path\", create = true }"
  } >"$file"

  echo "Python $py_version venv at '$venv_path' configured in $file"

  mise trust "$file"
  mise install
}

help_aliases() {
  local RED='\033[0;31m'
  local GREEN='\033[0;32m'
  local YELLOW='\033[0;33m'
  local BLUE='\033[0;34m'
  local NC='\033[0m'

  echo -e "\n${BLUE}=== File & Directory Management ===${NC}"
  if command -v lsd >/dev/null 2>&1; then
    echo -e "${GREEN}ls${NC}       → Uses lsd (modern ls alternative)"
    echo -e "${GREEN}la${NC}       → lsd -a (show hidden files)"
    echo -e "${GREEN}ll${NC}       → lsd -l (long format)"
    echo -e "${GREEN}lla${NC}      → lsd -la (all files, long format)"
    echo -e "${GREEN}lr${NC}       → lsd -R (recursive)"
    echo -e "${GREEN}lar${NC}      → lsd -aR (show hidden files, recursive)"
    echo -e "${GREEN}llr${NC}      → lsd -lR (long format, recursive)"
    echo -e "${GREEN}llar${NC}     → lsd -laR (all files, long format, recursive)"
  fi
  echo -e "${GREEN}..${NC}       → cd .. (move up one directory)"
  echo -e "${GREEN}..2${NC}      → cd ../.. (move up two directories)"
  echo -e "${GREEN}..3${NC}      → cd ../../.. (move up three directories)"
  echo -e "${GREEN}home${NC}     → cd \$HOME (go to the home directory)"
  echo -e "${GREEN}dev${NC}      → go_dir \$HOME/dev (go to dev directory and list contents)"
  echo -e "${GREEN}rmdirf${NC}   → rm -rfv (forcefully remove directories)"

  echo -e "\n${BLUE}=== Git Shortcuts ===${NC}"
  echo -e "${GREEN}clone${NC}    → git clone (clone a repository)"
  echo -e "${GREEN}fetch${NC}    → git fetch (fetch remote changes)"
  echo -e "${GREEN}pull${NC}     → git pull (fetch and merge remote changes)"
  echo -e "${GREEN}push${NC}     → git push (push local changes)"
  echo -e "${GREEN}merge${NC}    → git merge (merge a branch)"
  echo -e "${GREEN}branch${NC}   → git checkout -b (create and switch to a new branch)"
  echo -e "${GREEN}lsb${NC}      → git branch -l (list branches)"
  echo -e "${GREEN}rmbranch${NC} → git branch -D (delete a branch)"
  echo -e "${GREEN}checkout${NC} → git checkout (switch branches)"
  echo -e "${GREEN}rebase${NC}   → git rebase (reapply commits onto another base)"
  echo -e "${GREEN}stash${NC}    → git stash (temporarily save changes)"
  echo -e "${GREEN}stage${NC}    → git add (stage changes)"
  echo -e "${GREEN}hard${NC}     → git reset --hard (reset repository state to last commit)"
  echo -e "${GREEN}commit${NC}   → git commit (commit changes)"
  echo -e "${GREEN}commitm${NC}  → git commit -m (commit changes with a message)"

  if command -v docker >/dev/null 2>&1; then
    echo -e "\n${BLUE}=== Docker Shortcuts ===${NC}"
    echo -e "${GREEN}compose${NC}  → docker compose (base command for Docker Compose)"
    echo -e "${GREEN}cup${NC}      → docker compose up (start containers and attach to their output)"
    echo -e "${GREEN}cdown${NC}    → docker compose down (stop and remove containers and networks)"
    echo -e "${GREEN}clogs${NC}    → docker compose logs (show logs from containers)"
  fi

  echo -e "\n${BLUE}=== Text Editor & Shell Configuration ===${NC}"
  if command -v nvim >/dev/null 2>&1; then
    echo -e "${GREEN}vi${NC}       → nvim (use Neovim instead of vi)"
    echo -e "${GREEN}vim${NC}      → nvim (use Neovim instead of vim)"
  fi
  echo -e "${GREEN}zshconf${NC}  → \$EDITOR (else nvim, else vi) \$HOME/.zshrc (edit the Zsh configuration file)"

  echo -e "\n${BLUE}=== Custom Functions ===${NC}"
  echo -e "${YELLOW}repo <name>${NC}                              → Create a new directory, enter it, and initialize a Git repo"
  echo -e "${YELLOW}mkcd <name>${NC}                              → Create a new directory and enter it"
  echo -e "${YELLOW}go_dir <path>${NC}                            → Enter a directory and list its contents"
  echo -e "${YELLOW}groot${NC}                                    → Go to current Git repository root directory"
  echo -e "${YELLOW}lsbranches [--fetch] [path]${NC}              → List the current branch and origin status of every Git repo in a directory"
  echo -e "${YELLOW}initial_git${NC}                              → Initialize Git repo and commit all current files as 'initial'"
  if command -v mise >/dev/null 2>&1; then
    echo -e "${YELLOW}init_python <version> [venv_path] [file]${NC} → Generate mise.toml with Python and venv config"
  fi

  # Defined by git/.gitconfig.setup.sh, only when the git module is installed
  if typeset -f setup_git_personal >/dev/null; then
    echo -e "\n${BLUE}=== Git Identity Setup ===${NC}"
    echo -e "${YELLOW}setup_git_personal <path>${NC}                → Use the personal Git identity for repos under <path>"
    echo -e "${YELLOW}setup_git_personal_here${NC}                  → Use the personal Git identity for repos under the current directory"
  fi

  echo -e "\n${RED}Usage:${NC} Run ${GREEN}help_aliases${NC} to display this list again."
}
