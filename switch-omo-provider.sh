#!/bin/zsh
# Oh My OpenCode Provider Switcher
# 用法: switch-omo-provider.sh [provider|auto|random|status|list]
# 自动识别 ~/.config/opencode/oh-my-opencode.*.jsonc 中的所有 provider

set -euo pipefail

CONFIG_DIR="$HOME/.config/opencode"
CURRENT_CONFIG="$CONFIG_DIR/oh-my-opencode.jsonc"

# ── 已知 provider 的元信息 (显示名、别名、检测关键词) ──────────────
typeset -A KNOWN_DISPLAY_NAMES=(
    [github]="GitHub Copilot"
    [google]="Google (Antigravity)"
    [openai]="OpenAI (GPT-4)"
    [minimax]="MiniMax"
)

typeset -A KNOWN_ALIASES=(
    [g]="github"   [G]="github"
    [gg]="google"
    [o]="openai"   [O]="openai"
    [m]="minimax"  [M]="minimax"
)

typeset -A KNOWN_DETECT_PATTERNS=(
    [github]="github-copilot/"
    [google]="google/antigravity-"
    [openai]="openai/"
    [minimax]="minimax/"
)

# ── 颜色输出 ─────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

print_status()  { echo -e "${BLUE}[INFO]${NC} $1" }
print_success() { echo -e "${GREEN}[✓]${NC} $1" }
print_warning() { echo -e "${YELLOW}[!]${NC} $1" }
print_error()   { echo -e "${RED}[✗]${NC} $1" }

# ── 自动发现所有 provider ─────────────────────────────────────────
# 扫描 CONFIG_DIR 下 oh-my-opencode.*.jsonc，提取 provider 名
# 返回值通过全局数组 DISCOVERED_PROVIDERS
typeset -a DISCOVERED_PROVIDERS=()

discover_providers() {
    DISCOVERED_PROVIDERS=()
    for f in "$CONFIG_DIR"/oh-my-opencode.*.jsonc(N); do
        local basename="${f:t}"                          # oh-my-opencode.xxx.jsonc
        local name="${basename#oh-my-opencode.}"         # xxx.jsonc
        name="${name%.jsonc}"                             # xxx
        DISCOVERED_PROVIDERS+=("$name")
    done
}

# 获取 provider 的显示名
get_display_name() {
    local provider="$1"
    if [[ -n "${KNOWN_DISPLAY_NAMES[$provider]:-}" ]]; then
        echo "${KNOWN_DISPLAY_NAMES[$provider]}"
    else
        echo "$provider"
    fi
}

# 获取 provider 配置文件路径
get_provider_config() {
    local provider="$1"
    echo "$CONFIG_DIR/oh-my-opencode.${provider}.jsonc"
}

# ── 合并 provider 配置到主配置 ────────────────────────────────────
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

# ── 切换日志 ──────────────────────────────────────────────────────
log_switch() {
    local provider="$1"
    local log_file="$HOME/.local/state/opencode/switch-log.json"
    mkdir -p "$(dirname "$log_file")"

    if [[ -f "$log_file" ]]; then
        echo "{\"last_switch\": \"$(date -Iseconds)\", \"provider\": \"$provider\"}" > "$log_file"
    else
        echo "{\"first_switch\": \"$(date -Iseconds)\", \"provider\": \"$provider\"}" > "$log_file"
    fi
}

# ── 通用切换函数 ──────────────────────────────────────────────────
switch_to_provider() {
    local provider="$1"
    local config_file
    config_file="$(get_provider_config "$provider")"

    if [[ ! -f "$config_file" ]]; then
        print_error "配置文件不存在: $config_file"
        exit 1
    fi

    local display_name
    display_name="$(get_display_name "$provider")"

    merge_provider_into_current "$config_file"
    log_switch "$provider"
    print_success "已切换到 $display_name"
    show_current_status
}

# ── 检测当前 provider ─────────────────────────────────────────────
# 通过比较主配置中 sisyphus 的 model 与各 provider 配置来判断
detect_current_provider() {
    if [[ ! -f "$CURRENT_CONFIG" ]]; then
        echo "unknown"
        return
    fi

    discover_providers

    python3 - "$CURRENT_CONFIG" "${DISCOVERED_PROVIDERS[@]/#/$CONFIG_DIR/oh-my-opencode.}" <<'PY'
import json
import sys
import os

def load_jsonc(path):
    with open(path, "r", encoding="utf-8") as f:
        lines = [line for line in f if not line.lstrip().startswith("//")]
    return json.loads("".join(lines))

current_path = sys.argv[1]
provider_prefixes = sys.argv[2:]

try:
    current = load_jsonc(current_path)
    current_sisyphus = current.get("agents", {}).get("sisyphus", {}).get("model", "")
    if not current_sisyphus:
        print("unknown")
        sys.exit(0)

    for prefix in provider_prefixes:
        config_path = prefix + ".jsonc"
        if not os.path.isfile(config_path):
            continue
        provider_data = load_jsonc(config_path)
        provider_sisyphus = provider_data.get("agents", {}).get("sisyphus", {}).get("model", "")
        if current_sisyphus == provider_sisyphus:
            # 从路径提取 provider 名: oh-my-opencode.<name>.jsonc
            basename = os.path.basename(config_path)
            name = basename.replace("oh-my-opencode.", "").replace(".jsonc", "")
            print(name)
            sys.exit(0)

    print("unknown")
except Exception:
    print("unknown")
PY
}

# ── 状态显示 ──────────────────────────────────────────────────────
show_current_status() {
    echo ""
    echo "╔══════════════════════════════════════════════════════╗"
    echo "║       Oh My OpenCode Provider Status                 ║"
    echo "╚══════════════════════════════════════════════════════╝"
    echo ""

    local current_provider
    current_provider="$(detect_current_provider)"
    local display_name
    display_name="$(get_display_name "$current_provider")"

    echo -e "当前主力 Provider: ${GREEN}${display_name}${NC}"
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

    # 可用 provider 列表
    discover_providers
    echo "可用 Provider:"
    for provider in "${DISCOVERED_PROVIDERS[@]}"; do
        local marker=""
        [[ "$provider" == "$current_provider" ]] && marker=" ${GREEN}(当前)${NC}"
        echo -e "  ${CYAN}switch-omo ${provider}${NC}  → $(get_display_name "$provider")${marker}"
    done
    echo -e "  ${CYAN}switch-omo auto${NC}    → 根据时间自动选择"
    echo -e "  ${CYAN}switch-omo random${NC}  → 随机切换"
    echo ""
}

# ── 随机切换 ──────────────────────────────────────────────────────
switch_to_random() {
    discover_providers
    if [[ ${#DISCOVERED_PROVIDERS[@]} -eq 0 ]]; then
        print_error "未发现任何 provider 配置文件"
        exit 1
    fi

    local count=${#DISCOVERED_PROVIDERS[@]}
    local selected="${DISCOVERED_PROVIDERS[$((RANDOM % count + 1))]}"
    local display_name
    display_name="$(get_display_name "$selected")"

    print_status "随机选择: $display_name"
    switch_to_provider "$selected"
}

# ── 自动切换 (基于时间/日期) ──────────────────────────────────────
auto_switch() {
    discover_providers
    if [[ ${#DISCOVERED_PROVIDERS[@]} -eq 0 ]]; then
        print_error "未发现任何 provider 配置文件"
        exit 1
    fi

    local HOUR
    HOUR=$(date +%H)
    local DAY_OF_WEEK
    DAY_OF_WEEK=$(date +%u)  # 1-7, 1=Monday

    local selected=""

    # 周末模式 - 从全部 provider 中随机
    if [[ $DAY_OF_WEEK -ge 6 ]]; then
        local count=${#DISCOVERED_PROVIDERS[@]}
        selected="${DISCOVERED_PROVIDERS[$((RANDOM % count + 1))]}"
        print_status "周末模式, 随机选择: $(get_display_name "$selected")"
    else
        # 工作日模式
        if [[ $HOUR -ge 8 && $HOUR -lt 18 ]]; then
            # 白天: 优先 google (如果有)，否则第一个
            if has_provider "google"; then
                selected="google"
            else
                selected="${DISCOVERED_PROVIDERS[1]}"
            fi
            print_status "工作日白天 ($HOUR:00), 选择: $(get_display_name "$selected")"
        elif [[ $HOUR -ge 18 && $HOUR -lt 22 ]]; then
            # 傍晚: 从 google/openai 中选 (如有)，否则随机
            local evening_pool=()
            for p in google openai; do
                has_provider "$p" && evening_pool+=("$p")
            done
            if [[ ${#evening_pool[@]} -gt 0 ]]; then
                selected="${evening_pool[$((RANDOM % ${#evening_pool[@]} + 1))]}"
            else
                local count=${#DISCOVERED_PROVIDERS[@]}
                selected="${DISCOVERED_PROVIDERS[$((RANDOM % count + 1))]}"
            fi
            print_status "傍晚时段 ($HOUR:00), 选择: $(get_display_name "$selected")"
        else
            # 夜间: 从 github/minimax 中选 (如有)，否则随机
            local night_pool=()
            for p in github minimax; do
                has_provider "$p" && night_pool+=("$p")
            done
            if [[ ${#night_pool[@]} -gt 0 ]]; then
                selected="${night_pool[$((RANDOM % ${#night_pool[@]} + 1))]}"
            else
                local count=${#DISCOVERED_PROVIDERS[@]}
                selected="${DISCOVERED_PROVIDERS[$((RANDOM % count + 1))]}"
            fi
            print_status "夜间时段 ($HOUR:00), 选择: $(get_display_name "$selected")"
        fi
    fi

    switch_to_provider "$selected"
}

# 检查某个 provider 是否存在
has_provider() {
    local target="$1"
    for p in "${DISCOVERED_PROVIDERS[@]}"; do
        [[ "$p" == "$target" ]] && return 0
    done
    return 1
}

# ── 列出所有 provider ─────────────────────────────────────────────
list_providers() {
    discover_providers
    echo ""
    echo "已发现 ${#DISCOVERED_PROVIDERS[@]} 个 Provider 配置:"
    echo ""
    for provider in "${DISCOVERED_PROVIDERS[@]}"; do
        echo -e "  ${GREEN}$provider${NC} ($(get_display_name "$provider"))"
        echo "    配置: $(get_provider_config "$provider")"
    done
    echo ""
    echo "添加新 Provider: 创建 ${CYAN}\$CONFIG_DIR/oh-my-opencode.<name>.jsonc${NC}"
    echo ""
}

# ── 解析别名 ──────────────────────────────────────────────────────
resolve_alias() {
    local input="$1"
    if [[ -n "${KNOWN_ALIASES[$input]:-}" ]]; then
        echo "${KNOWN_ALIASES[$input]}"
    else
        echo "$input"
    fi
}

# ── 主逻辑 ────────────────────────────────────────────────────────
main() {
    local cmd="${1:-status}"

    case "$cmd" in
        random|r|R|rand)
            switch_to_random
            ;;
        auto|a|A)
            auto_switch
            ;;
        status|s|S)
            show_current_status
            ;;
        list|l|L|ls)
            list_providers
            ;;
        help|h|-h|--help)
            echo "用法: switch-omo [provider|auto|random|status|list]"
            echo ""
            echo "命令:"
            echo "  <provider>  切换到指定 provider (支持别名)"
            echo "  auto        根据时间/日期自动选择"
            echo "  random      随机选择一个 provider"
            echo "  status      查看当前状态"
            echo "  list        列出所有可用 provider"
            echo "  help        显示此帮助"
            ;;
        *)
            # 解析别名，然后尝试作为 provider 名
            local provider
            provider="$(resolve_alias "$cmd")"
            local config_file
            config_file="$(get_provider_config "$provider")"

            if [[ -f "$config_file" ]]; then
                switch_to_provider "$provider"
            else
                print_error "未知命令或 provider: $cmd"
                echo ""
                echo "可用 provider:"
                discover_providers
                for p in "${DISCOVERED_PROVIDERS[@]}"; do
                    echo -e "  ${GREEN}$p${NC} ($(get_display_name "$p"))"
                done
                echo ""
                echo "运行 ${CYAN}switch-omo help${NC} 查看帮助"
                exit 1
            fi
            ;;
    esac
}

main "$@"
