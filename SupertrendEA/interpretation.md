# Karuna Bullion Supertrend EA — Parameter Interpretation & Trading Scenarios

This document explains the parameter configuration, compliance validations, and trading execution behavior for the **Karuna Bullion Supertrend Algorithm**.

---

## 1. Compliance Validations

### Timeframe Validation (`TradingTimeframe`)
- **Configured:** `TradingTimeframe = PERIOD_H1` (1-Hour).
- **Rule:** The EA checks the active chart timeframe during `OnInit`. If it is not `PERIOD_H1`, the EA blocks trading, logs a validation failure, and returns `INIT_FAILED`.
- **Why:** The algorithm's trade evaluations and signal confirmation logic are designed specifically for H1 candles.

### Instrument Basket Validation (`AllowedInstruments`)
- **Configured:** `AllowedInstruments = "XAUUSD,XAGUSD"` (Gold and Silver).
- **Rule:** The current chart symbol `_Symbol` is checked against the configured basket. If it is not in the allowed list, initialization fails.

---

## 2. Multi-Entry Laddering

### Fixed-Difference Laddering (`EntryGapPoints`)
- **Rule:** In a confirmed trend (e.g., BUY trend), after opening the first position, subsequent positions (up to `MaxOpenPositions`) are only opened if the price pulls back by at least `EntryGapPoints`.
- **BUY Scenario:**
  - First BUY entry at `2300.00`.
  - Next BUY entry is considered only if price drops to `2295.00` or lower (`500 points` gap on XAUUSD, where 100 points = $1.00 move).
- **No-Duplicate Guard:**
  - Checks that `iTime(_Symbol, Period(), 0) > GetLastEntryTime()` to prevent opening multiple ladder entries within the same H1 candle.
  - Verifies the pullback distance from the exact open price of the last position, preventing cluster entries.

### Pullback Confirmation
- **Rule:** Once price pulls back past the gap, the EA waits for the H1 candle to close in alignment with the primary trend (a green candle for BUY, or a red candle for SELL) before opening the next ladder position.
- **BUY Confirmation:** `iClose(_Symbol, Period(), 1) > iOpen(_Symbol, Period(), 1)` (previous candle closed bullish).

---

## 3. Offset Setup Feature

### Entry Offset (`EntryOffsetPoints`)
- **BUY Entry:** `Ask + EntryOffsetPoints * Point`. Replaces market entry with a Buy Stop pending order to ensure execution only on upward breakout momentum.
- **SELL Entry:** `Bid - EntryOffsetPoints * Point`. Replaces market entry with a Sell Stop pending order.

### Exit Offset (`ExitOffsetPoints`)
- **BUY exits:** SL and TP are adjusted upward: `BaseExit + ExitOffsetPoints * Point`.
- **SELL exits:** SL and TP are adjusted downward: `BaseExit - ExitOffsetPoints * Point`.

---

## 4. Exit Modes

### Single Close (`CLOSE_SINGLE`)
- Each position is managed separately. It receives its own SL and TP on entry:
  - BUY SL: `EntryPrice - StopLossPoints * Point + ExitOffsetPoints * Point`
  - BUY TP: `EntryPrice + TakeProfitPoints * Point + ExitOffsetPoints * Point`
- Each position can trail its Stop Loss individually or activate break-even.

### Basket Close (`CLOSE_BASKET`)
- All positions in the basket are closed as a group.
- The average entry price of all open positions is calculated.
- The entire basket closes when:
  - **Basket TP points** (plus `ExitOffsetPoints`) is hit:
    - BUY: `Bid >= AvgEntry + (BasketProfitTargetPoints + ExitOffsetPoints) * Point`
    - SELL: `Ask <= AvgEntry - (BasketProfitTargetPoints + ExitOffsetPoints) * Point`
  - **Basket SL points** (minus `ExitOffsetPoints`) is hit:
    - BUY: `Bid <= AvgEntry - (BasketStopLossPoints - ExitOffsetPoints) * Point`
    - SELL: `Ask >= AvgEntry + (BasketStopLossPoints - ExitOffsetPoints) * Point`
  - **Trend Flip:** If the Supertrend flips direction, all open positions are immediately liquidated.
