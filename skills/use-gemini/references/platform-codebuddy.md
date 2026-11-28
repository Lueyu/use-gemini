# ⚠️ 腾讯云 CodeBuddy（codebuddy.cn）

> 专门一页是因为**名字容易和别的产品混淆**，而且它是闭源、按账号提供模型的，不能想当然给配置字段。

## 必须先分清两个 "CodeBuddy"

| 产品 | 地址 | 性质 | 自带 Gemini key？ |
| --- | --- | --- | --- |
| **腾讯云代码助手 CodeBuddy** | codebuddy.cn / 腾讯云文档 | 闭源商业产品，按订阅/账号供模型，设置在 IDE 插件面板/企业管理后台 | **以官方模型列表与设置面板为准**，历史上不面向终端用户开放"随便填一个 Google key" |
| 开源扩展 CodeBuddy | getcodebuddy.dev / github olasunkanmi-SE/codebuddy | VS Code 开源扩展 | 文档中有 `google.gemini.apiKeys` / `google.gemini.model` 设置项（存 OS keychain） |

两者配置方式完全不同。用户说"CodeBuddy"时先确认是哪一个，**不要把开源扩展的设置项套到腾讯产品上**。

## 接入 Gemini 的正确姿势

### 腾讯云 CodeBuddy（闭源）

1. 让用户打开 CodeBuddy 的**模型选择/设置面板**，看官方是否列出 Gemini 系模型——有就直接选用，由腾讯侧出模型，不需要用户的 Google key。
2. 如果面板没有 Gemini：
   - 查官方文档/客服是否支持**自定义模型 / 本地网关 / 第三方 OpenAI 兼容 endpoint**；企业版模型配置在管理后台（见腾讯云 CodeBuddy 企业文档"模型配置"页）。
   - 官方文档站是前端渲染（直接抓 URL 常常拿不到正文），**以用户在真实 UI 里看到的选项为准**，让用户截图，不要凭空写 toml/json 字段。
3. 若支持自定义 OpenAI 兼容 endpoint，可指向：
   - 直连：`https://generativelanguage.googleapis.com/v1beta/openai`
   - 或用户自建的本地统一网关（注意 NO_PROXY 的 `::1` 坑，见 [platform-openai-compatible.md](platform-openai-compatible.md)）。
4. 代理：插件走 Node/系统网络时，同样可能只认环境变量，按阶段②A 永久化 `HTTPS_PROXY`。

### 开源 CodeBuddy 扩展

- VS Code 设置（`Ctrl/Cmd+,` 搜 codebuddy）：`google.gemini.apiKeys` 填 key、`google.gemini.model` 选模型；key 存在系统 keychain，不落 settings.json 明文。
- 也可用它的 `local` provider 指向任意 OpenAI 兼容 endpoint（`local.baseUrl`）。
- 以上字段来自该开源项目文档（getcodebuddy.dev），不同版本可能变化，配置前在本机设置 UI 里核对实际存在的键。

## 不要做的事

- ❌ 在腾讯 CodeBuddy 里编造一个"配置文件路径"让用户去改。
- ❌ 把开源扩展文档当腾讯官方文档。
- ❌ 替用户在企业后台改模型策略/额度（涉及组织与账单，先确认授权）。
