# ARIA 产品设计讨论摘要

**日期：** 2026-04-01  
**主题：** 连续对话、语音打断、AI 功能设计、模型选型

---

## 一、连续对话 + 语音打断

### 需求
- 开启对话后持续保持活跃，无需每次手动触发
- 用户说话时 AI 立即停止（barge-in）

### 方案设计

**自动循环：** `advanceConversation()` 结束后自动重启，不回 `idle` 状态

**打断机制：** 将对话 Task 存储为 `conversationTask`，检测到用户开口后 `cancel()` 并重启

```swift
private var conversationTask: Task<Void, Never>?

func interruptSpeaking() {
    guard status == .speaking else { return }
    conversationTask?.cancel()
    Task { await advanceConversation() }
}
```

**实施路径：**
- 阶段 1：逻辑层打通交互体验（Mock）
- 阶段 2：接入真实 STT/TTS
- 阶段 3：接 OpenAI Realtime API 或自建 VAD pipeline

---

## 二、语音打断（VAD）

### 技术方案

| 方案 | 特点 |
|------|------|
| WebRTC VAD | 经典算法，低延迟，强噪声下精度一般 |
| Silero VAD（推荐） | 微型神经网络 ~1MB，精度高，支持 iOS，~30ms 延迟 |
| OpenAI Realtime API | 原生 server-side VAD，最省事，依赖网络 |

### 防误触发策略
- 连续 N 帧（3帧 × 30ms）才确认为语音
- TTS 播放时启用 AEC（回声消除）防止 AI 声音触发 VAD
- 静音持续 500-800ms 才停止录音

### iOS 实现链路
```
AVAudioEngine → Silero VAD → barge-in 触发 → SFSpeechRecognizer(STT) → AI → TTS → 循环监听
```

---

## 三、模型选型

### OpenAI Realtime API
- 模型：GPT-4o（"o" = Omni，原生多模态）
- 音频直接输入输出，无需单独 STT/TTS
- 内置 VAD + barge-in + TTS
- 定价：`gpt-realtime` ~$0.032/分钟(输入) / $0.064/分钟(输出)；mini 版约便宜 3 倍

### 模型分层策略

| 层次 | 模型 | 职责 |
|------|------|------|
| 实时对话 | GPT-4o Realtime | 语音对话、VAD、barge-in |
| 并行分析 | GPT-4o Text API | 语法纠错、词汇标注（每轮）|
| 深度分析 | GPT-4.5 / o3 | 错误模式分析、学习建议（异步）|

---

## 四、AI 语法纠错

### 实现方式：双轨并行

```
用户说话结束
  ├── Realtime API → AI 自然语音回复
  └── GPT-4o Structured Output → EnglishCorrection[]
```

两个请求同时发出，纠错数据在 AI 说话期间完成，用户无感延迟。

### Structured Output Schema
```swift
struct AnalysisResult: Codable {
    let corrections: [EnglishCorrection]
    let annotations: [WordAnnotation]
}
```

**与现有代码对接：** `makeAssistantTokens()` 逻辑不变，数据源从 Mock → 真实 API

---

## 五、AI 词汇标注

### 需求
AI 回复里把用户可能不认识的词自动标注出来（非主动推荐）

### 实现方案

**路线 A（本地词表）：** 维护 CEFR 词频表，B2 以上词汇自动标注，零延迟零成本

**路线 B（API，推荐）：** 并入纠错 API 同一次调用，AI 标注自己回复里的难词，释义带上下文更自然

```json
{
  "annotations": [
    {
      "word": "captivating",
      "definitionZH": "迷人的，令人着迷的",
      "contextSentence": "That film sounds captivating!"
    }
  ]
}
```

---

## 六、学习总结设计

### 三层架构

```
实时层（每轮）   → GPT-4o 并行分析    → corrections + vocab → Supabase
会话层（结束时） → GPT-4o 会话摘要    → journal_sessions 表
周期层（每天）   → GPT-4.5 深度分析   → learning_insights 表（cron）
```

### 周期层输出（GPT-4.5）
- 识别错误规律（"过去 7 天有 8 次搞错过去完成时"）
- 对比进步趋势
- 生成针对性学习建议
- 调整词汇复习优先级

**现有复用：** `ReviewScheduler`、`LearningJournalScreen`、`consolidatedMemories()` 均无需修改

---

## 七、复习机制设计

### 结论：无感嵌入优于显性重复

| | 闪卡复习 | 无感嵌入 |
|--|---------|---------|
| 用户感知 | "我在被考试" | "我在聊天" |
| 记忆效果 | 认识但不会用 | 在语境中习得 |
| 坚持率 | 低 | 高 |

### 两个维度

**输入侧（被动）：** AI 回复自然使用今日复习目标词

**输出侧（主动）：** AI 提问引导用户主动说出目标词/句型

### 复习闭环

```
ReviewScheduler 计算今日复习目标
        ↓
注入系统 Prompt："今日复习：[captivating, past perfect, ...]"
        ↓
对话中自然植入（输入侧 + 输出侧）
        ↓
分析 API 检测用户是否正确使用
        ↓
用对了 → 间隔拉长（1→3→7天）
用错了 → 保持短间隔，继续嵌入
```

**自然度优先：** 若当前话题植入目标词显得突兀，跳过等下一轮

---

## 八、整体数据流

```
用户对话
  ↓ 每轮
Supabase（corrections + vocab + annotations）
  ↓ 对话结束
GPT-4o 会话摘要 → journal_sessions
  ↓ 每天 cron
GPT-4.5 深度分析 → learning_insights
  ↓
LearningJournalScreen 展示
```
