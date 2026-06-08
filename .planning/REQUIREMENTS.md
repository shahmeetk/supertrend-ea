# Requirements: Karuna Bullion Supertrend EA

**Defined:** 2026-06-08
**Core Value:** Restructure the Supertrend EA to comply with Karuna Bullion's specifications, including timeframe/instrument validation, fixed-difference laddering, basket/single exits, and entry/exit offsets, while removing unused legacy indicators and filters.

## Requirements

### Validations & Compliance
- **VAL-01**: Timeframe Validation — The EA must check if chart period matches `TradingTimeframe` (default: H1/1-Hour). If not, fail initialization.
- **VAL-02**: Instrument Validation — The EA must check if chart symbol matches configured basket `AllowedInstruments`. If not, fail initialization.
- **VAL-03**: Trend State Validation — Entries are only allowed when aligned with the confirmed Supertrend trend direction.

### Fixed-Difference Laddering
- **LAD-01**: The EA opens the first position immediately on trend flip (or if no position is open in a confirmed trend).
- **LAD-02**: Subsequent ladder positions (up to `MaxOpenPositions`) are only allowed if price pulls back from the last entry price by at least `EntryGapPoints`.
- **LAD-03**: Pullbacks must be confirmed by the previous H1 bar closing in the trend direction (green for BUY, red for SELL) before triggering a new entry.
- **LAD-04**: No-Duplicate Guard — The EA must restrict laddering to at most 1 entry per H1 bar to prevent repeated/double trades on the same candle.

### Offset Setup
- **OFF-01**: Entry Offset — When using pending entry orders, the offset `EntryOffsetPoints` is added to Buy Stop price and subtracted from Sell Stop price.
- **OFF-02**: Exit Offset — When setting Stop Loss or Take Profit, the offset `ExitOffsetPoints` is added to Buy exits and subtracted from Sell exits.

### Exit Modes
- **EXT-01**: Single Close Mode (`CLOSE_SINGLE`) — Each trade is managed independently with its own SL/TP and optional trailing stop or break-even.
- **EXT-02**: Basket Close Mode (`CLOSE_BASKET`) — Positions are closed as a basket when average profit/loss in points or USD exceeds configured thresholds, adjusted by exit offsets.
- **EXT-03**: Reversal Exit — An opposite trend flip signal immediately liquidates all active positions and deletes pending orders.

### Risk Controls & Dashboard
- **RISK-01**: Daily Loss Kill Switch — Liquidates all positions if daily realized + floating loss exceeds `MaxDailyLossPct`.
- **RISK-02**: Drawdown Kill Switch — Liquidates all positions if absolute drawdown from peak equity exceeds `MaxDrawdownPct`.
- **VIS-01**: Premium chart dashboard displays validations (timeframe and symbol), current trend, positions count, basket P&L, and next calculated ladder level.
- **VIS-02**: Draw arrows and tags on chart for entry signals.
