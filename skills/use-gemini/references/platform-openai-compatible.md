# 🔌 Codex / Claude Code / 通用 OpenAI 兼容客户端

Gemini 官方提供 **OpenAI 兼容入口**：

```
Base URL: https://generativelanguage.googleapis.com/v1beta/openai
Key:      你的 AI Studio key（AIza...）
Model:    gemini-4-carbon / gemini-4-argon / gemini-2.5-pro / gemini-2.5-flash ...（以账户实际可用为准）
```

> 模型可用列表随账户/时间变化，配置前用 `GET {baseURL}/models` 带 key 探一次，别写死一个对方账户没有的模型 id。

## Codex CLI（含本地网关形态）

Codex 的配置通常在 `~/.codex/config.toml`。直连 Gemini provider 形态（示意，字段以本机版本 `codex --help`/官方文档为准）：

```toml
model = "gemini-2.5-pro"
model_provider = "gemini"

[model_providers.gemini]
name = "Gemini"
base_url = "https://generativelanguage.googleapis.com/v1beta/openai"
env_key = "GEMINI_API_KEY"
wire_api = "responses"   # 或 chat，按版本支持情况
```

### 本地统一网关（真实环境里很常见，也最容易被环境变量坑）

有些部署在本机跑一个 Python 网关（如 127.0.0.1:8788）把多个上游统一成 OpenAI/Responses 接口，Codex 指向本地：

```toml
model_provider = "unified"
base_url = "http://127.0.0.1:8788/backend-api/codex"
```

排查要点（实测事故）：

- 这类网关若用 **Python httpx**，会 `trust_env` 读取全局 `NO_PROXY`。**NO_PROXY 里出现裸 `::1` 会让 httpx 启动即崩**：`httpx.InvalidURL: Invalid port: ':1]'`，表现为端口无人监听、Codex 收到 `503 Service Unavailable / Unknown error`。修法：从 NO_PROXY 删除 `::1`，只保留 `localhost,127.0.0.1`；必要时在网关代码里对 NO_PROXY 做清洗兜底。
- 判断网关是否活着：看它自己的访问日志有没有持续刷 `status=200`；裸 `curl /models` 可能因缺本地鉴权头返回 401/403，这**不是故障**。
- **不要在一个会被超时回收的排查 shell 里以前台子进程方式启动常驻网关**——shell 被杀会把网关一起带走（日志在某一时刻戛然而止、无异常栈）。要用服务/开机项/`Start-Process -WindowStyle Hidden`（Windows）或 `nohup`/`systemd`（Unix）让它脱离终端。
- 网关出 Google 的代理通常由它自己进程的 `HTTP_PROXY/HTTPS_PROXY` 决定，和终端里的设置可以不同。

## Claude Code / 其他 agent

Claude Code 等宿主对"任意 OpenAI 兼容模型"的支持方式随版本而变（设置项、`ANTHROPIC_*` 兼容层、或经第三方网关）。统一原则：

1. 找到该宿主"自定义模型 / OpenAI-compatible provider"配置面；
2. 填上面的 Base URL + key（用环境变量注入，勿写进会提交的文件）；
3. 模型 id 先 `/models` 探活；
4. 若宿主不走环境变量代理，同样按阶段②A 永久化 `HTTPS_PROXY`。

## 任意 OpenAI 兼容客户端（Cherry Studio / ChatBox / LobeChat / 自研 SDK）

- 填 Base URL、API Key、Model 三项即可。
- OpenAI Python/Node SDK 认 `OPENAI_BASE_URL` / `baseURL` 与 `HTTPS_PROXY`；Python `openai` + httpx 同样受 NO_PROXY `::1` 坑影响。
- 自研代码建议显式设 httpx/openai client 的超时与 `max_retries`，大上下文 carbon 不要用 5 分钟以下的读超时。

## 验证

```bash
# 带 key 探模型列表（把 $KEY 换成实际注入方式，别把 key 打进 shell 历史/截图）
curl -sS https://generativelanguage.googleapis.com/v1beta/openai/models \
  -H "Authorization: Bearer $KEY" | head -c 400
```
