#!/bin/zsh
# Oh My OpenCode Provider Switcher
# 用法: switch-omo-provider.sh [github|google|openai|minimax|auto|status]

set -euo pipefail

CONFIG_DIR="$HOME/.config/opencode"
CURRENT_CONFIG="$CONFIG_DIR/oh-my-opencode.jsonc"
GITHUB_CONFIG="$CONFIG_DIR/oh-my-opencode.github.jsonc"
GOOGLE_CONFIG="$CONFIG_DIR/oh-my-opencode.google.jsonc"
OPENAI_CONFIG="$CONFIG_DIR/oh-my-opencode.openai.jsonc"
MINIMAX_CONFIG="$CONFIG_DIR/oh-my-opencode.minimax.jsonc"

merge_provider_into_current() {
    local provider_config="$1"

    if [[ ! -f "$CURRENT_CONFIG" ]]; then
        print_error "主配置不存在: $CURRENT_CONFIG"
        exit 1
    fi

    local tmp_file
    tmp_file="$(mktemp)"

    python3 - "$CURRENT_CONFIG" "$provider_config" "$tmp_file" <<'PY'
import json
import sys

current_path = sys.argv[1]
provider_path = sys.argv[2]
output_path = sys.argv[3]

def load_jsonc(path):
    with open(path, "r", encoding="utf-8") as f:
        lines = [line for line in f if not line.lstrip().startswith("//")]
    return json.loads("".join(lines))

current = load_jsonc(current_path)
provider = load_jsonc(provider_path)

for key in ("agents", "categories"):
    if key not in provider:
        raise SystemExit(f"provider config missing required key: {key}")

current["agents"] = provider["agents"]
current["categories"] = provider["categories"]

with open(output_path, "w", encoding="utf-8") as f:
    json.dump(current, f, indent=2, ensure_ascii=False)
    f.write("\n")
PY

    mv "$tmp_file" "$CURRENT_CONFIG"
}

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

show_current_status() {
    echo ""
    echo "╔══════════════════════════════════════════════════════╗"
    echo "║       Oh My OpenCode Provider Status                 ║"
    echo "╚══════════════════════════════════════════════════════╝"
    echo ""

    # 检测当前配置
    CURRENT_PROVIDER="unknown"
    if grep -q "google/antigravity-claude" "$CURRENT_CONFIG" 2>/dev/null; then
        CURRENT_PROVIDER="google"
    elif grep -q "github-copilot/claude" "$CURRENT_CONFIG" 2>/dev/null; then
        CURRENT_PROVIDER="github"
    elif grep -q "openai/gpt" "$CURRENT_CONFIG" 2>/dev/null; then
        CURRENT_PROVIDER="openai"
    elif grep -q "minimax" "$CURRENT_CONFIG" 2>/dev/null; then
        CURRENT_PROVIDER="minimax"
    fi

    echo "当前主力 Provider: ${GREEN}$CURRENT_PROVIDER${NC}"
    echo ""

    # 显示主要 agent 的模型
    echo "主要 Agent 配置:"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    python3 - "$CURRENT_CONFIG" <<'PY'
import json
import sys

config_path = sys.argv[1]

with open(config_path, "r", encoding="utf-8") as f:
    lines = [line for line in f if not line.lstrip().startswith("//")]
    data = json.loads("".join(lines))

agents = data.get("agents", {})
for key, label in [
    ("sisyphus", "Sisyphus"),
    ("oracle", "Oracle"),
    ("prometheus", "Prometheus"),
    ("librarian", "Librarian"),
]:
    model = agents.get(key, {}).get("model", "(not set)")
    print(f"  {label}: {model}")
PY
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    # 快速切换提示
    echo "快速切换:"
    echo "  ${GREEN}switch-omo github${NC}   → GitHub Copilot"
    echo "  ${GREEN}switch-omo google${NC}  → Google (Antigravity)"
    echo "  ${GREEN}switch-omo openai${NC}  → OpenAI (GPT-4)"
    echo "  ${GREEN}switch-omo minimax${NC} → MiniMax"
    echo "  ${GREEN}switch-omo auto${NC}    → 根据时间自动选择"
    echo ""
}

switch_to_github() {
    if [[ ! -f "$GITHUB_CONFIG" ]]; then
        print_error "GitHub 配置文件不存在: $GITHUB_CONFIG"
        exit 1
    fi

    merge_provider_into_current "$GITHUB_CONFIG"
    log_switch "github"
    print_success "已切换到 GitHub Copilot"
    show_current_status
}

switch_to_google() {
    if [[ ! -f "$GOOGLE_CONFIG" ]]; then
        print_error "Google 配置文件不存在: $GOOGLE_CONFIG"
        exit 1
    fi

    merge_provider_into_current "$GOOGLE_CONFIG"
    log_switch "google"
    print_success "已切换到 Google (Antigravity)"
    show_current_status
}

switch_to_random() {
    # 四选一随机选择
    local providers=("github" "google" "openai" "minimax")
    local selected="${providers[$((RANDOM % 4))]}"

    case "$selected" in
        github)
            print_status "🎲 随机选择: GitHub Copilot"
            switch_to_github
            ;;
        google)
            print_status "🎲 随机选择: Google (Antigravity)"
            switch_to_google
            ;;
        openai)
            print_status "🎲 随机选择: OpenAI (GPT-4)"
            switch_to_openai
            ;;
        minimax)
            print_status "🎲 随机选择: MiniMax"
            switch_to_minimax
            ;;
    esac
}

switch_to_openai() {
    if [[ ! -f "$OPENAI_CONFIG" ]]; then
        print_error "OpenAI 配置文件不存在: $OPENAI_CONFIG"
        exit 1
    fi

    merge_provider_into_current "$OPENAI_CONFIG"
    log_switch "openai"
    print_success "已切换到 OpenAI (GPT-4)"
    show_current_status
}

switch_to_minimax() {
    if [[ ! -f "$MINIMAX_CONFIG" ]]; then
        print_error "MiniMax 配置文件不存在: $MINIMAX_CONFIG"
        exit 1
    fi

    merge_provider_into_current "$MINIMAX_CONFIG"
    log_switch "minimax"
    print_success "已切换到 MiniMax"
    show_current_status
}

# 按会话统计切换次数
log_switch() {
    local provider="$1"
    local log_file="$HOME/.local/state/opencode/switch-log.json"
    mkdir -p "$(dirname "$log_file")"
    
    # 简单的统计
    if [[ -f "$log_file" ]]; then
        # 更新计数（jq 可能不可用，用简单方案）
        echo "{\"last_switch\": \"$(date -Iseconds)\", \"provider\": \"$provider\"}" > "$log_file"
    else
        echo "{\"first_switch\": \"$(date -Iseconds)\", \"provider\": \"$provider\"}" > "$log_file"
    fi
}

auto_switch() {
    HOUR=$(date +%H)
    DAY_OF_WEEK=$(date +%u)  # 1-7, 1 is Monday

    # 周末模式 - 更多变化
    if [[ $DAY_OF_WEEK -ge 6 ]]; then
        PROVIDERS=("github" "openai" "minimax")
        selected="${PROVIDERS[$((RANDOM % 3))]}"
        print_status "周末模式 🎉 随机选择: $selected"
    else
        # 工作日模式
        if [ $HOUR -ge 8 ] && [ $HOUR -lt 18 ]; then
            print_status "工作日白天 ($HOUR:00), 自动选择 Google..."
            switch_to_google
            return
        elif [ $HOUR -ge 18 ] && [ $HOUR -lt 22 ]; then
            PROVIDERS=("google" "openai")
            selected="${PROVIDERS[$((RANDOM % 2))]}"
            print_status "傍晚时段 ($HOUR:00), 随机选择: $selected"
        else
            PROVIDERS=("github" "minimax")
            selected="${PROVIDERS[$((RANDOM % 2))]}"
            print_status "夜间时段 ($HOUR:00), 随机选择: $selected"
        fi
    fi

    case "$selected" in
        github)   switch_to_github ;;
        google)   switch_to_google ;;
        openai)   switch_to_openai ;;
        minimax)  switch_to_minimax ;;
    esac
}

# 主逻辑
case "${1:-status}" in
    github|g|G)
        switch_to_github
        ;;
    google|gg)
        switch_to_google
        ;;
    openai|o|O)
        switch_to_openai
        ;;
    minimax|m|M)
        switch_to_minimax
        ;;
    random|r|R|rand)
        switch_to_random
        ;;
    auto|a|A)
        auto_switch
        ;;
    status|s|S|*)
        show_current_status
        ;;
esac
