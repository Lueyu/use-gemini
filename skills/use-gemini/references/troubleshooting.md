# 🩺 完整排障手册（含真实事故时间线）

## 症状 → 根因 → 处置

| # | 症状 | 根因 | 处置 |
| --- | --- | --- | --- |
| 1 | 转圈很久、假死 30min~1h45m，最后自动切回别的模型 | carbon prefill > 默认 idle 300s 被判 TIMEOUT，5 次重试整份重发 | google provider 设 `streamIdleTimeoutMs: 900000`、`maxRetries: 3`，重启宿主 |
| 2 | `429 RESOURCE_EXHAUSTED`，子代理批量 failed | 并发 × 大上下文冲爆共享 TPM | 停火 → 等 `retryDelay` → 降并发到 ≤2/串行 → 缩单请求；升 Tier 需用户决定 |
| 3 | 浏览器/系统代理能上 Google，agent 连不上（WinError 10060、connect timeout） | agent HTTP 层只认 `HTTP(S)_PROXY` 环境变量，不读系统代理 | 永久化环境变量并重启宿主 |
| 4 | 本地 Python 网关/服务启动即崩：`httpx.InvalidURL: Invalid port: ':1]'` | `NO_PROXY` 含裸 IPv6 `::1`，rfc3986 误解析 | NO_PROXY 只留 `localhost,127.0.0.1`；网关侧加清洗兜底 |
| 5 | 本地端口无人监听，客户端收到 `503 Service Unavailable: Unknown error` | 常驻网关进程死了（被父终端连带杀掉 / 崩溃） | 用脱离终端的方式重启；查它自己的日志与端口 |
| 6 | 长回答中途 `IncompleteRead` / 空回复 | `maxTokens` 太小（如 200）或被截断 | 显式设 32768；区分 EMPTY_RESPONSE 与真空输出 |
| 7 | 改了配置"没生效" | DSH yml 仅启动时读取；explorer 持有旧环境块 | 完全退出宿主；必要时重启 explorer/注销重登 |
| 8 | Node 原生 fetch 不走代理 | 未设 `NODE_USE_ENV_PROXY=1`（Node < 自动行为） | 自研脚本设该变量；DSH 自身用 undici dispatcher 不需要 |
| 9 | 重试退避不够，429 后立刻又撞 | 默认 maxDelay ~10s < Google 要求 40~47s | 退避 maxDelayMs 调到 30000+，并人工等够 retryDelay |
| 10 | 子代理状态停在 `TIMEOUT→retry→retry-started` | 旧超时下的重试环，持续烧调用 | 停子代理/重启宿主，再用新参数 |
| 11 | 改了系统代理注册表，新开的程序还是没代理 | 环境变量不是一回事；explorer 没收到 WM_SETTINGCHANGE | 用用户级环境变量而非仅注册表；重启 explorer 或重登录 |
| 12 | 网关日志在某秒戛然而止、无异常栈 | 进程被外部强杀（父 shell 被超时回收） | 常驻进程用服务/开机项/Start-Process/nohup，别挂在排查终端下 |

## 三步分诊（先判断是哪一类病）

1. **网络通不通？** `scripts/check-gemini.sh`：直连超时 + 走代理通 = 代理问题（症状 3）。两者都不通 = 代理软件/线路问题。
2. **请求到没到 Google？** 看用量账本：inputTokens 在涨 = 到了；outputTokens≈0 且调用次数异常多 = 超时+重试环（症状 1）或配额（看会话存档里是不是 429）。
3. **错误码是什么？** 429=配额（症状 2）；TIMEOUT/空=超时截断（症状 1/6）；连接错误=代理（症状 3）；本地 503/崩溃=环境变量或网关进程（症状 4/5/12）。

## 真实事故时间线（2026-11-28，单机，供复刻判断）

1. **代理不生效**：DSH 只在启动时读 `HTTP(S)_PROXY`；系统代理开着也没用，直连 Google 必超时。→ 用户级永久环境变量 + 代理软件开机自启，问题消失。
2. **NO_PROXY 误伤 Codex**：永久变量里图省事写了环回 `::1`，Python httpx 解析崩溃，本地统一网关（8788）起不来，Codex "waiting for network / Reconnecting"。→ 删 `::1`，并在网关代码加清洗。
3. **carbon 假死**：大上下文 carbon prefill >5 分钟触发默认 300s idle timeout，连环 5 次重试，表现为 1h45m 无输出后自动切模型。独立探针证明网络与 Google 完全正常（40 万字输入：TTFB 42.6s、224s 完成、finish=stop）。→ google provider 900s idle / 3 次重试。
4. **子代理 429 团灭**：5 个 carbon 子代理同一秒起、整文件读源码，一分钟内冲破 Tier 1 的 200 万 input TPM，两个干净死亡（429 turn/end），三个陷在超时重试环。→ Gemini 子代理 ≤2 并发、单请求 ≤10 万输入、批量重活换模型。
5. **网关被排查终端带走**：前台启动的网关随一个跑满 300s 被杀的 shell 一起死，Codex 收到 503。→ 改为 Start-Process 脱离终端。

## 判障数据位置（DSH）

- 用量账本：`~/.dsh/dsh-usage/usage-ledger.json`（days→providers→models：calls/inputTokens/outputTokens/cacheRead）。
- 子代理存档：`~/.dsh/sessions/<workspace>/<agent-id>/session.v4.jsonl.zstd`
  - 解：Python `zstandard` 或 Node `zlib.zstdDecompressSync`；关键字段 `turn/end.reason.error.message`、`assistant/attempt.stream[].chunk.reason`。
- 应用日志目录可能为空（DSH 桌面端默认不落详细运行日志），所以优先用账本+会话存档判障。

## 永远不要做

- 不要替用户点 rate-limit reset、升套餐、花余额（一次性/计费资源必须先问）。
- 不要把 API key 写进 git 跟踪文件或截图/日志。
- 不要在 NO_PROXY 放裸 `::1`。
- 不要把 429 当网络问题硬重试。
- 不要在常驻排查 shell 里前台启动需要长期运行的网关。
