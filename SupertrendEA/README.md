# SupertrendEA_MT5 v1.0.0

A production-grade MetaTrader 5 Expert Advisor based on the canonical TradingView Supertrend indicator. Pure MQL5 — zero DLL dependencies — fully compatible with macOS via the MetaQuotes Wine installer.

---

## Features

| Category | Details |
| --- | --- |
| **Signal Engine** | Wilder SMMA ATR, canonical band latch logic, OHLC4/HL2/HLC3/CLOSE source |
| **HTF Filter** | Optional Higher Timeframe Supertrend confirmation |
| **Lot Sizing** | Fixed, Risk-Balance %, Risk-Equity % |
| **Stop Loss** | ATR-based, Fixed Pips, Supertrend Line |
| **Take Profit** | ATR-based, Fixed Pips, None |
| **Trailing Stop** | ATR, Fixed Pips, Supertrend Line — direction-invariant |
| **Break Even** | One-shot trigger with configurable offset |
| **Kill Switches** | Max Daily Loss %, Max Drawdown % (permanent) |
| **Filters** | EMA trend, RSI overbought/oversold, Min ATR volatility, Max Spread |
| **Session Gates** | London, New York, Tokyo, Sydney + Custom window + Day-of-week |
| **Alerts** | Chart popup, push notification, email, sound — per-bar deduplication |
| **Dashboard** | 5-row on-chart panel, configurable corner, signal arrows |
| **Tests** | 3 unit test scripts (accuracy, lot sizing, risk limits) |

---

## File Structure

```
SupertrendEA/
├── SupertrendEA.mq5           # Main EA (orchestrator)
├── includes/
│   ├── Logger.mqh             # Structured logging (INFO/WARN/ERROR)
│   ├── SupertrendCore.mqh     # Supertrend + HTF filter engine
│   ├── RiskManager.mqh        # Lot sizing, SL/TP, kill switches
│   ├── TradeExecutor.mqh      # Order execution, trailing, break even
│   ├── SignalFilter.mqh       # EMA, RSI, ATR, spread filters
│   ├── SessionFilter.mqh      # Time/session/day-of-week gates
│   ├── AlertManager.mqh       # Alert dispatch with deduplication
│   └── Dashboard.mqh          # On-chart panel and signal arrows
└── tests/
    ├── test_supertrend.mq5    # Unit: ATR + band accuracy vs TradingView
    ├── test_lot_calc.mq5      # Unit: lot sizing modes
    └── test_risk_limits.mq5   # Unit: kill switches + SL/TP calc
```

---

## Mac Installation Guide

### Prerequisites
- macOS Catalina 10.15.7 or later (Intel or Apple Silicon M1–M4)
- MetaTrader 5 (download from [metatrader5.com](https://www.metatrader5.com/en/download) — use the official MetaQuotes macOS installer)
- Demo account with a broker that supports XAUUSD, crypto CFDs (IC Markets, Pepperstone, XM recommended)

### Step-by-Step Install

#### 1. Find your MT5 Experts folder

```bash
~/Library/Application Support/net.metaquotes.wine.metatrader5/drive_c/Program Files/MetaTrader 5/MQL5/Experts/
```
*Tip: In MT5, go to File → Open Data Folder → MQL5 → Experts*

**2. Copy EA files**
Place the entire `SupertrendEA/` directory inside the `Experts/` folder:
```
Experts/
└── SupertrendEA/
    ├── SupertrendEA.mq5
    ├── includes/
    └── tests/
```

**3. Build and Test Compilation in MetaEditor**
- In MT5: Tools → MetaQuotes Language Editor (or press F4)
- In MetaEditor Navigator: expand `Experts/SupertrendEA/`
- Double-click `SupertrendEA.mq5` to open it in the editor
- Press **F7** (or click the 'Compile' button) to build the EA into a `.ex5` executable
- Look at the bottom **Errors** panel and verify: `0 errors, 0 warnings`
- *Note on Unit Tests*: Also compile the files under `tests/` and run them to verify accuracy (see **Running Unit Tests** section).

**4. Attach to Chart**
- Open a XAUUSD M15 chart
- From Navigator panel → Expert Advisors → SupertrendEA
- Drag onto chart
- ✅ Enable the smiley face button (Enable Auto Trading)

### Recommended Initial Settings for XAUUSD M15

| Parameter | Recommended Value | Rationale |
|-----------|------------------|-----------|
| AtrPeriod | 10 | TradingView default |
| AtrMultiplier | 3.0 | TradingView default |
| SourceType | OHLC4 | TradingView default |
| OnCandleClose | true | Prevents tick noise |
| LotSizeMode | RISK_BALANCE | Dynamic sizing |
| RiskPercent | 1.0 | Conservative start (1% of equity per trade) |
| MaxLotSize | 0.5 | Safety cap for XAUUSD |
| StopLossMode | ATR_BASED | Dynamic to volatility |
| SLAtrMultiplier | 1.5 | 1.5× ATR below entry price |
| TakeProfitMode | ATR_BASED | Dynamic to volatility |
| TPAtrMultiplier | 2.0 | 1:1.33 RR minimum |
| UseTrailingStop | true | |
| TrailingMode | TRAIL_SUPERTREND | Follow the band |
| UseBreakEven | true | |
| BreakEvenTriggerPips | 30 | ~30 pips for XAUUSD |
| MaxDailyLossPercent | 3.0 | Daily risk budget |
| MaxDrawdownPercent | 10.0 | Hard stop |
| MaxTradesPerDay | 5 | Prevent overtrading |
| MaxOpenPositions | 1 | Single position |
| UseLondonSession | true | |
| UseNewYorkSession | true | |
| MaxSpreadPoints | 50 | 5.0 pips max |
| LogLevel | LOG_ERROR_ONLY | Production config (use ALL for debug/testing) |

*(Note: These are baseline settings. Always forward-test on a demo account before risking live capital.)*

---

## Running Unit Tests

### Test 1: Supertrend Accuracy

```bash
Tests/test_supertrend.mq5  →  Run as Script on XAUUSD M15
```

Compare printed ATR and band values against the live TradingView chart:
- Open TradingView → XAUUSD 15m → Add Supertrend (10, 3.0) indicator
- Compare the printed MQL5 numbers in the MT5 'Experts' journal to TradingView
- **Pass criteria**: Values match exactly (within 0.01% floating-point difference)

### Test 2: Lot Calculation
```
Tests/test_lot_calc.mq5  →  Run as Script on any chart
```
**Pass criteria**: All 5 assertions show PASS

### Test 3: Risk Limits
```
Tests/test_risk_limits.mq5  →  Run as Script on any chart
```
**Pass criteria**: All 8 assertions show PASS

---

## Backtesting Guide

1. Open Strategy Tester: View → Strategy Tester
2. Settings:
   - Expert Advisor: SupertrendEA
   - Symbol: XAUUSD
   - Period: M15
   - Model: **Every tick based on real ticks** (most accurate)
   - Spread: Current (do not fix)
   - Start: 2022-01-01 / End: 2024-12-31
3. Configure inputs as above
4. Click Start
5. Review Results tab:
   - **Profit Factor ≥ 1.2** → Pass
   - **Max Drawdown ≤ 25%** → Pass
   - **Win Rate ≥ 40%** → Pass (trend following)
6. Equity curve should NOT be a straight line (would indicate look-ahead)

### Look-Ahead Bias Check
- If win rate > 80% in backtest for a trend-following system, suspect look-ahead
- Cross-check: OnCandleClose=true uses bar[1] only — confirmed design
- Forward test on demo for 5+ days and compare signal distribution

---

## Performance Notes

- **OnTick() target**: < 5ms on M1 MacBook Pro (14-step pipeline)
- **Indicator handles**: Created once in OnInit(), never in OnTick()
- **Dashboard**: Objects created once, text updated per tick (no memory leak)
- **New bar detection**: Only full recalculation on candle close when OnCandleClose=true
- **Memory**: No dynamic arrays in hot path — all buffers pre-allocated

---

## Mac-Specific Notes

- **No DLL imports** anywhere in the codebase — Wine-safe
- **No ShellExecute()** or Windows API calls
- **File I/O**: Only via MQL5/Files/ if ever needed
- **Apple Silicon**: Rosetta 2 translates x86 Wine → ARM automatically
- **Wine stability**: Save chart templates after configuration changes
- **Multiple demos**: Run each symbol as a separate EA instance with unique Magic Numbers

---

## Input Parameter Reference

### Supertrend Core
| Parameter | Type | Default | Range | Description |
|-----------|------|---------|-------|-------------|
| AtrPeriod | int | 10 | 1–200 | Wilder ATR lookback period |
| AtrMultiplier | double | 3.0 | 0.1–20.0 | Band distance multiplier |
| SourceType | enum | OHLC4 | — | Price for band calculation |
| OnCandleClose | bool | true | — | Signal only on confirmed close |

### HTF Filter
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| UseHTFFilter | bool | false | Require HTF trend agreement |
| HTFTimeframe | enum | H1 | Confirmation timeframe |
| HTFAtrPeriod | int | 10 | HTF ATR period |
| HTFAtrMultiplier | double | 3.0 | HTF ATR multiplier |

### Trade Settings
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| MagicNumber | int | 123456 | Unique EA identifier |
| TradeComment | string | "ST_EA" | Order comment prefix |
| MaxSlippagePoints | int | 30 | Entry slippage tolerance |
| PendingOrderMode | bool | false | Use stop orders instead of market |
| PendingOffsetPoints | int | 50 | Stop order offset from current price |
| PendingExpireCandles | int | 3 | Cancel pending after N bars |
| ReverseOnOppositeSignal | bool | false | Close + flip on opposite signal |

### Lot Sizing
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| LotSizeMode | enum | LOT_FIXED | FIXED / RISK_BALANCE / RISK_EQUITY |
| FixedLot | double | 0.01 | Fixed lot size |
| RiskPercent | double | 1.0 | Risk % per trade (capped at 10%) |
| MaxLotSize | double | 10.0 | Hard upper lot cap |

### Stop Loss / Take Profit
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| StopLossMode | enum | SL_ATR_BASED | ATR_BASED / FIXED_PIPS / SUPERTREND |
| SLAtrMultiplier | double | 1.5 | SL distance in ATR multiples |
| SLFixedPips | int | 50 | Fixed pips SL |
| TakeProfitMode | enum | TP_ATR_BASED | ATR_BASED / FIXED_PIPS / NONE |
| TPAtrMultiplier | double | 2.0 | TP distance in ATR multiples |
| TPFixedPips | int | 100 | Fixed pips TP |

### Trailing Stop
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| UseTrailingStop | bool | true | Enable trailing stop |
| TrailingMode | enum | TRAIL_SUPERTREND | ATR / FIXED_PIPS / SUPERTREND |
| TrailingAtrMultiplier | double | 1.0 | Trail distance in ATR multiples |
| TrailingFixedPips | int | 30 | Fixed pip trail distance |
| TrailingStep | int | 10 | Minimum SL improvement before update |

### Break Even
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| UseBreakEven | bool | true | Enable break-even mechanism |
| BreakEvenTriggerPips | int | 30 | Profit needed to trigger BE |
| BreakEvenOffsetPips | int | 5 | Entry + offset becomes new SL |

### Risk Limits
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| MaxDailyLossPercent | double | 3.0 | Daily loss % kill switch |
| MaxDrawdownPercent | double | 10.0 | Drawdown % permanent kill |
| RequireManualReset | bool | false | Daily kill needs manual restart |
| MaxTradesPerDay | int | 5 | Trade count cap per day |
| MaxOpenPositions | int | 1 | Concurrent position cap |

### Session & Time
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| UseLondonSession | bool | true | 08:00–17:00 UTC |
| UseNewYorkSession | bool | true | 13:00–22:00 UTC |
| UseTokyoSession | bool | false | 00:00–09:00 UTC |
| UseSydneySession | bool | false | 22:00–07:00 UTC |
| UseCustomTimeWindow | bool | false | Custom override |
| CustomStartHour – CustomEndMinute | int | 8:00–20:00 | Custom window |
| TradeMon – TradeFri | bool | all true | Day-of-week control |

### Filters
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| UseEMAFilter | bool | true | Require price > EMA for BUY |
| EMAPeriod | int | 9 | EMA lookback |
| EMASource | enum | EMA_CLOSE | Source price for EMA |
| UseRSIFilter | bool | false | Block overbought/oversold entries |
| RSIPeriod | int | 14 | RSI lookback |
| RSIOverbought | int | 70 | RSI cap for BUY signals |
| RSIOversold | int | 30 | RSI floor for SELL signals |
| MinATRFilter | double | 0.0 | Minimum ATR (0=off) |
| MaxSpreadPoints | int | 50 | Maximum spread at entry |

### Alerts
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| AlertOnSignal | bool | true | Chart popup |
| PushNotification | bool | true | MetaTrader mobile app |
| EmailAlert | bool | false | Requires MT5 email config |
| SoundAlert | bool | true | Plays alert.wav |
| AlertOnKillSwitch | bool | true | Alert on kill switch fire |

### Visuals
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| ShowDashboard | bool | true | On-chart info panel |
| DashboardCorner | enum | TOP_RIGHT | Panel position |
| ShowArrows | bool | true | Entry arrows on chart |
| BullishColor / BearishColor | color | Lime/Red | Trend line colors |
| ArrowBuyColor / ArrowSellColor | color | DodgerBlue/OrangeRed | Arrow colors |

### Logging
| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| LogLevel | enum | ERROR_ONLY | NONE / ERROR_ONLY / ALL |

---

## Changelog

### v1.0.0 — 2026-03-28
- Initial release
- Pure MQL5, 8-module OOP architecture
- TradingView-canonical Supertrend formula (Wilder SMMA)
- Complete risk management suite
- Mac Wine compatible

---

## License

MIT — Free for personal and commercial use. No warranty. Trade at your own risk.
