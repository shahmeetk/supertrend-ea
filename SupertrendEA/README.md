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
- **Advanced Dashboard**: Sleek, color-coded dashboard showing real-time metrics (Current Trend, P&L, Ladder Count, Spread, ATR) branded under **Karuna Boolean** / **Supertrend EA** with pixel-perfect borders that never overflow.

## Parameter Guide

### `[1] Identity & Risk`
- **StrategyName**: Internal identifier for logs and objects.
- **UniqueMagicNumber**: Magic number to identify trades belonging to this EA.
- **MaxDrawdownUSD**: Hard limit for account drawdown. If reached, all EA trades are closed.
- **CloseAllOnMaxDD**: Enables the `MaxDrawdownUSD` protection.
- **MaxSpreadPoints**: Maximum allowable spread to open new trades.

### `[2] Supertrend Config`
- **ST_Period**: Lookback period for ATR calculation (default: 10).
- **ST_Multiplier**: Multiplier for the ATR to set band distance (default: 3.0).
- **ST_Timeframe**: Timeframe for the Supertrend calculation.
- **EntryConf**: Defines when the trend change is confirmed (`On Candle Close`, `Immediate`, or `Mid Candle`).

### `[3] Multi-Entry Laddering`
- **EnableLaddering**: Enables the core bounce/retest strategy.
- **MaxLadderEntries**: Maximum number of positions allowed in a single trend direction.
- **RetestTolPoints**: Tolerance distance (in points) from the Supertrend line to qualify as a "touch/retest".
- **BounceConf**: Method to confirm a bounce (Candle Close).
- **MinBarsBetween**: Minimum number of candles between consecutive ladder entries.
- **MinDistBetween**: Minimum distance (in points) between consecutive ladder entries.
- **LadderLotMode**: `LOT_FIXED`, `LOT_MULTIPLIER` (Martingale), `LOT_SEQUENCE`, or `LOT_AUTO_RISK`.
- **FixedLotSize**: Base lot size for trades.
- **LotSequence**: Comma-separated list of lot sizes if `LOT_SEQUENCE` is used (e.g., `0.05,0.08,0.10`).

### `[4] Profit & Exit`
- **TPLogic**: Exit strategy (`TP_TREND_CHANGE` closes all on ST flip, `TP_BASKET` closes on USD/Pct target).
- **BasketTP_USD**: Take profit target in USD for the entire basket of trades.
- **EnableTrailing**: Enables trailing stop loss for individual trades.
- **TrailStartPoints**: Points in profit before the trailing stop activates.
- **SLMode**: `SL_ATR`, `SL_FIXED`, or `SL_NONE`. Protects against catastrophic mid-candle crashes.

### `[5] Entry Filters`
- **StartMode**: Defines how the EA should open its first trade on startup (`Start Immediately` to enter on the current trend direction, or `Wait for Trend Change` to start only on the next signal flip).
- **AutoReverseOnFlip**: If true, the EA immediately opens a new trade in the opposite direction when the trend flips.
- **CooldownBars**: Number of bars to wait after a trend flip before allowing bounce/retest entries.

### `[7] Dashboard & UI`
- **EnableDashboard**: Toggles the visual chart overlay.
- **ThemeColor**: Base color scheme for the dashboard.
- **Show...**: Toggles for individual UI elements (Trend, PnL, Spread, ATR).

## Strategy Mechanics

### Trend Identification
The EA tracks the Supertrend line using Wilder's Smoothing. A trend is considered "Bullish" when the candle closes above the upper band, and "Bearish" when it closes below the lower band. Trend flips are **strictly confirmed on candle close**.

### The Laddering (Bounce) Mechanism
When the market is in a confirmed trend (e.g., Bullish), price will often pull back towards the Supertrend line. 
1. **Touch Detection**: The EA checks if the previous candle's Low (for Bullish) or High (for Bearish) touched the Supertrend line (within `RetestTolPoints`).
2. **Bounce Confirmation**: The EA waits for the candle to close. If it closes without breaking the Supertrend line (i.e., the trend is maintained), the bounce is "confirmed".
3. **Execution**: A new trade is added to the ladder, maximizing exposure during the pullback.

### Exit Logic
- **Trend Change**: When a candle closes on the opposite side of the Supertrend line, all open positions for the old trend are closed immediately.
- **Basket Close**: If `BasketTP_USD` or `BasketTP_Percent` is reached, all positions are closed in profit.
- **Hard SL**: Stops are applied to individual trades based on the selected `SLMode` (e.g., ATR-based) to protect against massive mid-candle spikes.
