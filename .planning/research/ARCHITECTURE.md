# Architecture Research: MQL5 EA Modular Design

## Component Architecture

```
```text
┌─────────────────────────────────────────────────────────┐
│                   SupertrendEA.mq5                       │
│              (Orchestrator / Event Handler)               │
│  OnInit() → OnTick() → OnDeinit() → OnTimer()           │
├─────────────────────────────────────────────────────────┤
│                                                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │ Supertrend   │  │ Signal       │  │ Session      │  │
│  │ Core.mqh     │  │ Filter.mqh   │  │ Filter.mqh   │  │
│  │              │  │              │  │              │  │
│  │ • ATR calc   │  │ • EMA check  │  │ • Session    │  │
│  │ • Band logic │  │ • RSI check  │  │   windows    │  │
│  │ • Trend dir  │  │ • ATR vol    │  │ • Custom TW  │  │
│  │ • Signal gen │  │ • Spread     │  │ • Day filter │  │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  │
│         │                 │                  │           │
│         ▼                 ▼                  ▼           │
│  ┌──────────────────────────────────────────────────┐   │
│  │              Trade Decision Gate                  │   │
│  │  Signal + Filters + Session → GO/NO-GO            │   │
│  └──────────────────────┬───────────────────────────┘   │
│                         │                                │
│                         ▼                                │
│  ┌──────────────┐  ┌──────────────┐                     │
│  │ Risk         │  │ Trade        │                     │
│  │ Manager.mqh  │  │ Executor.mqh │                     │
│  │              │  │              │                     │
│  │ • Lot calc   │  │ • OrderSend  │                     │
│  │ • Kill SW    │  │ • Retry      │                     │
│  │ • DD track   │  │ • Modify SL  │                     │
│  │ • Daily loss │  │ • Close pos  │                     │
│  │ • Position   │  │ • Pending    │                     │
│  │   cap check  │  │   orders     │                     │
│  └──────────────┘  └──────────────┘                     │
│                                                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │ Dashboard    │  │ Alert        │  │ Logger       │  │
│  │ .mqh         │  │ Manager.mqh  │  │ .mqh         │  │
│  │              │  │              │  │              │  │
│  │ • Panel draw │  │ • Push notif │  │ • Structured │  │
│  │ • Status     │  │ • Email      │  │   logging    │  │
│  │ • P&L        │  │ • Sound      │  │ • Levels     │  │
│  │ • Arrows     │  │ • Chart pop  │  │ • Format     │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
│                                                          │
└─────────────────────────────────────────────────────────┘
```

## High-Level Vision

```mermaid
graph TD
    A[SupertrendCore] --> B[RiskManager]
    B --> C[TradeExecutor]
    C --> D[SupertrendEA.mq5]
    E[Filters] --> D
    F[Alerts] --> D
    G[Dashboard] --> D
```

## Data Flow

### OnInit() Flow

```text
1. Logger.Init(LogLevel)
2. SupertrendCore.Init(AtrPeriod, AtrMultiplier, SourceType)
   → Creates iATR() handle
   → Creates HTF handles if UseHTFFilter
3. SignalFilter.Init(EMA/RSI handles)
4. SessionFilter.Init(session params)
5. RiskManager.Init(account info, risk params)
6. TradeExecutor.Init(MagicNumber, slippage, CTrade)
7. Dashboard.Init(corner, colors)
8. AlertManager.Init(alert flags)
```

### OnTick() Flow (Critical Path — must be < 5ms)

```text
1. Logger: Log tick entry (DEBUG only)
2. RiskManager.CheckKillSwitches()
   → If daily loss hit → close all, suspend, return
   → If drawdown hit → permanent stop, return
3. IF OnCandleClose AND NOT isNewBar → skip signal check
4. SupertrendCore.Calculate()
   → CopyBuffer ATR values
   → Compute bands and trend direction
5. signal = SupertrendCore.GetSignal()
6. IF signal != NONE:
   a. SessionFilter.IsTradingAllowed() → filter
   b. SignalFilter.PassesAllFilters() → filter
   c. RiskManager.CanOpenTrade() → position cap, daily cap
   d. IF all pass:
      - lot = RiskManager.CalculateLot(SL distance)
      - TradeExecutor.OpenTrade(signal, lot, SL, TP)
      - AlertManager.SendSignalAlert()
7. TradeExecutor.ManageOpenPositions()
   → Trailing stop updates
   → Break even checks
   → Pending order expiry
8. Dashboard.Update()
```

### OnDeinit() Flow

```text
1. Dashboard.Cleanup() → Delete chart objects
2. Release all indicator handles
3. Logger.Info("EA deinitialized")
```

## File Structure

```text
SupertrendEA/
├── SupertrendEA.mq5           # Main orchestrator (100-150 lines)
├── includes/
│   ├── SupertrendCore.mqh     # ~300 lines — indicator math
│   ├── RiskManager.mqh        # ~250 lines — sizing + kill switches
│   ├── TradeExecutor.mqh      # ~300 lines — order ops + trailing
│   ├── SessionFilter.mqh      # ~150 lines — time gates
│   ├── SignalFilter.mqh       # ~200 lines — EMA/RSI/ATR/spread
│   ├── Dashboard.mqh          # ~250 lines — chart panel
│   ├── AlertManager.mqh       # ~100 lines — notification dispatch
│   └── Logger.mqh             # ~80 lines — structured logging
├── tests/
│   ├── test_supertrend.mq5    # Unit: indicator accuracy
│   ├── test_lot_calc.mq5      # Unit: lot sizing
│   └── test_risk_limits.mq5   # Unit: kill switch logic
└── README.md                  # Setup guide + parameter reference
```

## Class Interfaces (Key Methods)

### CSupertrendCore

```cpp
public:
  bool Init(int atrPeriod, double atrMult, ENUM_SOURCE_TYPE source)
  void Calculate()           // Update all buffers
  int  GetSignal()           // SIGNAL_BUY / SIGNAL_SELL / SIGNAL_NONE
  double GetBandValue()      // Current active band
  double GetATRValue()       // Current ATR
  int  GetTrend()            // TREND_BULLISH / TREND_BEARISH
  void Deinit()              // Release handles
```

### CRiskManager

### Risk Management Logic

```cpp
double CalculateLot(double slPips);
bool CheckKillSwitches();
void ResetDailyLimits();
```

```cpp
public:
  bool Init(...)
  double CalculateLot(double slDistance)
  bool CanOpenTrade()        // Checks all caps
  bool CheckKillSwitches()   // Returns true if trading suspended
  void UpdateDrawdown()
  void ResetDailyCounters()
  double GetDailyLossPercent()
  double GetDrawdownPercent()
```

### CTradeExecutor

### Core Engine Functions

```cpp
bool Calculate(const int rates_total, const int prev_calculated, const double &high[], const double &low[], const double &close[]);
void GetSignal(SIGNAL_TYPE &signal, TREND_TYPE &trend);
```

```cpp
public:
  bool Init(int magic, int slippage)
  bool OpenTrade(int signal, double lot, double sl, double tp)
  bool CloseTrade(ulong ticket)
  void CloseAllPositions()
  void ManageTrailingStop()
  void ManageBreakEven()
  void ManagePendingOrders()
  int  CountOpenPositions()
```

## Suggested Build Order

1. **Logger.mqh** → Foundation for all other modules
2. **SupertrendCore.mqh** → Core signal engine (testable independently)
3. **RiskManager.mqh** → Position sizing and risk checks
4. **TradeExecutor.mqh** → Order execution (depends on RiskManager)
5. **SignalFilter.mqh** → Additional filters (depends on indicators)
6. **SessionFilter.mqh** → Time-based gates (independent)
7. **AlertManager.mqh** → Notifications (independent)
8. **Dashboard.mqh** → Visual display (reads from all)
9. **SupertrendEA.mq5** → Wire everything together
10. **tests/** → Verify each module
11. **README.md** → Documentation

---
*Researched: 2026-03-28*
