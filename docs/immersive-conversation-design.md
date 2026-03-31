# ARIA — Immersive Conversation Architecture

## Overview

ARIA's conversation mode is a **fully immersive, free-flowing voice experience**. The user speaks naturally, ARIA listens in real-time, responds with voice, and the user can interrupt at any moment. There are no buttons to press, no rigid turn-taking — just a continuous, living dialogue.

## Core Interaction Model

```
┌─────────────────────────────────────────────┐
│              ALWAYS LISTENING                │
│                                             │
│   User speaks ──► STT streams transcript    │
│                      │                      │
│              VAD detects silence             │
│                      │                      │
│              LLM generates reply            │
│                      │                      │
│              TTS streams audio ──► plays    │
│                      │                      │
│         User speaks again (interrupt)       │
│                      │                      │
│         TTS stops ──► back to listening     │
└─────────────────────────────────────────────┘
```

### States

| State | Description | UI Behavior |
|-------|-------------|-------------|
| **Idle** | Session not started. Hero portrait visible. | Tap mic to enter conversation |
| **Listening** | Mic is hot. STT is streaming. | Waveform animation, live transcript appears |
| **Processing** | User finished speaking, LLM is thinking. | Brief thinking indicator |
| **Speaking** | TTS is playing ARIA's reply. | Reply text streams in, portrait animates |
| **Interrupted** | User spoke during ARIA's reply. | TTS stops immediately, state → Listening |

### State Transitions

```
Idle ──(tap mic)──► Listening
Listening ──(VAD: silence detected)──► Processing
Processing ──(LLM reply ready)──► Speaking
Speaking ──(TTS finished)──► Listening       // continues conversation
Speaking ──(user speaks)──► Interrupted ──► Listening  // user cuts in
Listening ──(long silence / tap mic)──► Idle  // session ends
```

**Key difference from current design:** After ARIA finishes speaking, the system returns to **Listening**, not Idle. The conversation is continuous until the user explicitly exits or a silence timeout triggers.

## Architecture Layers

### 1. Audio Pipeline

```
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│  Microphone  │───►│  VAD Engine  │───►│  STT Engine  │
│  (AVAudio)   │    │ (WebRTC VAD) │    │  (Whisper /  │
│              │    │              │    │   Speech fw) │
└──────────────┘    └──────────────┘    └──────────────┘
                           │
                    detects speech /
                    silence events
                           │
                    ┌──────▼──────┐    ┌──────────────┐
                    │ Conversation │───►│  TTS Engine  │
                    │  Controller  │    │ (ElevenLabs /│
                    │              │◄───│  AVSpeech)   │
                    └──────────────┘    └──────────────┘
                           │
                    ┌──────▼──────┐
                    │  LLM Client │
                    │ (Claude API)│
                    └─────────────┘
```

#### Microphone Manager
- Manages `AVAudioEngine` session
- Provides raw audio buffer to both VAD and STT
- Handles audio route changes (AirPods, speaker)
- Manages interrupt from system (phone call, Siri)

#### VAD (Voice Activity Detection)
- Detects when user **starts** speaking → triggers STT, interrupts TTS if playing
- Detects when user **stops** speaking → after configurable silence threshold (e.g., 1.2s), signals "end of utterance"
- Options: WebRTC VAD, or energy-based detection with `AVAudioPCMBuffer`

#### STT (Speech-to-Text)
- Streams partial transcripts in real-time as user speaks
- Final transcript delivered on utterance end
- Primary: Apple `Speech` framework (on-device, zero latency)
- Fallback: OpenAI Whisper API (better accuracy for mixed language)

#### TTS (Text-to-Speech)
- Streams audio playback as text is generated
- Must support **immediate cancellation** (for interrupts)
- Primary: ElevenLabs streaming API (natural voice, emotional range)
- Fallback: `AVSpeechSynthesizer` (offline, lower quality)

### 2. Conversation Controller

The central coordinator. Replaces the current `advanceConversation()` linear flow.

```swift
@MainActor
final class ConversationController: ObservableObject {
    enum State {
        case idle
        case listening(partialTranscript: String)
        case processing
        case speaking(streamedReply: String)
        case interrupted
    }

    @Published private(set) var state: State = .idle

    // Called by VAD when user starts speaking
    func onSpeechStart() {
        if case .speaking = state {
            tts.stop()          // interrupt ARIA
        }
        state = .listening(partialTranscript: "")
        stt.startStreaming()
    }

    // Called by VAD when silence detected after speech
    func onSpeechEnd(finalTranscript: String) {
        state = .processing
        Task {
            let reply = try await llm.complete(
                transcript: finalTranscript,
                history: chatHistory,
                corrections: /* ... */
            )
            state = .speaking(streamedReply: "")
            tts.speak(reply) { partial in
                self.state = .speaking(streamedReply: partial)
            }
        }
    }

    // Called when TTS finishes naturally
    func onSpeechPlaybackComplete() {
        // Freeze turn into history
        commitTurn()
        // Return to listening — conversation continues
        state = .listening(partialTranscript: "")
    }
}
```

### 3. LLM Integration

ARIA's intelligence layer. Responsible for:

- **Conversational reply** — natural, warm, context-aware
- **Grammar corrections** — detect errors in user's English
- **Vocabulary highlights** — surface useful new words
- **Memory extraction** — identify facts worth remembering

```
System Prompt
├── Persona: ARIA's personality and behavior rules
├── Context: user's memory facts, recent corrections, vocabulary level
├── Task: reply naturally, correct gently, teach implicitly
└── Format: structured JSON (reply + corrections + vocabulary + memories)
```

**Streaming:** LLM response should stream so TTS can begin playback before the full reply is generated. This requires parsing partial JSON or using a two-pass approach (stream plain text for TTS, then parse structured data).

### 4. Interrupt Handling

The most critical UX detail. When the user speaks while ARIA is talking:

```
1. VAD detects voice activity
2. TTS.stop() — audio cuts immediately (< 50ms)
3. STT begins capturing user's new utterance
4. The interrupted ARIA reply is truncated in chat history
   (shows what was actually spoken, not the full planned reply)
5. State → Listening
```

**Why this matters:** Interruption is how real conversations work. Without it, the experience feels like talking to a voicemail system.

## UI Implications

### Chat Message Display

Current `allChatMessages` model stays, but messages gain new metadata:

```swift
struct RenderableMessage {
    // ... existing fields ...
    var isInterrupted: Bool      // was this reply cut short?
    var spokenUpTo: String?      // if interrupted, what was actually said
}
```

Interrupted messages show the spoken portion normally, with the unspoken remainder dimmed or hidden.

### Live Indicators

| State | Visual |
|-------|--------|
| Listening | Waveform animation in portrait area. Live transcript appears in chat. |
| Processing | Portrait pulses subtly. "..." indicator. |
| Speaking | Portrait animates. Reply text streams word-by-word. Audio plays. |
| Interrupted | Brief flash/ripple on portrait. Smooth transition back to listening. |

### Header Pill (Current)

No changes needed. The floating glass pill with avatar + "ARIA" + status dot works for all states. The status dot color can reflect state:

- **Green** — Listening (connected, mic hot)
- **Purple** — Processing
- **Blue** — Speaking
- **Gray** — Idle

## Data Flow: Single Turn Lifecycle

```
┌─ User speaks ─────────────────────────────────────────┐
│                                                       │
│  1. VAD: speech_start                                 │
│  2. STT streams: "I went to..." → "I went to gym..." │
│  3. UI: live transcript bubble grows                  │
│  4. VAD: silence (1.2s)                               │
│  5. STT: final transcript "I went to gym today"       │
│                                                       │
├─ ARIA processes ──────────────────────────────────────┤
│                                                       │
│  6. LLM request (streaming)                           │
│  7. Parse corrections: "went to gym" → "went to the   │
│     gym"                                              │
│  8. TTS begins playing partial reply                  │
│  9. UI: reply streams in, corrections shown in user   │
│     bubble                                            │
│                                                       │
├─ Turn settles ────────────────────────────────────────┤
│                                                       │
│  10. TTS finishes (or user interrupts)                │
│  11. Turn committed to chatHistory                    │
│  12. State → Listening (conversation continues)       │
│                                                       │
└───────────────────────────────────────────────────────┘
```

## Migration Path from Current Mock

| Component | Current (Mock) | Target (Real) |
|-----------|---------------|---------------|
| Input | `triggerPrimaryAction()` button tap | VAD + STT continuous |
| Transcript | Hardcoded strings, char-by-char reveal | Real STT streaming |
| Intelligence | `MockConversationService` with 5 seeded turns | Claude API with structured output |
| Voice | None (text only) | ElevenLabs / AVSpeech TTS |
| Flow | Linear: listen→think→speak→done | Circular: listen→think→speak→listen |
| Interrupt | Not possible | VAD-triggered TTS cancellation |
| Session | One turn per tap | Continuous until exit |

### Phase 1: Audio Foundation
- [ ] `MicrophoneManager` — AVAudioEngine setup, buffer routing
- [ ] `VADEngine` — voice activity detection (start/end events)
- [ ] `STTEngine` — Apple Speech framework, streaming partial results
- [ ] `ConversationController` — state machine replacing `advanceConversation()`

### Phase 2: LLM Integration
- [ ] Claude API client with streaming
- [ ] System prompt engineering (persona + correction + memory)
- [ ] Structured response parsing (reply + corrections + vocabulary + memories)
- [ ] Conversation history context window management

### Phase 3: Voice Output
- [ ] `TTSEngine` protocol + ElevenLabs implementation
- [ ] Streaming playback (begin speaking before full response)
- [ ] Interrupt support (< 50ms stop latency)
- [ ] Fallback to AVSpeechSynthesizer

### Phase 4: Polish
- [ ] Interrupt UX (truncated messages, smooth transitions)
- [ ] Audio ducking (lower ARIA's volume when user starts speaking)
- [ ] Error recovery (network loss mid-conversation, STT failures)
- [ ] Session timeout (return to idle after extended silence)
- [ ] Mixed language handling (Chinese + English in same utterance)
