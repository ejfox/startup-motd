#!/usr/bin/env bash

# Modular, configurable MOTD inspired by the original ~/.startup.sh
# Modules are optional and controlled via config (see config.sample.sh).

startup_motd_main() {
  local config_path="${STARTUP_MOTD_CONFIG:-$HOME/.config/startup-motd/config.sh}"
  local clear_cache=0
  local check_only=0
  local flag_no_color=0

  while [ $# -gt 0 ]; do
    case "$1" in
      --config)
        config_path="$2"
        shift 2
        continue
        ;;
      --clear-cache)
        clear_cache=1
        shift
        continue
        ;;
      --check)
        check_only=1
        shift
        continue
        ;;
      --no-color)
        flag_no_color=1
        shift
        continue
        ;;
      -h|--help)
        motd_usage
        return 0
        ;;
      *)
        shift
        ;;
    esac
  done

  motd_init_defaults
  [ -f "$config_path" ] && source "$config_path"
  [ "${NO_COLOR:-0}" = "1" ] && flag_no_color=1
  [ $flag_no_color -eq 1 ] && MOTD_ENABLE_COLOR=0
  mkdir -p "$MOTD_CACHE_DIR"
  [ $clear_cache -eq 1 ] && motd_clear_cache

  motd_detect_colors
  motd_source_mystical_symbols
  motd_check_network

  if [ $check_only -eq 1 ]; then
    motd_print_check
    return 0
  fi

  motd_render_header

  motd_fetch_stats &
  local stats_pid=$!
  motd_fetch_tasks &
  local tasks_pid=$!
  motd_fetch_calendar &
  local calendar_pid=$!
  motd_fetch_repos &
  local repos_pid=$!
  motd_fetch_email &
  local email_pid=$!

  motd_wait "$stats_pid" "$tasks_pid" "$calendar_pid" "$repos_pid" "$email_pid"

  motd_render_sections
  motd_render_oracle
  motd_render_footer
}

motd_usage() {
  cat <<'EOF'
startup-motd [--config path] [--clear-cache] [--check] [--no-color]
  --config       Path to config file (default: $HOME/.config/startup-motd/config.sh)
  --clear-cache  Delete cached module output before rendering
  --check        Report which modules are enabled and available
  --no-color     Disable ANSI colors
EOF
}

motd_init_defaults() {
  MOTD_CACHE_DIR="${MOTD_CACHE_DIR:-${TMPDIR:-/tmp}/startup-motd}"
  MOTD_CACHE_STATS="${MOTD_CACHE_STATS:-30}"
  MOTD_CACHE_TASKS="${MOTD_CACHE_TASKS:-15}"
  MOTD_CACHE_CALENDAR="${MOTD_CACHE_CALENDAR:-15}"
  MOTD_CACHE_REPOS="${MOTD_CACHE_REPOS:-30}"
  MOTD_CACHE_INSIGHTS="${MOTD_CACHE_INSIGHTS:-30}"
  MOTD_GLOBAL_WAIT="${MOTD_GLOBAL_WAIT:-5}"
  MOTD_NETWORK_TTL="${MOTD_NETWORK_TTL:-1}"
  MOTD_NETWORK_TIMEOUT="${MOTD_NETWORK_TIMEOUT:-1}"

  MOTD_ENABLE_STATS="${MOTD_ENABLE_STATS:-1}"
  MOTD_ENABLE_TASKS="${MOTD_ENABLE_TASKS:-1}"
  MOTD_ENABLE_CALENDAR="${MOTD_ENABLE_CALENDAR:-1}"
  MOTD_ENABLE_REPOS="${MOTD_ENABLE_REPOS:-1}"
  MOTD_ENABLE_EMAIL="${MOTD_ENABLE_EMAIL:-1}"
  MOTD_ENABLE_ORACLE="${MOTD_ENABLE_ORACLE:-1}"
  MOTD_ENABLE_COLOR="${MOTD_ENABLE_COLOR:-1}"

  MOTD_SYMBOL_TASK="${MOTD_SYMBOL_TASK:--}"
  MOTD_SYMBOL_REPO="${MOTD_SYMBOL_REPO:-*}"
  MOTD_SYMBOL_NOTE="${MOTD_SYMBOL_NOTE:->}"
  MOTD_SYMBOL_INSIGHT="${MOTD_SYMBOL_INSIGHT:->}"

  MOTD_COLOR_HEADER="${MOTD_COLOR_HEADER:-38;5;131}"
  MOTD_COLOR_TITLE="${MOTD_COLOR_TITLE:-38;5;204}"
  MOTD_COLOR_TEXT="${MOTD_COLOR_TEXT:-38;5;95}"

  MOTD_REPO_ROOTS="${MOTD_REPO_ROOTS:-$HOME/code}"
  MOTD_REPO_LIMIT="${MOTD_REPO_LIMIT:-3}"

  MOTD_MYSTICAL_LIB="${MOTD_MYSTICAL_LIB:-$HOME/.dotfiles/lib/mystical-symbols.sh}"

  MOTD_TASKS_LIMIT="${MOTD_TASKS_LIMIT:-4}"
  MOTD_TASKS_LLM_ENABLE="${MOTD_TASKS_LLM_ENABLE:-1}"
  MOTD_TASKS_LLM_CMD="${MOTD_TASKS_LLM_CMD:-/opt/homebrew/bin/llm -m 3.5 --no-log -s}"
  MOTD_TASKS_LLM_TIMEOUT="${MOTD_TASKS_LLM_TIMEOUT:-2}"

  MOTD_ORACLE_LLM_CMD="${MOTD_ORACLE_LLM_CMD:-/opt/homebrew/bin/llm -m 4o-mini -o max_tokens 200 --no-log}"
  MOTD_ORACLE_TIMEOUT="${MOTD_ORACLE_TIMEOUT:-6}"

  MOTD_CALENDAR_CMD="${MOTD_CALENDAR_CMD:-}"
  MOTD_TASKS_CMD="${MOTD_TASKS_CMD:-}"
  MOTD_STATS_CMD="${MOTD_STATS_CMD:-}"
  MOTD_EMAIL_CMD="${MOTD_EMAIL_CMD:-}"

  MOTD_ORACLE_PROMPT_PREFIX="${MOTD_ORACLE_PROMPT_PREFIX:-Let your response be guided by the daily hexagram.}"
}

motd_detect_colors() {
  if [ ! -t 1 ]; then
    MOTD_ENABLE_COLOR=0
  fi
}

motd_clear_cache() {
  rm -f "$MOTD_CACHE_DIR"/*.tmp 2>/dev/null || true
}

motd_stat_mtime() {
  if command -v stat >/dev/null 2>&1; then
    if stat -f %m "$1" >/dev/null 2>&1; then
      stat -f %m "$1"
      return
    elif stat -c %Y "$1" >/dev/null 2>&1; then
      stat -c %Y "$1"
      return
    fi
  fi
  echo 0
}

motd_cache_fresh() {
  local file="$1"
  local ttl_minutes="$2"
  [ -f "$file" ] || return 1
  local now
  now=$(date +%s)
  local mtime
  mtime=$(motd_stat_mtime "$file")
  local age_minutes=$(( (now - mtime) / 60 ))
  [ "$age_minutes" -lt "$ttl_minutes" ]
}

motd_run_timeout() {
  local seconds="$1"
  shift
  if command -v timeout >/dev/null 2>&1; then
    timeout "$seconds" "$@"
  elif command -v gtimeout >/dev/null 2>&1; then
    gtimeout "$seconds" "$@"
  else
    "$@"
  fi
}

motd_run_cmd() {
  local cmd="$1"
  sh -c "$cmd" 2>/dev/null
}

motd_cmd_exists() {
  local cmd="$1"
  cmd=${cmd%% *}
  [ -n "$cmd" ] && command -v "$cmd" >/dev/null 2>&1
}

motd_colorize() {
  local code="$1"
  shift
  if [ "$MOTD_ENABLE_COLOR" -eq 1 ]; then
    printf "\033[%sm%s\033[0m" "$code" "$*"
  else
    printf "%s" "$*"
  fi
}

motd_line() {
  motd_colorize "$MOTD_COLOR_HEADER" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

motd_render_header() {
  printf "\n"
  motd_line
  printf "\n"
  motd_colorize "$MOTD_COLOR_TITLE" "$(date '+%A, %B %d')"
  printf " "
  motd_colorize "2" "•"
  printf " "
  motd_colorize "1" "$(date '+%I:%M %p')"
  printf "\n"
  motd_line
  printf "\n"
}

motd_render_footer() {
  printf "\n"
  motd_line
  printf "\n\n"
}

motd_source_mystical_symbols() {
  [ -f "$MOTD_MYSTICAL_LIB" ] && source "$MOTD_MYSTICAL_LIB"
}

motd_check_network() {
  local netfile="$MOTD_CACHE_DIR/network.tmp"
  if motd_cache_fresh "$netfile" "$MOTD_NETWORK_TTL"; then
    ONLINE=$(cat "$netfile" 2>/dev/null || echo 1)
    return
  fi

  if command -v curl >/dev/null 2>&1; then
    if motd_run_timeout "$MOTD_NETWORK_TIMEOUT" curl -fsSL -o /dev/null https://1.1.1.1 >/dev/null 2>&1; then
      ONLINE=0
    else
      ONLINE=1
    fi
  else
    ONLINE=1
  fi

  echo "$ONLINE" > "$netfile"
}

motd_wait() {
  local pids=("$@")
  motd_run_timeout "$MOTD_GLOBAL_WAIT" wait "${pids[@]}" 2>/dev/null || true
}

motd_show_section() {
  local file="$1"
  local title="$2"
  [ -s "$file" ] || return 1
  printf "\n"
  motd_colorize "$MOTD_COLOR_TITLE" "$title"
  printf "\n"
  cat "$file"
  return 0
}

motd_write_if_content() {
  local file="$1"
  local content="$2"
  [ -n "${content// }" ] || return 0
  printf "%s\n" "$content" > "$file"
}

motd_fetch_stats() {
  [ "$MOTD_ENABLE_STATS" -eq 1 ] || return 0
  local file="$MOTD_CACHE_DIR/stats.tmp"
  motd_cache_fresh "$file" "$MOTD_CACHE_STATS" && return 0

  local output=""
  if [ -n "$MOTD_STATS_CMD" ]; then
    output=$(motd_run_cmd "$MOTD_STATS_CMD" | head -2)
  else
    output=$(motd_default_stats)
  fi

  motd_write_if_content "$file" "$output"
}

motd_default_stats() {
  [ "$ONLINE" -eq 0 ] || return 0
  command -v curl >/dev/null 2>&1 || return 0
  command -v jq >/dev/null 2>&1 || return 0

  local mt
  mt=$(motd_run_timeout 1 curl -fsSL https://ejfox.com/api/monkeytype | jq -r '.typingStats.bestWPM // empty') || true
  local rt
  rt=$(motd_run_timeout 1 curl -fsSL https://ejfox.com/api/rescuetime | jq -r '.week.categories[] | select(.productivity == 2) | .time.hoursDecimal' | awk '{sum+=$1} END {if (sum>0) printf "%.1fh", sum}') || true

  local stats=""
  [ -n "$mt" ] && stats="$mt WPM"
  if [ -n "$rt" ]; then
    if [ -n "$stats" ]; then
      stats="$stats • $rt productive"
    else
      stats="$rt productive"
    fi
  fi

  echo "$stats"
}

motd_fetch_tasks() {
  [ "$MOTD_ENABLE_TASKS" -eq 1 ] || return 0
  local file="$MOTD_CACHE_DIR/tasks.tmp"
  motd_cache_fresh "$file" "$MOTD_CACHE_TASKS" && return 0

  local tasks
  if [ -n "$MOTD_TASKS_CMD" ]; then
    tasks=$(motd_run_cmd "$MOTD_TASKS_CMD" | head -"$MOTD_TASKS_LIMIT")
  elif command -v things-cli >/dev/null 2>&1; then
    tasks=$(things-cli today 2>/dev/null | head -"$MOTD_TASKS_LIMIT")
  else
    return 0
  fi

  [ -z "$tasks" ] && return 0

  local prioritized=""
  if [ "$MOTD_TASKS_LLM_ENABLE" -eq 1 ] && motd_cmd_exists "$MOTD_TASKS_LLM_CMD"; then
    local hex
    hex=$(motd_get_hexagram_symbol)
    local hex_name
    hex_name=$(motd_get_hexagram_name)
    local hex_wisdom
    hex_wisdom=$(motd_get_hexagram_wisdom)
    prioritized=$(printf "%s\n" "$tasks" | motd_run_timeout "$MOTD_TASKS_LLM_TIMEOUT" $MOTD_TASKS_LLM_CMD \
      "Let your response be guided by hexagram $hex $hex_name - $hex_wisdom. Prioritize these tasks. Format: 1) most urgent, 2) secondary, 3) tertiary. Remove dates, strip metadata, be ultra-brief." |
      sed 's/^/  /')
  fi

  if [ -n "${prioritized// }" ]; then
    printf "%s\n" "$prioritized" > "$file"
  else
    printf "%s\n" "$tasks" | head -3 | sed 's/^/  /' > "$file"
  fi
}

motd_fetch_calendar() {
  [ "$MOTD_ENABLE_CALENDAR" -eq 1 ] || return 0
  local file="$MOTD_CACHE_DIR/calendar.tmp"
  motd_cache_fresh "$file" "$MOTD_CACHE_CALENDAR" && return 0

  local output=""
  if [ -n "$MOTD_CALENDAR_CMD" ]; then
    output=$(motd_run_cmd "$MOTD_CALENDAR_CMD")
  elif command -v icalBuddy >/dev/null 2>&1; then
    output=$(icalBuddy -f -nc -iep "datetime,title" -po "datetime,title" -df "%H:%M" -b "" -n eventsToday 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | awk '!seen[$0]++' | head -3)
  fi

  [ -n "$output" ] && printf "%s\n" "$output" | sed 's/^/  /' > "$file"
}

motd_fetch_repos() {
  [ "$MOTD_ENABLE_REPOS" -eq 1 ] || return 0
  local file="$MOTD_CACHE_DIR/repos.tmp"
  motd_cache_fresh "$file" "$MOTD_CACHE_REPOS" && return 0

  local repos=""
  for root in $MOTD_REPO_ROOTS; do
    [ -d "$root" ] || continue
    find "$root" -maxdepth 2 -type d -name ".git" 2>/dev/null | while read -r gitdir; do
      local repo
      repo=$(dirname "$gitdir")
      git -C "$repo" log -1 --format="%ct $(basename "$repo")" 2>/dev/null
    done
  done | sort -rn | head -"$MOTD_REPO_LIMIT" | cut -d' ' -f2- | sed 's/^/  /' > "$file"
}

motd_fetch_email() {
  [ "$MOTD_ENABLE_EMAIL" -eq 1 ] || return 0
  local file="$MOTD_CACHE_DIR/email.tmp"
  local cmd=""
  if [ -n "$MOTD_EMAIL_CMD" ]; then
    cmd="$MOTD_EMAIL_CMD"
  elif [ -x "$HOME/.email-summary.sh" ]; then
    cmd="$HOME/.email-summary.sh"
  fi

  [ -z "$cmd" ] && return 0
  motd_run_cmd "$cmd" > "$file"
}

motd_render_sections() {
  local shown=0

  local stats_file="$MOTD_CACHE_DIR/stats.tmp"
  if [ -s "$stats_file" ]; then
    motd_colorize "$MOTD_COLOR_TEXT" "$(cat "$stats_file")"
    printf "\n\n"
    shown=1
  fi

  if motd_has_hexagram; then
    motd_colorize "$MOTD_COLOR_TITLE" "$(motd_get_hexagram_symbol) $(motd_get_hexagram_name)"
    printf "\n"
    motd_colorize "2" "  $(motd_get_hexagram_wisdom)"
    printf "\n\n"
    shown=1
  fi

  motd_show_section "$MOTD_CACHE_DIR/tasks.tmp" "FOCUS" && shown=1
  motd_show_section "$MOTD_CACHE_DIR/calendar.tmp" "SCHEDULE" && shown=1
  motd_show_section "$MOTD_CACHE_DIR/repos.tmp" "ACTIVE REPOS" && shown=1
  motd_show_section "$MOTD_CACHE_DIR/email.tmp" "INBOX" && shown=1

  MOTD_SECTION_SHOWN=$shown
}

motd_render_oracle() {
  [ "$MOTD_ENABLE_ORACLE" -eq 1 ] || return 0
  [ "$ONLINE" -eq 0 ] || return 0
  motd_cmd_exists "$MOTD_ORACLE_LLM_CMD" || return 0
  [ "${MOTD_SECTION_SHOWN:-0}" -eq 1 ] || return 0

  local file="$MOTD_CACHE_DIR/insights.tmp"
  if ! motd_cache_fresh "$file" "$MOTD_CACHE_INSIGHTS"; then
    local prompt
    prompt=$(motd_oracle_prompt)
    local tmp="$file.$$"
    if printf "%s\n" "$prompt" | motd_run_timeout "$MOTD_ORACLE_TIMEOUT" $MOTD_ORACLE_LLM_CMD 2>/dev/null > "$tmp"; then
      mv "$tmp" "$file"
    else
      rm -f "$tmp"
    fi
  fi

  [ -s "$file" ] || return 0
  printf "\n"
  motd_colorize "$MOTD_COLOR_TITLE" "$(motd_get_hexagram_symbol) ORACLE"
  printf "\n"
  cat "$file"
}

motd_get_hexagram_symbol() {
  if motd_has_hexagram; then
    get_daily_hexagram
  else
    echo "䷀"
  fi
}

motd_get_hexagram_name() {
  if motd_has_hexagram; then
    get_daily_hexagram_name
  else
    echo "Creative"
  fi
}

motd_get_hexagram_wisdom() {
  if motd_has_hexagram; then
    get_daily_hexagram_wisdom
  else
    echo "Flow"
  fi
}

motd_has_hexagram() {
  command -v get_daily_hexagram >/dev/null 2>&1
}

motd_oracle_prompt() {
  local stats_content
  stats_content=$(cat "$MOTD_CACHE_DIR/stats.tmp" 2>/dev/null)
  local tasks_content
  tasks_content=$(sed 's/^  //' "$MOTD_CACHE_DIR/tasks.tmp" 2>/dev/null)
  local cal_content
  cal_content=$(sed 's/^  //' "$MOTD_CACHE_DIR/calendar.tmp" 2>/dev/null)
  local repo_content
  repo_content=$(sed 's/^  //' "$MOTD_CACHE_DIR/repos.tmp" 2>/dev/null)
  local email_content
  email_content=$(sed 's/^  //' "$MOTD_CACHE_DIR/email.tmp" 2>/dev/null)

  cat <<EOF
$MOTD_ORACLE_PROMPT_PREFIX

STATS:
$stats_content

FOCUS:
$tasks_content

SCHEDULE:
$cal_content

ACTIVE REPOS:
$repo_content

INBOX:
$email_content

- Time: $(date '+%A %I:%M %p')
- Git branch: $(git branch --show-current 2>/dev/null || echo "none")
- Workspace: $(basename "$(pwd)")
- Recent commands: $(tail -5 "$HOME/.zsh_history" 2>/dev/null | cut -d';' -f2 | tr '\n' '; ')
EOF
}

motd_print_check() {
  echo "startup-motd check:"
  motd_check_module "stats" "$MOTD_ENABLE_STATS" "$(motd_check_stats)"
  motd_check_module "tasks" "$MOTD_ENABLE_TASKS" "$(motd_check_tasks)"
  motd_check_module "calendar" "$MOTD_ENABLE_CALENDAR" "$(motd_check_calendar)"
  motd_check_module "repos" "$MOTD_ENABLE_REPOS" "$(motd_check_repos)"
  motd_check_module "email" "$MOTD_ENABLE_EMAIL" "$(motd_check_email)"
  motd_check_module "oracle" "$MOTD_ENABLE_ORACLE" "$(motd_check_oracle)"
}

motd_check_module() {
  local name="$1"
  local enabled="$2"
  local detail="$3"
  if [ "$enabled" -eq 1 ]; then
    echo "- $name: $detail"
  else
    echo "- $name: disabled"
  fi
}

motd_check_stats() {
  if [ -n "$MOTD_STATS_CMD" ]; then
    echo "using custom command"
  elif command -v curl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    echo "default endpoint (curl+jq available)"
  else
    echo "missing curl or jq"
  fi
}

motd_check_tasks() {
  if [ -n "$MOTD_TASKS_CMD" ]; then
    echo "using custom command"
  elif command -v things-cli >/dev/null 2>&1; then
    echo "using things-cli"
  else
    echo "no tasks provider found"
  fi
}

motd_check_calendar() {
  if [ -n "$MOTD_CALENDAR_CMD" ]; then
    echo "using custom command"
  elif command -v icalBuddy >/dev/null 2>&1; then
    echo "using icalBuddy"
  else
    echo "no calendar provider found"
  fi
}

motd_check_repos() {
  for root in $MOTD_REPO_ROOTS; do
    [ -d "$root" ] && { echo "scanning $root"; return; }
  done
  echo "no repo roots found"
}

motd_check_email() {
  if [ -n "$MOTD_EMAIL_CMD" ]; then
    echo "using custom command"
  elif [ -x "$HOME/.email-summary.sh" ]; then
    echo "using ~/.email-summary.sh"
  else
    echo "no email command configured"
  fi
}

motd_check_oracle() {
  if [ "$ONLINE" -ne 0 ]; then
    echo "offline"
    return
  fi
  if motd_cmd_exists "$MOTD_ORACLE_LLM_CMD"; then
    echo "llm available"
  else
    echo "llm command not found"
  fi
}
