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
| Session Filter | Unwanted by user; focus on 24/5 strategy with trend confluence |

## Feature Dependencies

```
Signal Engine ──► Trade Execution ──► Risk Management
     │                    │                   │
     ▼                    ▼                   ▼
Signal Filters     Pending Orders       Trailing Stop
                                        Break Even
                                             │
                                             ▼
                                       Kill Switches
     │
Dashboard & Alerts (reads from all above)
```

## Parameter Rationales & Use Cases

### 1. Supertrend Core
- **AtrPeriod (10)**: **Lookback sensitivity.** Controls the smoothing of the Supertrend line. 10 is the canonical default for XAUUSD and major FX. Use 14 for smoother, slower signals; use 7 for faster, scalping entries.
- **AtrMultiplier (3.0)**: **Volatility gate.** Determines how far the stop level is from price. 3.0 is a balanced default. Use 4.0 for higher timeframe trends (H1/H4) to avoid "noise" stops; use 2.0 for tighter M1/M5 scalp management.

### 2. Risk & Money Management
- **RiskPercent (1.0)**: **Capital preservation.** Instead of static lots, this calculates size based on your Stop Loss distance. If SL is hit, you lose exactly 1% of your balance. **Essential for professional risk control.**
- **MaxDailyLossPct (3.0)**: **The "Circuit Breaker".** If your daily losses hit 3%, the EA stops all trading for the day. This prevents a "bad day" from becoming a "blown account."

### 3. Execution & Logic
- **OnCandleClose (true)**: **Signal confirmation.** When true, the EA only acts once a candle fully closes. This prevents "repainting" where a signal appears and disappears within a single candle. **Highly recommended for production.**
- **ReverseOnSignal (true)**: **Continuous trend capture.** Automatically closes a Buy and immediately opens a Sell when the trend flips. Keeps you always in the "right" direction of the market.

### 4. Confluence Filters
- **EMAPeriod (200)**: **The "Institutional" Trend.** By only taking Buys above the 200 EMA, you ensure you are always trading with the macro direction. **Greatly increases win-rate during trending markets.**
- **MaxSpreadPoints (50)**: **Execution cost control.** 50 points = 5 pips. If the broker's spread is wider than this (e.g., during news or rollover), the EA will skip the entry. **Critical for preventing high-slippage losses.**

---
*Last Updated: 2026-03-28 — Production Final*

