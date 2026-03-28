# Features Research: MQL5 Trend-Following Expert Advisor

### Core Logic (Table Stakes)

- Canonical Supertrend formula: `Upper Band = (High+Low)/2 + (Multiplier * ATR)`, `Lower Band = (High+Low)/2 - (Multiplier * ATR)`
- Band latching: Upper band only moves down, Lower band only moves up until a trend flip
- Wilder's Smoothing (RMA) for ATR calculation to match TradingView precisely
- Signal generation on bar completion (Bar[1]) to prevent repaint/look-ahead bias
- Complexity: Low | Dependencies: ATR calculation

### Trade Execution

- **Market order execution** — instant entry with SL/TP on order
- **Magic Number identification** — isolate EA's orders from manual trades
- **Slippage control** — configurable maximum deviation
- **Error handling & retry** — handle off-quotes, requotes, server errors
- Complexity: Medium | Dependencies: CTrade class

### Risk Management

- **Stop Loss on every trade** — mandatory risk boundary
- **Position sizing** — fixed lot or risk-based calculation
- **Maximum drawdown protection** — kill switch on catastrophic loss
- **Daily loss limit** — prevent revenge trading / spiral losses
- Complexity: Medium | Dependencies: Account info, symbol specs

### Broker Compatibility

- **Dynamic point/digit detection** — no hardcoded pip values
- **Lot step normalization** — respect broker minimum/step/maximum
- **Fill mode detection** — FOK vs IOC vs Return handling
- Complexity: Low | Dependencies: CSymbolInfo

## Differentiators (competitive advantage)

### Advanced Trade Management

- **Trailing stop (multiple modes)** — ATR, fixed, indicator-based
- **Break even mechanism** — lock in entry after profit threshold
- **Reverse on opposite signal** — close + flip for maximum trend capture
- Complexity: Medium | Dependencies: Position modification

### Multi-Filter Confluence

- **Higher timeframe filter** — align with macro trend
- **EMA trend filter** — additional directional confirmation
- **RSI overbought/oversold filter** — avoid exhaustion entries
- **ATR volatility filter** — skip flat/ranging markets
- **Spread filter** — avoid high-cost entries during news
- Complexity: Medium | Dependencies: Multiple indicator handles

### Session Management

- **Predefined session windows** — London, NY, Tokyo, Sydney
- **Custom time windows** — arbitrary hour:minute range
- **Day-of-week filter** — skip specific weekdays
- Complexity: Low | Dependencies: TimeCurrent(), time struct

### Visual & Alerts

- **On-chart dashboard** — real-time status panel
- **Signal arrows** — visual trade entry markers
- **Multi-channel alerts** — chart popup, push, email, sound
- Complexity: Medium | Dependencies: ObjectCreate API

### Pending Order Mode

- **Stop order placement** — entry at band level with offset
- **Order expiry logic** — cancel after N candles
- Complexity: Medium | Dependencies: Pending order API

## Anti-Features (deliberately NOT building)

| Milestone | Status |
| :--- | :--- |
| **Phase 1: Core Engine** | COMPLETE |
| **Phase 2: Risk Mgmt** | COMPLETE |
| **Phase 3: Execution** | COMPLETE |
| **Phase 4: Filters** | COMPLETE |
| **Phase 5: Visuals** | COMPLETE |
| **Phase 6: Assembly** | COMPLETE |

| Feature | Why NOT |
| :--- | :--- |
| Martingale / grid scaling | Catastrophic risk; contradicts single-position risk model |
| Multi-currency portfolio mode | Each symbol should have its own EA instance with own magic number |
| Neural network / ML signals | Scope creep; indicator-based only for v1 |
| Social / copy trading | Out of scope; standalone EA |
| Web dashboard / remote control | Would require DLL or external server |
| Custom .ex5 indicator file | All logic inline for single-file deployment simplicity |
| Hedge mode multi-position | Default MaxOpenPositions=1; simple trend-following |

## Feature Dependencies

```
Signal Engine ──► Trade Execution ──► Risk Management
     │                    │                   │
     ▼                    ▼                   ▼
Signal Filters     Pending Orders       Trailing Stop
     │                                  Break Even
     ▼                                       │
Session Filter                               ▼
     │                                  Kill Switches
     ▼
Dashboard & Alerts (reads from all above)
```

---
*Researched: 2026-03-28*
