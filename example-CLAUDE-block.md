<!--
  这是「A 类 prefix 失配防护」的 CLAUDE.md 冻结块。

  ★ v1.2.0 起：安装器的 Install ALL / protect 会自动把下面这段写进**全局** ~/.claude/CLAUDE.md
    （marker 包裹、幂等、对所有项目生效）。所以一般你不需要手动做任何事。

  本文件仅在你想要**项目级**而非全局冻结块时手动使用：
  把下面从行首「# 缓存稳定规则」开始的整段（跳过本 HTML 注释），追加到你目标项目根目录的
  CLAUDE.md 末尾（没有就新建）。只追加、不要覆盖你已有的内容。

  This is the CLAUDE.md freeze block for A-class prefix-invalidation hardening.
  ★ Since v1.2.0 the installer (Install ALL / protect) auto-writes this into the GLOBAL
    ~/.claude/CLAUDE.md (marker-wrapped, idempotent, all projects) — usually nothing to do.
  Use this file only if you want a PROJECT-level block instead: append everything below
  (from the line-start "# 缓存稳定规则", skipping this HTML comment) to your target project's CLAUDE.md.

  本文件是「全量版」(含「## 冻结 MCP」节)。安装器的进阶选项 "Protect (no MCP freeze)" /
  protect-keep-mcp 会在运行时从这份全量正文裁掉「## 冻结 MCP」那一节再写入(no-mcp 变体),
  无需你单独维护一份。 / This is the FULL version. The installer's advanced
  "Protect (no MCP freeze)" option derives the no-mcp variant at runtime by stripping the
  "## 冻结 MCP" section from this same text.
-->

# 缓存稳定规则（A 类 prefix 失配防护 · 冻结区，勿中途改本文件）

> prefix 失配 = 缓存按全价重算（~10×），与 TTL 无关。以下规则冻结 prefix，降低任务中途的缓存重写。
> 渲染顺序 tools → system → messages；tools 在位置 0，动一下三层全废。
> 本文件本身是 system 前缀的一部分——一次写好、之后不再中途改。

## 冻结 MCP（最高优先级）
- 长会话**开局**一次性配好所有 MCP server，整段**绝不中途**启停 / 启用 / 禁用 / 切换任何 MCP。
- 任何「MCP 开关类」操作（启停服务、切换某个 MCP 的开关 skill）都会改变工具列表 → tools 前缀变 → 整缓存重建。要做就在两次会话之间做：先 /clear 或重启，再开局配好。
- （若装了本套件的提醒 hook，中途触发 MCP 开关类 skill / 首次 mcp__* 调用时会收到一条非阻断提醒。）

## 冻结 ENABLE_TOOL_SEARCH（若已开启）
- 保持当前状态，别为「省 token」中途开关它——开关它本身会改变 tools 装配方式。
- 说明：tool search 是把工具 schema **append 到 tools 尾部**（复用旧前缀做 read、只写增量），是 mid-session 工具变更的**解药**，不是病因。开着对缓存稳定有利。

## 冻结 prefix 内容
- 会话中途**不改** CLAUDE.md（本文件）/ 任何 memory 文件 / settings.json 的 env 块——它们都在 system 前部，改一字节后面全废。
- 要改：批量改完，再 /clear 开新会话让改动一次性进 prefix。
- **不中途 /model 切模型**：不同模型（Opus / Sonnet / Haiku）是分开的 cache prefix 池，切 = 整缓存 miss。一段任务锁一个模型到底。

## 限制单 turn fan-out
- 单个 turn 别堆 >15–20 个工具调用（tool_use/tool_result 对）。
- 原因：缓存断点只向前找 20 个 content block，单 turn 超了就够不着上一轮缓存 → 静默 miss。
- 多用子 agent / fork 复用父缓存，而非在主线程一轮内塞满工具调用，也别中途切模型路由。
