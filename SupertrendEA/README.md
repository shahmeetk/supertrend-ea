# Karuna Bullion Supertrend EA — MT5 v2.0.0

A highly optimized, minimalist MetaTrader 5 Expert Advisor based on the canonical TradingView Supertrend indicator, customized for **Karuna Bullion**. Built in pure MQL5 with zero DLL dependencies for full compatibility on macOS via Wine.

---

## Key Features

| Category | Details |
| --- | --- |
| **Minimalist Core** | Stripped of all unnecessary features to focus strictly on pure strategy execution. |
| **Signal Engine** | Stateful Supertrend engine matching TradingView. Computes from history start to current tick. |
| **Touch & Return Laddering** | Multiple entries are taken when price pulls back to the Supertrend line and closes in the trend direction. |
| **Strict Single Entry per Candle** | No duplicate entries on the same candle, regardless of multiple touches. |
| **Candle Close Validation** | Configurable strict evaluation on H1 candle close to avoid repainting or mid-candle noise. |
| **Trend Reversal Exits** | All positions automatically close precisely when the Supertrend line flips color. |

---

## File Structure

```text
SupertrendEA/
├── SupertrendEA.mq5           # Main Expert Advisor (orchestrator & minimal logic)
├── includes/
│   ├── SupertrendCore.mqh     # Stateful Supertrend mathematics engine
│   └── TradeExecutor.mqh      # Execution module (OrderSend error handling)
├── tests/
│   └── test_supertrend.mq5    # Unit tests for SupertrendCore matching
├── README.md                  # This file
└── interpretation.md          # Touch & Return logic breakdown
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
- `TradingTimeframe` (Default: `PERIOD_H1`): Enforced timeframe.
- `AtrPeriod` (Default: 10): Lookback for Average True Range.
- `AtrMultiplier` (Default: 4.0): Distance of Supertrend band from median price.
- `SourceType` (Default: `SOURCE_OHLC4`): Median price calculation source.
- `OnCandleClose` (Default: `true`): Wait for candle close to calculate signal and confirm touch-and-return logic.

### Risk Management
- `FixedLot` (Default: `0.01`): Static volume for each ladder entry.
- `MagicNumber` (Default: `123456`): Identifier for EA's trades.
- `Slippage` (Default: `10`): Acceptable slippage points.
