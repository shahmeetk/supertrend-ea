# Karuna Bullion Supertrend EA — MT5 v1.0.0

A production-grade MetaTrader 5 Expert Advisor based on the canonical TradingView Supertrend indicator, customized for **Karuna Bullion**. Built in pure MQL5 with zero DLL dependencies for full compatibility on macOS via Wine.

---

## Key Features

| Category | Details |
| --- | --- |
| **Signal Engine** | Canonical Supertrend (Wilder SMMA ATR, latch logic, OHLC4/HL2/HLC3/CLOSE source) |
| **Validations** | Timeframe validation (runs only on configured H1 timeframe), symbol validation (restricted to allowed instruments) |
| **Laddering** | Fixed-difference ladder entries on price pullbacks with green/red candle confirmation |
| **No Duplicate Guard**| Prevents double/repeated trades by restricting to 1 entry per bar and enforcing the gap distance |
| **Offsets** | Configurable offsets added to Buy entry/exits and subtracted from Sell entry/exits |
| **Exits** | Single Close (individual SL/TP and trailing stop) or Basket Close (total basket profit/loss in points/USD) |
| **Kill Switches** | Daily Loss % limit and Max Drawdown % (equity peak-based) compliance |
| **Dashboard** | Chart display showing validations, trend direction, open positions, basket P&L, and next ladder level |

---

## File Structure

```text
SupertrendEA/
├── SupertrendEA.mq5           # Main Expert Advisor (orchestrator)
├── includes/
│   ├── Logger.mqh             # Structured logging (INFO/WARN/ERROR)
│   ├── SupertrendCore.mqh     # Supertrend calculations
│   ├── RiskManager.mqh        # Lot sizing, SL/TP calculations, kill switches
│   ├── TradeExecutor.mqh      # Market/pending order execution, trailing, basket exits
│   ├── AlertManager.mqh       # Push, sound, and chart alerts
│   └── Dashboard.mqh          # Info panel, signal arrows, and tags
└── interpretation.md          # Parameter explanation and trading scenarios
```

---

## Mac Installation Guide

1. **Find Experts folder:** In MT5, go to File → Open Data Folder → MQL5 → Experts.
2. **Copy files:** Place the `SupertrendEA/` folder inside the `Experts/` directory.
3. **Compile:** Open `SupertrendEA.mq5` in MetaEditor and press **F7** to compile.
4. **Attach to Chart:** Open a `XAUUSD H1` chart, drag the EA onto it, and make sure Auto Trading is enabled.

---

## Parameter Reference

### Supertrend Strategy
- `AtrPeriod` (Default: 10): Lookback for Average True Range.
- `AtrMultiplier` (Default: 3.0): Distance of Supertrend band from median price.
- `SourceType` (Default: `SOURCE_OHLC4`): Median price calculation source.
- `OnCandleClose` (Default: `true`): Wait for H1 candle close to calculate signal.

### Validations & Compliance
- `TradingTimeframe` (Default: `PERIOD_H1`): Required timeframe. EA blocks execution if attached to another period.
- `AllowedInstruments` (Default: `"XAUUSD,XAGUSD..."`): Comma-separated allowed symbols list.

### Laddering & Multi-Entry
- `AllowMultipleEntries` (Default: `true`): Enable fixed-difference ladder entries in the trend direction.
- `EntryGapPoints` (Default: `500`): Minimum gap (in points) from the last entry to allow the next ladder entry.
- `EntryOffsetPoints` (Default: `50`): Offset added to Buy entries and subtracted from Sell entries.
- `ExitOffsetPoints` (Default: `30`): Offset added to Buy exits and subtracted from Sell exits.
- `CloseMode` (Default: `CLOSE_BASKET`): Choose how positions close (`CLOSE_SINGLE` or `CLOSE_BASKET`).

### Single Close Mode (`CLOSE_SINGLE`)
- `StopLossPoints` (Default: `500`): Individual Stop Loss in points.
- `TakeProfitPoints` (Default: `1000`): Individual Take Profit in points.
- `UseTrailingStop` (Default: `true`): Enable individual trailing stop.
- `TrailingPoints` (Default: `300`): Distance to trail.
- `TrailingStepPoints` (Default: `50`): Minimum step improvement to modify SL.
- `UseBreakEven` (Default: `true`): Move SL to entry + offset.
- `BETriggerPoints` (Default: `300`): Points in profit to trigger BE.
- `BEOffsetPoints` (Default: `30`): Points above/below entry for BE level.

### Basket Close Mode (`CLOSE_BASKET`)
- `BasketProfitTargetPoints` (Default: `300`): Profit target in average points across all positions.
- `BasketProfitTargetUSD` (Default: `100.0`): Profit target in deposit currency.
- `BasketStopLossPoints` (Default: `500`): Stop Loss in average points across all positions.
- `BasketStopLossUSD` (Default: `200.0`): Stop Loss in deposit currency.

### Risk & Money Management
- `LotSizeMode` (Default: `LOT_FIXED`): Fixed lot or percentage of balance/equity.
- `FixedLot` (Default: `0.01`): static volume for fixed size.
- `RiskPercent` (Default: `1.0`): risk percentage for dynamic lot calculation.
- `MaxTradesPerDay` (Default: `10`): Max trades allowed per day.
- `MaxOpenPositions` (Default: `5`): Max positions open simultaneously in the basket.
- `MaxDailyLossPct` (Default: `3.0`): Max daily loss percentage kill switch.
- `MaxDrawdownPct` (Default: `10.0`): Max absolute drawdown percentage kill switch.
