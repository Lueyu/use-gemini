# 🤝 Contributing to use-gemini

欢迎！这个 Skill 的价值完全建立在**真实事故、真实机器、真实验证**之上。

## 我们接受什么

- 🐛 新的故障案例与排障路径（请附错误原文、平台、复现条件）
- 🔌 更多 agent 平台的实测配置（文件路径、字段、版本）
- 📊 新模型 / 新 Tier 的真实配额观测（注明时间、模型、quotaValue 原文）
- 🌐 多语言改进、文档勘误、脚本兼容性修复

## 质量红线

1. **不要臆造配置字段。** 拿不准的闭源产品（如腾讯 CodeBuddy 闭源版）宁可写"以官方面板为准"，也不要编一个 toml/json 路径。
2. **配置片段必须来自真实验证**，或明确标注为"示意，字段以实际版本为准"。
3. **绝不提交任何密钥、个人凭据、`.env`、含真实 token 的日志。**
4. 脚本改动请本地验证：
   - `python -m py_compile skills/use-gemini/scripts/quota-calc.py`
   - `bash -n skills/use-gemini/scripts/*.sh install.sh`
   - PowerShell：`[System.Management.Automation.PSParser]::Tokenize((Get-Content -Raw <file>), [ref]$null)`
5. shell 脚本保持 **LF**（`.gitattributes` 已强制），PowerShell 保持 CRLF。
6. SKILL.md 的 YAML frontmatter 须符合 [Agent Skills 规范](https://agentskills.io/specification)：`name` 与目录同名、`description` ≤1024 字符。

## 提交流程

Fork → 特性分支 → PR 到 `main`，PR 描述里写清：解决什么症状、在什么平台验证过。
