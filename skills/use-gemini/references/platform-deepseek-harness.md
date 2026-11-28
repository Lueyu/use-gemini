# 🛠 DeepSeek Harness (DSH) 配置全细节

> 以下来自真实机器的实测（2026-11，Windows 桌面端）。路径/字段随版本可能变化，**动手前先 `cat` 实际文件确认**，不要盲抄。

## 关键路径（Windows）

| 用途 | 路径 |
| --- | --- |
| Profile 配置（provider/model/超时） | `C:\Users\<用户>\.dsh\profiles\desktop\cordis.patch.yml` |
| 凭据 | `C:\Users\<用户>\.dsh\.credentials.yaml`（**含密钥，勿外泄/勿入库**） |
| 用量账本（判障） | `C:\Users\<用户>\.dsh\dsh-usage\usage-ledger.json` |
| 会话/子代理存档 | `C:\Users\<用户>\.dsh\sessions\<workspace编码>\<session-id>\session.v4.jsonl.zstd` |
| 应用本体 | `D:\dsh\resources\app.asar`（版本相关，仅供排查，勿改） |

macOS/Linux 对应 `~/.dsh/`。

## ① 网络前提

DSH 的 HTTP 代理层（实测为 undici dispatcher）**启动时只读进程环境变量** `HTTP_PROXY/HTTPS_PROXY/NO_PROXY`，不读 Windows 注册表系统代理。所以：

- 永久化这三个变量（HKCU `Environment`），代理软件开机自启，DSH 照常用原图标启动即可，不需要包装脚本。
- 改完环境变量要**重启 DSH**，且从旧 explorer 派生的进程可能持有旧环境块（注销重登或重启 explorer 最稳）。
- NO_PROXY 环回只写 `localhost,127.0.0.1`，**禁止裸 `::1`**（会让基于 httpx 的第三方本地网关崩溃；DSH 自身 undici 虽容忍，但全局变量会影响别的程序）。把不需要走代理的域名加上，例如国内 LLM 网关域名。
- 无需设置 `NODE_USE_ENV_PROXY`：DSH 自己用 undici dispatcher，不依赖 Node 原生 fetch 的环境代理开关。

验证（DSH 同款 undici 思路）：走代理访问 Google 应连通（无 key 探测时 401/404 都算网络通），NO_PROXY 内域名应直连。

## ② 加 Gemini provider

在 `cordis.patch.yml` 的 providers 下新增 google 节点（示意，字段以实际文件里其他 provider 的写法为准）：

```yaml
providers:
  google:
    type: openai-completions            # 走 Gemini 的 OpenAI 兼容入口
    baseURL: https://generativelanguage.googleapis.com/v1beta/openai
    apiKeyEnv: GOOGLE_API_KEY           # 从环境/凭据存储注入，绝不硬编码
    # —— 超时与重试：只挂在 google，不影响其他 provider ——
    streamIdleTimeoutMs: 900000         # 15 分钟（出厂默认 300000）
    retryPolicy:
      mode: normal
      maxRetries: 3                    # 出厂默认 5（大上下文不建议）
      backoff:
        initialDelayMs: 1000
        maxDelayMs: 30000              # 出厂约 10000；Google 429 常要求等 40~47s
        jitterRatio: 0.2
    models:
      gemini-4-carbon:
        maxTokens: 32768               # 显式给，避免长回答 IncompleteRead
      gemini-4-argon:
        maxTokens: 32768
      # flash 系列通常无需特别调参，可只写模型 id
```

要点：

- **改 yml 前备份**（`cordis.patch.yml.bak-YYYYMMDD`）；yml 只在启动时读取，**改完必须完全退出 DSH 进程再启动**。
- 超时键支持 provider / profile / model 级；实测 schema 对 `streamIdleTimeoutMs` 校验范围是 `1000..2147483647`，非法值会启动报错（错误文案含 "idle timeout must be an integer from 1000 through 2147483647"）。
- 相关键还有 `requestTimeoutMs`（请求总时长）、`attemptTimeoutMs`、`balanceTimeoutMs`，一般不用动；多数"假死"是 idle timeout 而不是总超时。
- 默认可重试错误类别包含 `EMPTY_RESPONSE / RATE_LIMIT / SERVER / TIMEOUT / TRANSPORT`——所以 429 和超时都会触发整份重发，这是大上下文下"越重试越糟"的根源。
- 设默认模型：DSH 的默认模型（本例为 `gateway/doubao-seed-2.1-pro`）也在该 yml 的对应 patch 键里；切换主力模型按用户要求改，不要擅自改。

## ③ 验证

1. 连通性：`scripts/check-gemini.sh`（走代理对 Gemini OpenAI 入口发最小请求）。
2. DSH 内：新会话选 Gemini 模型，发"只回复 OK"，确认非流式成功；再发一个需要思考的问题，确认流式不断。
3. 看账本 `dsh-usage/usage-ledger.json`：当天 `google/<model>` 的 calls 增长、inputTokens 正常、**outputTokens 不为 0**（持续 0 输出 = 又超时/被截断）。

## ④ 子代理并发（DSH 用户最容易踩）

- DSH 可一次起多个 subagent / workflow；同一 Google key 下 **Gemini 子代理默认 ≤2 并行**，Tier 不明时串行。
- 批量并行代码审计这类重活，用国内网关模型跑，Gemini 只做少量强推理汇总。
- 子代理挂死后会在 `sessions/.../<id>/session.v4.jsonl.zstd` 留下 `turn/end` 的错误（可用 `zstandard` 或 Node `zlib.zstdDecompressSync` 解）。正在 `TIMEOUT→retry→retry-started` 空转的子代理会持续消耗配额，重启 DSH 最干净。

## 判障手法速查

```bash
# 账本（Python 示例）
python - <<'PY'
import json
d=json.load(open(r"C:\Users\<用户>\.dsh\dsh-usage\usage-ledger.json"))
# 结构：days[] -> providers -> models，看 calls/inputTokens/outputTokens/cacheRead
PY
```

- 请求到达 Google 但 outputTokens≈0 → 超时截断或空回复（调阶段③）。
- 会话存档 `turn/end` 含 `429 ... RESOURCE_EXHAUSTED ... retryDelay` → 配额（阶段④）。
- 根本连不上 → 代理（阶段②A）。
