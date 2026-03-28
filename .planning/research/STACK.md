# Stack Research: MQL5 Supertrend Expert Advisor

## Language & Platform

| Component | Choice | Version | Confidence | Rationale |
|-----------|--------|---------|------------|-----------|
| Language | MQL5 | Latest (build 3000+) | ★★★★★ | Only option for MT5 native EAs |
| Platform | MetaTrader 5 | Build 4000+ preferred | ★★★★★ | Target platform |
| IDE | MetaEditor 5 | Bundled with MT5 | ★★★★★ | Only official MQL5 IDE |

## Standard Library Dependencies

| Library | Import Path | Purpose | Required |
|---------|-------------|---------|----------|
| CTrade | `<Trade/Trade.mqh>` | Order execution, modification, retry | YES |
| CPositionInfo | `<Trade/PositionInfo.mqh>` | Open position queries | YES |
| COrderInfo | `<Trade/OrderInfo.mqh>` | Pending order management | YES |
| CSymbolInfo | `<Trade/SymbolInfo.mqh>` | Symbol specs (digits, points, lot step) | YES |
| CAccountInfo | `<Trade/AccountInfo.mqh>` | Balance, equity, margin queries | YES |
| CDealInfo | `<Trade/DealInfo.mqh>` | Trade history analysis | OPTIONAL |

## Key Technical Decisions

### ATR Calculation
- **Use `iATR()` built-in** — returns Wilder's SMMA/RMA by default in MT5
- MT5's iATR already uses Wilder's smoothing (not SMA), matching TradingView
- Handle created in OnInit(), values read via CopyBuffer() in OnTick()
- **Confidence**: ★★★★★

### Indicator Handle Strategy
- Create all indicator handles (ATR, EMA, RSI) in `OnInit()`
- Release handles in `OnDeinit()` via `IndicatorRelease()`
- Cache values between ticks — only recalculate on new bar
- Use `CopyBuffer()` with minimal bar count (2-3 bars max)

### Trade Execution
- **CTrade class** over raw OrderSend() — provides automatic error handling
- Set Magic Number, slippage, and fill type once in OnInit()
- Set `trade.SetExpertMagicNumber(MagicNumber)` for position filtering
- Retry logic: 3 attempts with 500ms Sleep() between retries

### Object-Oriented Architecture
- 8 separate .mqh files with one class per file
- Main .mq5 file acts as orchestrator only
- Private members for state, public methods for interface
- Constructor/destructor pattern for init/cleanup

## What NOT to Use

| Anti-Pattern | Why Avoid |
|-------------|-----------|
| DLL imports (`#import "*.dll"`) | Wine on Mac cannot reliably load Windows DLLs |
| `ShellExecute()` / Windows API | Not available in Wine environment |
| `iCustom()` for Supertrend | Requires separate .ex5 file; calculate inline instead |
| Direct `OrderSend()` | CTrade class handles fill mode, error codes automatically |
| Global variables for state | Use class members — globals cause namespace pollution |
| `Sleep()` in OnTick() | Blocks tick processing; use timer-based retry instead |
| File writes outside MQL5/Files/ | Wine sandbox restricts file access |

## Mac-Specific Stack Notes

- MT5 runs under Wine (MetaQuotes' official Mac installer)
- Apple Silicon (M1-M4): Rosetta 2 translates x86 Wine → ARM automatically
- Data folder: `~/Library/Application Support/net.metaquotes.wine.metatrader5/`
- MetaEditor accessible via Tools > MetaQuotes Language Editor
- Compile with F7 in MetaEditor — standard workflow
- Wine stability varies — save chart templates frequently

---
*Researched: 2026-03-28*
