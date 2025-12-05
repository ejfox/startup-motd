# Sample config for startup-motd
# Copy to: ~/.config/startup-motd/config.sh (default path)

# Cache + timing
# MOTD_CACHE_DIR="${TMPDIR:-/tmp}/startup-motd"
# MOTD_CACHE_STATS=30
# MOTD_CACHE_TASKS=15
# MOTD_CACHE_CALENDAR=15
# MOTD_CACHE_REPOS=30
# MOTD_CACHE_INSIGHTS=30
# MOTD_GLOBAL_WAIT=5
# MOTD_NETWORK_TTL=1
# MOTD_NETWORK_TIMEOUT=1

# Enable/disable modules (1 on, 0 off)
# MOTD_ENABLE_STATS=1
# MOTD_ENABLE_TASKS=1
# MOTD_ENABLE_CALENDAR=1
# MOTD_ENABLE_REPOS=1
# MOTD_ENABLE_EMAIL=1
# MOTD_ENABLE_ORACLE=1
# MOTD_ENABLE_COLOR=1

# Symbols + colors
# MOTD_SYMBOL_TASK="-"
# MOTD_SYMBOL_REPO="*"
# MOTD_SYMBOL_NOTE=">"
# MOTD_SYMBOL_INSIGHT=">"
# MOTD_COLOR_HEADER="38;5;131"
# MOTD_COLOR_TITLE="38;5;204"
# MOTD_COLOR_TEXT="38;5;95"

# Repo scanning
# MOTD_REPO_ROOTS="$HOME/code"
# MOTD_REPO_LIMIT=3

# Commands (override defaults)
# MOTD_STATS_CMD=""  # e.g., MOTD_STATS_CMD='echo "85 WPM • 3.2h productive"'
# MOTD_TASKS_CMD=""
# MOTD_CALENDAR_CMD=""
# MOTD_EMAIL_CMD="$HOME/.email-summary.sh"

# Tasks / LLM
# MOTD_TASKS_LIMIT=4
# MOTD_TASKS_LLM_ENABLE=1
# MOTD_TASKS_LLM_CMD="/opt/homebrew/bin/llm -m 3.5 --no-log -s"
# MOTD_TASKS_LLM_TIMEOUT=2

# Oracle / LLM
# MOTD_ORACLE_LLM_CMD="/opt/homebrew/bin/llm -m 4o-mini -o max_tokens 200 --no-log"
# MOTD_ORACLE_TIMEOUT=6
# MOTD_ORACLE_PROMPT_PREFIX="Let your response be guided by the daily hexagram."

# Optional mystical symbols library
# MOTD_MYSTICAL_LIB="$HOME/.dotfiles/lib/mystical-symbols.sh"
