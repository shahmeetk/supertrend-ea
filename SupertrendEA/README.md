# Supertrend Ladder EA - Karuna Bullion

A production-grade MetaTrader 5 Expert Advisor (EA) based on the Supertrend indicator, customized for **Karuna Bullion**. Built in pure MQL5 with zero DLL dependencies for full compatibility on macOS via Wine.

## Overview
The Supertrend Ladder EA is designed to capture sustained market trends while maximizing profitability during pullbacks (retests). It uses a sophisticated "laddering" strategy to add positions when the price retraces to the Supertrend line and bounces back in the direction of the confirmed trend. 

### Core Features
- **Pure MQL5**: Zero external DLL dependencies. Fully compatible with macOS / Wine.
- **Trend Following**: Built-in Wilder's SMMA ATR calculation for precise TradingView-matched Supertrend levels.
- **Retest & Bounce Laddering**: Automatically takes a new trade in the same direction when the price retraces to the Supertrend line and confirms a bounce.
- **Confirmation Options**: Select between waiting for candle close (`On Candle Close`), evaluating immediately at the start of a bar (`Immediate`), or executing instantly mid-candle on any tick (`Mid Candle`).
- **Dynamic Close Comments**: Trades are logged with detailed exit comments mapping back to their entry sequence, including precise execution price and individual PnL (e.g., `close-buy-1@2045.50(PL:+15.20)`).
- **Advanced Dashboard**: Sleek, color-coded dashboard showing real-time metrics (Current Trend, P&L, Ladder Count, Spread, ATR) branded under **Karuna Boolean** / **Supertrend EA** with pixel-perfect dividers that never overflow.

---

## MetaTrader 5 Input Editing Note (Important)
If you find that you cannot edit the **Value** column of numeric inputs (such as `ST ATR Period`, `ST Multiplier`, `Magic Number`, etc.) in the Strategy Tester:
1. Check if **Optimization** is enabled in the **Settings** tab of the Strategy Tester.
2. When **Optimization** is enabled, MT5 disables the **Value** column for all optimizable parameters. You must define/edit your testing values under the **Start**, **Step**, and **Stop** columns instead.
3. If you want to run a single test and edit the values directly in the **Value** column, **disable Optimization** in the Settings tab.

---

## Detailed Parameter Guide

### `[1] Identity & Risk`

#### `StrategyName` (string)
- **Description**: Name prefix used for logs and graphical objects on the chart.
- **Default**: `"ST-Ladder"`
- **Example**: `"Karuna-ST"`

#### `UniqueMagicNumber` (long)
- **Description**: Magic Number assigned to all trades opened by this EA. Used to isolate its orders from other EAs or manual trades.
- **Default**: `456789`
- **Range**: `1` to `99999999`
- **Example**: `888123`

#### `LicenseKey` / `EnableLicence` (string / bool)
- **Description**: License key verification mechanism (optional).
- **Default**: `""` / `false`

#### `MaxDrawdownUSD` (double)
- **Description**: Maximum allowable loss in account currency ($) for the basket before safety actions trigger.
- **Default**: `5000.0`
- **Range**: `100.0` to `100000.0` (depends on account size)
- **Example**: `2500.0` (triggers when the floating loss of the basket reaches -$2500)

#### `CloseAllOnMaxDD` (bool)
- **Description**: If enabled, the EA will automatically close all positions if `MaxDrawdownUSD` is breached.
- **Default**: `false`

#### `MaxSpreadPoints` (int)
- **Description**: Maximum spread in points allowed for opening any trade. Prevents trading during highly volatile news or low liquidity.
- **Default**: `50`
- **Range**: `10` to `500` (10 points = 1 pip on standard currency pairs, 10 points = $0.10 on Gold)
- **Example**: `70` for trading Gold during active sessions.

---

### `[2] Supertrend Config`

#### `ST_Period` (int)
- **Description**: Lookback period for the Average True Range (ATR) calculation used by Supertrend.
- **Default**: `10`
- **Range**: `5` to `50`
- **Example**: `14` (smoother line, fewer false flips) or `10` (more responsive).

#### `ST_Multiplier` (double)
- **Description**: Multiplier applied to the ATR value to calculate band distance.
- **Default**: `3.0`
- **Range**: `1.0` to `10.0` (step of `0.1`)
- **Example**: `2.5` (tighter bands, more frequent entries) or `3.5` (wider bands, safer).

#### `ST_Timeframe` (ENUM_TIMEFRAMES)
- **Description**: Timeframe on which the Supertrend is calculated.
- **Default**: `PERIOD_CURRENT` (uses chart timeframe)

#### `EnableMultiTF` / `HTF_Timeframe` (bool / ENUM_TIMEFRAMES)
- **Description**: Filters entries so they are only taken in the direction of a Higher Timeframe Supertrend.
- **Default**: `false` / `PERIOD_H4`

#### `EntryConf` (ENUM_ENTRY_CONFIRMATION)
- **Description**: Determines when trend change/reversals are confirmed and trades are opened.
- **Options**:
  1. `On Candle Close` (Recommended): Trend flips and trades are confirmed only after the candle closes. Prevents whip-saws on wicks.
  2. `Immediate`: Flips are evaluated at the beginning of the bar using bar 0's open price.
  3. `Mid Candle`: Tick-level flip detection. If the price crosses the Supertrend line at any tick mid-candle, the trend reverses instantly.
- **Default**: `ENTRY_CANDLE_CLOSE`

#### `DrawSupertrend` / `BullishColor` / `BearishColor` / `LineThickness`
- **Description**: Visual settings for drawing the Supertrend line on the chart.
- **Default**: `true` / `clrLime` / `clrRed` / `2`

---

### `[3] Multi-Entry Laddering`

#### `EnableLaddering` (bool)
- **Description**: Enables adding consecutive positions (laddering) when the price bounces off the Supertrend line.
- **Default**: `true`

#### `MaxLadderEntries` (int)
- **Description**: Maximum number of open trades allowed in one direction.
- **Default**: `5`
- **Range**: `2` to `20`
- **Example**: `5` (permits 1 initial trade + up to 4 bounce trades).

#### `RetestTolPoints` (int)
- **Description**: Retest tolerance in points. Defines how close the price must get to the Supertrend line to qualify as a "touch" or "retest".
- **Default**: `50`
- **Range**: `0` to `200` (50 points = 5 pips / $0.50 on Gold)
- **Example**: `80` (makes touch criteria more lenient, taking more trades).

#### `BounceConf` (ENUM_BOUNCE_CONFIRMATION)
- **Description**: Method to confirm a successful bounce before adding the next position.
- **Options**:
  1. `Candle Close`: Wait for the retesting candle to close on the correct side of the Supertrend.
  2. `Wick Touch + Next Candle`: Retest is logged on wick touch, and trade is taken on the next candle's open if the trend is intact.
- **Default**: `BOUNCE_CANDLE_CLOSE`

#### `MinBarsBetween` (int)
- **Description**: Minimum number of candles that must pass between consecutive ladder entries. Prevents clustering too many trades close together.
- **Default**: `3`
- **Range**: `1` to `20`
- **Example**: `5` (spacing out entries across at least 5 candles).

#### `MinDistBetween` (int)
- **Description**: Minimum distance in points required between consecutive ladder entries. Prevents multiple trades at nearly the same price level.
- **Default**: `100`
- **Range**: `10` to `1000` (100 points = 10 pips / $1.00 on Gold)
- **Example**: `150` (forces the market to move at least 150 points before taking a new trade).

#### `LadderLotMode` (ENUM_LADDER_LOT_MODE)
- **Description**: Rule for calculating lot sizes for consecutive trades.
- **Options**:
  1. `Fixed Lot`: Every trade uses `FixedLotSize`.
  2. `Lot Sequence`: Follows the exact comma-separated sequence defined in `LotSequence`.
  3. `Martingale`: Multiplies the previous trade's lot size by `MartingaleMult`.
  4. `Auto Risk %`: Calculates lot size based on account balance and `AutoRiskPercent`.
- **Default**: `LOT_FIXED`

#### `FixedLotSize` (double)
- **Description**: Trade volume for `Fixed Lot` mode or the base trade volume.
- **Default**: `0.05`
- **Range**: `0.01` to `100.0`
- **Example**: `0.10`

#### `LotSequence` (string)
- **Description**: comma-separated lot sizes used when `LadderLotMode` is set to `Lot Sequence`.
- **Default**: `"0.05,0.08,0.10,0.15,0.20"`

#### `MartingaleMult` (double)
- **Description**: Multiplier applied to consecutive lots when `LadderLotMode` is `Martingale`.
- **Default**: `1.5`
- **Range**: `1.0` to `3.0`

---

### `[4] Profit & Exit`

#### `TPLogic` (ENUM_TP_LOGIC)
- **Description**: Defines when/how open positions are closed in profit.
- **Options**:
  1. `On Trend Change`: Closes the entire basket of positions when the Supertrend flips.
  2. `Fixed TP`: Every trade exits on its own set Take Profit target.
  3. `Basket TP`: Closes all positions together when total profit hits a target ($ or %).
  4. `Trailing`: Trails individual stop losses to capture maximum profit.
  5. `Combined`: Closes on either Trend Change or Basket TP (whichever comes first).
- **Default**: `TP_TREND_CHANGE`

#### `FixedTP_Points` (int)
- **Description**: Fixed take profit target in points for individual trades (used if `TPLogic` is `Fixed TP`).
- **Default**: `0` (Disabled)

#### `BasketTP_USD` (double)
- **Description**: Target profit in account currency ($) for the entire basket (used if `TPLogic` is `Basket TP` or `Combined`).
- **Default**: `0.0` (Disabled)
- **Example**: `150.0` (closes all positions when net basket profit is +$150.00)

#### `BasketTP_Percent` (double)
- **Description**: Target profit in percentage of account balance.
- **Default**: `0.0` (Disabled)
- **Example**: `2.0` (closes all positions when profit is 2% of the account balance)

#### `EnableTrailing` / `TrailStartPoints` / `TrailStepPoints` (bool / int / int)
- **Description**: Activates and configures trailing stops.
- **Default**: `false` / `500` / `100`

#### `SLMode` (ENUM_SL_MODE)
- **Description**: Stop Loss mode to protect against catastrophic mid-candle crashes.
- **Options**:
  1. `None`: No hard SL (relies purely on Trend Flip exit).
  2. `Fixed SL`: Applies `FixedSL_Points` as Stop Loss for every trade.
  3. `Below/Above Supertrend`: Places Stop Loss directly at the Supertrend line.
  4. `ATR-Based`: Multiplies ATR by `ATRSL_Multiplier` to place SL.
- **Default**: `SL_NONE`

---

### `[5] Entry Filters`

#### `StartMode` (ENUM_START_MODE)
- **Description**: Determines how the EA behaves upon startup or chart refresh.
- **Options**:
  1. `Start Immediately`: Automatically opens a trade in the current trend direction if no active positions exist.
  2. `Wait for Trend Change`: Skips immediate entry and waits for the next confirmed trend flip to initiate the first trade.
- **Default**: `START_IMMEDIATELY`

#### `AutoReverseOnFlip` (bool)
- **Description**: If true, when the trend flips, the EA closes old positions and immediately opens the initial position in the new direction.
- **Default**: `true`

#### `CooldownBars` (int)
- **Description**: Number of candles to wait after a trend flip before allowing bounce/retest entries.
- **Default**: `0`
- **Range**: `0` to `10`
