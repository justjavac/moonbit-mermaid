# Pele 性能分析：为什么它能把 Mermaid 渲染得这么快

> 分析对象：[`obsidianmd/pele`](https://github.com/obsidianmd/pele) v1.13.0（MIT）。
> 本文基于其源码（`src/` 下 291 个 TypeScript 文件，约 53,000 行）与官方基准脚本
> `scripts/bench.mjs` 整理，结论用于指导 `justjavac/mermaid` 的实现取舍。

## 结论先行

Pele 的高性能不是单点优化，而是**把 Mermaid 渲染从"浏览器框架 + 通用图布局库"改写成一条
为 SVG 输出定制的、数据导向的同步流水线**：

1. **零运行时依赖、无 DOM、同步执行**，去掉了 Mermaid.js 的 dagre/elk、DOMPurify、
   通用 AST 与 DOM 测量链路；
2. **手写词法/语法分析器**，用字符码状态机、`Uint8Array` 查表和扁平 token 数组替代
   通用正则/语法框架；
3. **自研 Sugiyama 风格分层布局**，全程使用 `Int32Array`/`Float64Array` 扁平数组与
   CSR 邻接表，热路径几乎不分配对象，并用 Fenwick 树计数交叉、限制迭代与虚拟节点数；
4. **不依赖 canvas 的字体度量**（95 项 Arial 字宽表 + 懒解包），浏览器侧 canvas 测量带
   缓存；
5. **面向字符串输出的微优化**：整数百分为单位格式化坐标、按需转义、CSS 变量主题
   （换肤不重渲染）、单 span 标签快路径；
6. **可裁剪的入口与懒加载**：按图类型拆包，主入口可只注册需要的图类型，减少解析/编译
   与包体开销。

下面按流水线阶段拆解，并标注源码位置。

---

## 1. 架构与运行时：先砍掉大依赖

- `package.json` **没有任何 `dependencies`**，只有 8 个 devDependencies。
- 渲染完全同步、不读 DOM（`AGENTS.md` 明确要求 "Rendering must be synchronous, without
  DOM access"），文本宽度用内置度量表，而非浏览器 `measureText`。Mermaid.js 在浏览器里
  需要反复触发布局/测量，Pele 把这一步变成纯算术。
- 每个图类型是独立的 `{ parse, render }` 模块（`src/diagrams/<type>/`，35 种），
  `src/core.ts` 只做 `register()` 注册表；`src/entries/*` 与 `src/lazy.ts` 支持按需加载。
  用户只画 flowchart 时不必解析/加载其他 34 种图的解析器。
- 输入/输出有硬上限：`DEFAULT_LIMIT = 50000` 字符、`DEFAULT_MAX_EDGES = 5000`、
  `DEFAULT_OUTPUT_LIMIT = 4_000_000`，并对深递归做 `RangeError` 兜底
  （`src/core.ts`）。这避免了病态输入把布局复杂度放大到不可控。

## 2. 解析：手写状态机 + 扁平数组

以 flowchart 为例（`src/diagrams/flowchart/`，约 3,050 行）：

- **词法器**（`lexer.ts`，955 行）：`tokenize()` 直接在 `src` 上按 UTF-16 code unit
  扫描，状态用整数枚举 `S`，输出三个并行数组 `types / texts / starts`
  （`Tokens` 接口），而不是为每个 token 创建对象。节点字符集预填到
  `NODE_CHAR = new Uint8Array(128)`，判断是 O(1) 数组查表；只有少量固定模式使用
  带 `y`（sticky）标志的正则，避免回溯与全局正则扫描。
- **语法分析器**（`parser.ts`，623 行）：用 `Uint8Array(T.EOF + 1)` 预计算 token
  类别位图（`ID`、`ALPHANUM`、`NO_TAGS`、`STYLE_PART`），产生式判断是整数集合查询；
  token 类型是 `const enum` 整数，比较快且无字符串分配。
- **预处理**（`preprocess.ts`）：换行归一化、去注释、实体编码各做一次；错误定位所需的
  源码映射（`inSource`）是**惰性构建**的——正常渲染路径不付这笔开销。
- **字符分类**（`util/chars.ts`、`util/unicode.ts`）：ASCII 快速路径 + 压缩区间表的
  二分查找（`isUnicodeLetter`），避免每次调用 `RegExp` 或 ICU。

## 3. 布局：自研分层布局，数据导向、工作量有界

核心在 `src/layout/layered.ts`（2,227 行），是整个项目最重的模块，也是性能关键路径。

### 3.1 扁平数组 + CSR，无热路径对象分配

`layered()` 一开始就把节点/边转成：

- `W / H / KIND / RANK`：`Float64Array` / `Uint8Array` / `Int32Array`；
- `EF / ET / EFD / ETD`：切分后的 rank-to-rank 段；
- `succStart / succE`、`predStart / predE`：**CSR 邻接表**（前缀和 + 连续数组），
  遍历邻居是顺序内存访问；
- `layerStart / order / pos`：层内顺序与位置，预分配复用。

整个 2,227 行中 `new Map` / `new Set` 只出现 7 次（且不在主要迭代循环里），
`Math.hypot` / `Math.sqrt` 只出现 2 次。对比 dagre 等通用库大量使用对象、闭包与
动态数组，V8 的隐藏类与 GC 压力小得多。

### 3.2 边切分与虚拟节点

每条跨多层的边都被切成相邻层之间的段，中间插入 dummy 节点；带标签或平行边时
`step = 2`，让标签/平行边在中间层占位（`layered()` 开头）。同时设置
`MAX_DUMMIES = 20000`：超长边过多时把部分边标记为 `direct` 不切分，保证最坏情况
工作量有上界。

### 3.3 交叉最小化：重心扫描 + Fenwick 树计数 + 早停

- `sortByBary` / `sortRange`：层内排序用轻量插入/基数式排序，小度数时不引入通用
  `Array.sort` 的比较器开销；
- `reduceCrossings()`：交替上下扫描，用 `Int32Array` 的树状数组（`tree`）统计相邻层
  之间的交叉数，复杂度约 `O(E log N)`，而不是逐对边 `O(E²)`；
- `MAX_SWEEPS = 24`，并在达到 0 交叉时提前结束；
- 只保留历史最优层序。

### 3.4 坐标分配：局部迭代 + 固定上限

`position()`、`settle()`、`snap()`、`straighten()`、`alignPorts()`、`assignTracks()`、
`alignLabels()` 等通过多轮局部松弛把节点/边端点/标签对齐：

- 每轮只扫描相邻层与相邻节点，使用固定小数组（`LINE_A`/`LINE_B` 采样表）；
- 用 `MAX_GAP = 3`、`MAX_WEIGHED = 400` 等常量限制需要精细处理的范围；
- 目标是"先保证不重叠/可分辨，再尽量拉直"，避免求解全局二次规划；
- 提供 `orderOnly` 模式，只求交叉与顺序时跳过完整路由。

### 3.5 方向复用

所有方向（TD/LR/RL/BT）都按纵向布局计算，再在输出阶段旋转/映射坐标，避免为每个方向
维护一套布局算法，也提高了代码局部性。

## 4. 文本度量：查表代替 DOM

`src/text/measurer.ts`：

- `metricsMeasurer`：把 Arial 常规/粗体 95 个可打印 ASCII 字符的前进宽度（千分之一 em）
  压缩成 base36 字符串，首次使用时解包成 `Uint16Array`；ASCII 走数组直查，CJK/全角
  按 1000、组合/零宽字符按 0 处理，其他字符按 580 估算。宽度计算是**纯整数累加**，
  最后一次性乘以字号/1000。
- 浏览器环境才启用 `canvasMeasurer`：`OffscreenCanvas`（或隐藏 canvas）测量，按
  `Map<font, Map<text, width>>` 缓存，最多 20,000 条；`FontFaceSet` 大小变化时才清缓存；
  字体未加载完成时不用 fallback 结果污染缓存。
- 标签排版（`src/text/label.ts`，445 行）先切行/分段并缓存每行宽度与高度；
  `labelSvg()` 对"单行、纯文本、无样式/图标/公式"的常见情况走快路径，直接输出一个
  `<text>`，不生成 `<tspan>` 包装。

## 5. SVG 输出：减少字符串与数字格式化成本

`src/svg/builder.ts`、`root.ts`、`theme.ts`：

- **坐标格式化**：`num(value)` 先把坐标乘 100 四舍五入成整数，整数部分转字符串，
  小数部分查 100 项 `FRACTION` 表拼接；只有极大数才回退 `String(n/100)`。
  JS 里 `Number.prototype.toString`（尤其非整数）比整数运算+查表慢不少，而 SVG 中坐标
  数量与节点/边数成正比。
- **按需转义**：`esc()` 先用 `RE_NEEDS_ESC.test(text)` 探测，绝大多数标签无需替换；
  需要时一次正则替换并丢弃非法 XML 字符。
- **CSS 变量主题**：根元素一次性把公开的 `--pele-*` 映射为短别名 `--_*`；所有颜色/
  字体通过 `var()` 引用，换主题只改 CSS，不重渲染 SVG。
- **紧凑输出**：属性直接拼字符串（无 DOM API/模板引擎），`labelSvg` 快路径、共享样式
  提取，减少重复属性。
- 安全过滤（URL/样式/尺寸）也在字符串构建前完成，避免二次解析。

## 6. 工程与基准

- `scripts/bench.mjs`：固定语料（Mermaid 文档示例 + 生成树/网格图，50/500 节点），
  预热后按时间预算采样取中位数；`scripts/bench-mermaid.mjs` 在 headless Chrome 中与
  Mermaid.js 对比并统计包体。
- 解析器对照 Mermaid 官方 parser spec，并做差分 fuzz（README "Compatibility"）。
- 所有输出对相同输入与度量器确定（`AGENTS.md`），便于快照测试与缓存。

## 对 `justjavac/mermaid` 的借鉴与取舍

`justjavac/mermaid` 是本仓库中的 MoonBit 实现，采纳了上述可迁移的原则：

| Pele 的做法 | MoonBit 移植 |
| --- | --- |
| 手写字符状态机解析、无正则 | `src/parse.mbt` 直接按 UTF-16 code unit 扫描；节点 id 用开放寻址扁平表 intern |
| 扁平数组 + CSR 布局 | `src/layout.mbt` 全程 `Array[Int]`/`Array[Double]`，CSR 前后驱，无热路径 Map/对象 |
| 边切段 + dummy + 标签节点 + `step=2` | 同样实现，并保留 5000 边上限 |
| 重心扫描 + 树状数组计交叉 + 保留最优 | 同样实现，6 轮扫描、0 交叉早停 |
| 迭代坐标松弛 | 用 PAV（pooled adjacent violators）块合并做一维最小二乘压缩，8 轮交替松弛 |
| Arial 字宽表、无 DOM 度量 | `src/measure.mbt` 内置同样的 95 项字宽表 |
| 整数百分位坐标格式化 | `fmt_num` 以整数运算 + 小数拼接输出坐标 |
| 单 span 标签快路径、按需转义 | 标签行拆分缓存；`escape_xml` 先探测再替换 |
| CSS 变量主题 | 根元素 `--mm-*` 变量（映射到 `--mermaid-*`） |

尚未覆盖的部分（相对 Pele）：Pele 支持全部 35 种图类型，并对布局质量（轨道分配、
标签避让、子图约束布局等）做了大量精细迭代；`justjavac/mermaid` 目前聚焦 **flowchart**
（含子图包围框、主要节点形状、边样式/标签/方向），子图目前只参与包围框绘制而不约束
分层布局。性能对比见 `BENCH.md`。
