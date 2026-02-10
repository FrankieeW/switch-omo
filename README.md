# switch-omo

Oh My OpenCode Provider Switcher - 轻松切换不同的 AI Provider 配置

## 功能

- 支持切换到 GitHub Copilot、Google (Antigravity)、OpenAI (GPT-4)、MiniMax
- 自动根据时间/日期选择合适的 Provider (`auto` 模式)
- 随机切换模式 (`random`)
- 查看当前 Provider 状态

## 使用方法

```bash
# 查看当前状态
switch-omo status

# 切换到指定 Provider
switch-omo github   # GitHub Copilot
switch-omo google   # Google (Antigravity)
switch-omo openai   # OpenAI (GPT-4)
switch-omo minimax  # MiniMax

# 自动选择 (根据时间/日期)
switch-omo auto

# 随机切换
switch-omo random
```

## 安装

```bash
# 复制脚本到 PATH
cp switch-omo-provider.sh /usr/local/bin/switch-omo
chmod +x /usr/local/bin/switch-omo
```

## 依赖

- `zsh`
- `python3`
- `jq` (可选，用于统计)

## 许可证

MIT License
