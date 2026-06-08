# SupertrendEA_MT5 (Karuna Bullion Specification)

## What This Is

A production-grade MetaTrader 5 Expert Advisor (EA) based on the Supertrend indicator, customized for **Karuna Bullion**. Built in pure MQL5 with zero DLL dependencies for full compatibility on macOS via Wine.

## Core Value

The EA must accurately detect Supertrend trend direction and execute trades using a fixed-difference laddering strategy, supporting both single trade and basket close modes, and applying entry/exit offsets. It incorporates timeframe and symbol compliance validations, and daily loss/drawdown kill switches.

## Project Features

### Compliance Validations
- Timeframe validation (runs only on configured hour timeframe, default: H1)
- Instrument validation (checks symbol against configured allowed basket, default: Gold, Silver, and Dollar pairs)
- Trend validation (entries must align with the current trend direction)

### Fixed-Difference Laddering
- First position opened immediately on trend flip or trend start
- Subsequent positions (up to `MaxOpenPositions`) opened when price pulls back by at least `EntryGapPoints`
- Pullback confirmation required via a green (for BUY) or red (for SELL) H1 candle close
- No-duplicate validation (max 1 entry per H1 bar)

### Offset Setup
- Entry offset (offset added to Buy stops, subtracted from Sell stops)
- Exit offset (offset added to Buy exits, subtracted from Sell exits)

### Exit Modes
- Single Close Mode (individual SL/TP, trailing stop, and break-even)
- Basket Close Mode (basket-wide average profit target and stop loss in points or USD)
- Reversal Exit (opposite trend flip signal immediately closes all positions)

### Risk & UI
- Daily loss kill switch (% of daily start balance)
- Drawdown kill switch (% of peak equity)
- On-chart dashboard displaying validation status, trend, positions, basket P&L, next ladder price level

---
*Last updated: 2026-06-08*
