# SupertrendEA_MT5

## What This Is

A production-grade MetaTrader 5 Expert Advisor (EA) based on the Supertrend indicator, built in pure MQL5 with zero DLL dependencies. It provides automated trend-following trade execution with configurable risk management, multi-filter confluence, session controls, and a real-time chart dashboard. Designed for XAUUSD (Gold), crypto CFDs, and major forex pairs, with full Mac compatibility via the MetaQuotes Wine-based MT5 installer.

## Development Roadmap

### Phase 1: Core Supertrend Engine

## Core Value

```mermaid
graph TD
    EA[SupertrendEA.mq5] --> Core[SupertrendCore.mqh]
```

The EA must accurately detect Supertrend trend flips (matching TradingView's canonical Supertrend output) and execute trades with robust risk management — kill switches, trailing stops, and position sizing — without any DLL dependencies, ensuring crash-free operation on macOS via Wine.

## Requirements

### Validated

<!-- Shipped and confirmed valuable. -->

(None yet — ship to validate)

### Active

<!-- Current scope. Building toward these. -->

## Project Features

### Signal Generation (Table Stakes)

- **Indicator-based entry/exit** — Supertrend crossover detection
- **Candle close confirmation** — prevent false signals on tick noise
- **Anti-duplicate guard** — prevent re-entry in same direction
- Complexity: Low | Dependencies: ATR calculation

**Signal Engine:**

- [ ] Wilder's SMMA/RMA ATR calculation matching TradingView within 0.001% tolerance
- [ ] Configurable source price (OHLC4, HL2, HLC3, CLOSE)
- [ ] Signal on confirmed candle close (default) or tick-by-tick mode
- [ ] Anti-duplicate signal guard — no re-entry in same trend direction
- [ ] Optional Higher Timeframe Supertrend confirmation filter

**Trade Execution:**

- [ ] Market order execution via CTrade with SL/TP on entry, 3× retry logic
- [ ] Optional pending order mode (Buy Stop / Sell Stop)
- [ ] Three lot sizing modes: FIXED, RISK_BALANCE, RISK_EQUITY
- [ ] Dynamic broker compatibility — auto-detect digits/points per symbol

**Risk Management:**

- [ ] Three SL modes: ATR_BASED, FIXED_PIPS, SUPERTREND_LINE
- [ ] Three TP modes: ATR_BASED, FIXED_PIPS, NONE
- [ ] Three trailing stop modes: ATR, FIXED_PIPS, SUPERTREND_LINE with step logic
- [ ] Break even logic with configurable trigger and offset
- [ ] Maximum daily loss kill switch (% of starting balance)
- [ ] Maximum drawdown kill switch (% from peak equity)
- [ ] Daily trade count cap
- [ ] Max concurrent positions cap per MagicNumber

**Signal Filters:**

- [ ] EMA trend filter with chart overlay
- [ ] RSI overbought/oversold filter (reversal prevention)
- [ ] Minimum ATR volatility filter
- [ ] Maximum spread filter at time of OrderSend()

**Session & Time:**

- [ ] Predefined session windows (London, New York, Tokyo, Sydney)
- [ ] Custom time window override
- [ ] Day-of-week filter

**Alerts & Notifications:**

- [ ] Chart popup, push notification, email, sound — independently configurable
- [ ] No duplicate alerts per signal

**Visual Dashboard:**

- [ ] On-chart info panel with trend, P&L, risk status, trade count
- [ ] Buy/sell signal arrows on chart

**Infrastructure:**

- [ ] 60+ configurable input parameters with validation and clamping
- [ ] Structured logging with levels (INFO/WARN/ERROR)
- [ ] OnTick() < 5ms performance target
- [ ] Zero DLL imports — Mac Wine compatible
- [ ] Unit test scripts for indicator, lot calc, and risk limits

### Out of Scope

<!-- Explicit boundaries. Includes reasoning to prevent re-adding. -->

- Live production deployment on Mac — Wine is for dev/demo only; use Windows VPS for live
- Multi-currency portfolio management from single EA instance — each symbol gets its own EA instance
- Machine learning / neural network signal generation — pure indicator-based
- Custom indicator (.ex5) compilation — all logic inline in the EA
- Martingale / grid / averaging down lot strategies — single-position risk management only
- Social/copy trading integration — standalone EA only

## Context

- **Platform**: MetaTrader 5, MQL5 language, minimum build 3000+
- **Canonical indicator reference**: TradingView Supertrend (ATR Period=10, Multiplier=3.0, Source=OHLC4)
- **Target instruments**: XAUUSD, XAGUSD, BTCUSD, ETHUSD, major forex (EURUSD, GBPUSD, USDJPY)
- **Dev OS**: macOS Catalina 10.15.7+ (Intel + Apple Silicon M1–M4) via MetaQuotes Wine installer
- **MT5 data folder on Mac**: `~/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/`
- **Demo broker recommendations**: IC Markets, Pepperstone, or XM (support XAUUSD + crypto CFDs)
- **Supertrend formula**: Wilder's ATR → Basic Bands → Final Bands (latch logic) → Trend direction → Signal on flip
- **Prior work**: User has experience with other MQL5 EAs (grid-scalper, old-scalper from conversation history)

### End of Project Documentation

## Constraints

- **Language**: Pure MQL5 — zero DLL dependencies, zero external libraries
- **Mac Compatibility**: No DLL imports (#import), no ShellExecute(), no Windows API calls
- **File I/O**: Only within MQL5/Files/ directory (Wine sandbox restriction)
- **Performance**: OnTick() < 5ms on M1 MacBook Pro
- **Code Quality**: Max 80 lines per function, all functions documented, no magic numbers
- **Backtesting**: No look-ahead bias; bar[1] for confirmed, bar[0] for current

### Current Status

- **Status**: COMPLETE
- **Version**: v1.0.0
- **Milestone**: M1 (Production Release)

## Key Decisions

| Component | Choice | Version | Confidence | Rationale |
| :--- | :--- | :--- | :--- | :--- |
| Language | MQL5 | Latest (build 3000+) | ★★★★★ | Only option for MT5 native EAs |
| Platform | MetaTrader 5 | Build 4000+ preferred | ★★★★★ | Target platform |
| IDE | MetaEditor 5 | Bundled with MT5 | ★★★★★ | Only official MQL5 IDE |
| Pure MQL5, no DLLs | — | — | — | Mac Wine compatibility |
| OOP class-based architecture | — | — | — | 8 modular .mqh files for testability and maintainability |
| Wilder's SMMA for ATR | — | — | — | Must match TradingView canonical Supertrend output exactly |
| OHLC4 as default source | — | — | — | Matches TradingView default; smooths out single-bar noise |
| Signal on candle close (default) | — | — | — | Prevents tick noise false signals; toggleable for scalping |
| CTrade class for execution | — | — | — | Standard MQL5 trade class with built-in error handling |
| Supertrend trailing stop as default | — | — | — | Most dynamic trailing mode — follows the indicator itself |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition** (via `/gsd-transition`):
1. Requirements invalidated? → Move to Out of Scope with reason
2. Requirements validated? → Move to Validated with phase reference
3. New requirements emerged? → Add to Active
4. Decisions to log? → Add to Key Decisions
5. "What This Is" still accurate? → Update if drifted

**After each milestone** (via `/gsd-complete-milestone`):
1. Full review of all sections
2. Core Value check — still the right priority?
3. Audit Out of Scope — reasons still valid?
4. Update Context with current state

---
*Last updated: 2026-03-28 after initialization*
