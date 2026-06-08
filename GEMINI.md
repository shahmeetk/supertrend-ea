<!-- GSD:project-start source:PROJECT.md -->
## Project

**SupertrendEA_MT5**

A production-grade MetaTrader 5 Expert Advisor (EA) based on the Supertrend indicator, customized for **Karuna Bullion**. Built in pure MQL5 with zero DLL dependencies for full compatibility on macOS via Wine.

**Core Value:** The EA must accurately detect Supertrend trend direction and execute trades using a fixed-difference laddering strategy, supporting both single trade and basket close modes, and applying entry/exit offsets, with timeframe and symbol compliance validations.

### Constraints

- **Language**: Pure MQL5 — zero DLL dependencies, zero external libraries
- **Mac Compatibility**: No DLL imports (#import), no ShellExecute(), no Windows API calls
- **File I/O**: Only within MQL5/Files/ directory (Wine sandbox restriction)
- **Performance**: OnTick() < 5ms on M1 MacBook Pro
- **Code Quality**: Max 80 lines per function, all functions documented, no magic numbers
- **Backtesting**: No look-ahead bias; bar[1] for confirmed, bar[0] for current
- **Versioning**: v1.0.0 initial release
<!-- GSD:project-end -->

<!-- GSD:stack-start source:research/STACK.md -->
## Technology Stack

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

## Key Technical Decisions
### ATR Calculation
- **Use `iATR()` built-in** — returns Wilder's SMMA/RMA by default in MT5
- MT5's iATR already uses Wilder's smoothing (not SMA), matching TradingView
- Handle created in OnInit(), values read via CopyBuffer() in OnTick()
### Indicator Handle Strategy
- Create ATR indicator handle in `OnInit()`, release in `OnDeinit()`
- Cache values between ticks — only recalculate on new bar
### Trade Execution
- **CTrade class** over raw OrderSend() — provides automatic error handling
- Set Magic Number, slippage, and fill type once in OnInit()
- Retry logic: 3 attempts with 500ms Sleep() between retries
### Object-Oriented Architecture
- Modular .mqh files with one class per file
- Main .mq5 file acts as orchestrator only
- Private members for state, public methods for interface

## What NOT to Use
| Anti-Pattern | Why Avoid |
|-------------|-----------|
| DLL imports (`#import "*.dll"`) | Wine on Mac cannot reliably load Windows DLLs |
| `ShellExecute()` / Windows API | Not available in Wine environment |
| Direct `OrderSend()` | CTrade class handles fill mode, error codes automatically |
| Global variables for state | Use class members — globals cause namespace pollution |
| `Sleep()` in OnTick() | Blocks tick processing; use timer-based retry instead (only used in trade retry loop) |
| File writes outside MQL5/Files/ | Wine sandbox restricts file access |
<!-- GSD:stack-end -->

<!-- GSD:conventions-start source:CONVENTIONS.md -->
## Conventions

Conventions not yet established. Will populate as patterns emerge during development.
<!-- GSD:conventions-end -->

<!-- GSD:architecture-start source:ARCHITECTURE.md -->
## Architecture

The EA is designed around a thin orchestrator (`SupertrendEA.mq5`) and modular business objects:
- `Logger.mqh`: Unified operational and debug logging.
- `SupertrendCore.mqh`: Computes Wilder SMMA ATR, Supertrend band price levels, and trend signal flips.
- `RiskManager.mqh`: Computes lot size based on account metrics, tracks daily loss/drawdown, and calculates point SL/TP.
- `TradeExecutor.mqh`: Executes entries (with offset using stop orders), trails individual stop losses, and monitors average basket profits/losses.
- `Dashboard.mqh`: Renders on-chart UI overlay panel showing real-time metrics and validation compliance.
<!-- GSD:architecture-end -->

<!-- GSD:workflow-start source:GSD defaults -->
## GSD Workflow Enforcement

Before using Edit, Write, or other file-changing tools, start work through a GSD command so planning artifacts and execution context stay in sync.

Use these entry points:
- `/gsd-quick` for small fixes, doc updates, and ad-hoc tasks
- `/gsd-debug` for investigation and bug fixing
- `/gsd-execute-phase` for planned phase work

Do not make direct repo edits outside a GSD workflow unless the user explicitly asks to bypass it.
<!-- GSD:workflow-end -->

<!-- GSD:profile-start -->
## Developer Profile

> Profile not yet configured. Run `/gsd-profile-user` to generate your developer profile.
> This section is managed by `generate-claude-profile` -- do not edit manually.
<!-- GSD:profile-end -->
