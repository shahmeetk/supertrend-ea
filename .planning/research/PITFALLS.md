# Pitfalls Research: MQL5 EA Development

## Critical Pitfalls

### P1: Look-Ahead Bias in Backtesting
**What:** Using bar[0] (current, incomplete bar) for signal decisions instead of bar[1] (confirmed close)
**Warning Signs:** Suspiciously perfect equity curve; unrealistically high win rate in backtest vs demo
**Prevention:**
- Signal logic MUST use indices [1] and [2] when OnCandleClose=true
- bar[0] only used when OnCandleClose=false (tick-by-tick mode)
- Validate: compare backtest results with forward test; large divergence = bias
**Phase Impact:** Phase 1 (SupertrendCore signal logic)

### P2: Incorrect ATR Smoothing Method
**What:** Using SMA instead of Wilder's SMMA/RMA for ATR calculation
**Warning Signs:** Supertrend band values differ from TradingView by > 0.01%
**Prevention:**
- MT5's built-in `iATR()` already uses Wilder's method — use it directly
- Do NOT implement manual ATR with SMA
- Cross-validate first 100 bars against TradingView data
**Phase Impact:** Phase 1 (SupertrendCore.mqh)

### P3: Wine/Mac DLL Loading Failures
**What:** Any `#import "*.dll"` causes EA to fail silently on Mac
**Warning Signs:** EA compiles but doesn't execute; no smiley face on chart
**Prevention:**
- Zero DLL imports — absolute rule
- No ShellExecute(), no Windows API calls
- No external file writes outside MQL5/Files/
- Test on Mac after every compilation
**Phase Impact:** All phases (enforced from phase 1)

### P4: Hardcoded Point/Pip Values
**What:** Using `* 10` or `* Point * 10` instead of dynamic `SymbolInfoDouble(SYMBOL_POINT)`
**Warning Signs:** SL/TP levels wildly wrong on different symbols (especially XAUUSD vs EURUSD)
**Prevention:**
- ALWAYS use `SymbolInfoDouble(_Symbol, SYMBOL_POINT)` and `SymbolInfoInteger(_Symbol, SYMBOL_DIGITS)`
- ALWAYS use `SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE)` for lot sizing
- Test same EA on XAUUSD (2 digits), EURUSD (5 digits), BTCUSD (2 digits) in tester
**Phase Impact:** Phase 2 (RiskManager), Phase 3 (TradeExecutor)

### P5: Position Count Race Condition
**What:** Checking position count, then opening new trade — but another tick modifies state between
**Warning Signs:** Occasionally opening 2 trades instead of 1 when MaxOpenPositions=1
**Prevention:**
- Use `PositionSelect(_Symbol)` or iterate with `PositionGetTicket()` 
- Filter by MagicNumber using `PositionGetInteger(POSITION_MAGIC)`
- Re-check position count AFTER OrderSend succeeds to detect race
**Phase Impact:** Phase 2 (TradeExecutor anti-duplicate logic)

### P6: OrderSend Return Code Ignored
**What:** Not checking `trade.ResultRetcode()` after send
**Warning Signs:** EA reports trade opened but no position exists; silent failures
**Prevention:**
- Check `result.retcode == TRADE_RETCODE_DONE` or `TRADE_RETCODE_PLACED`
- Log ALL return codes including server error codes
- Implement 3-retry with backoff for transient failures (10004, 10006, 10013)
**Phase Impact:** Phase 3 (TradeExecutor)

### P7: Trailing Stop Moving Against Profit Direction
**What:** Bug in trailing stop logic that sets new SL below current SL for longs (or above for shorts)
**Warning Signs:** Profitable trade suddenly closes at worse price than previous SL
**Prevention:**
- Explicit directional check: `if(newSL > currentSL)` for BUY, `if(newSL < currentSL)` for SELL
- Never move SL backwards — this is an invariant, not just a check
- Write unit test that specifically tests this invariant
**Phase Impact:** Phase 3 (TradeExecutor trailing stop)

### P8: Dashboard Memory Leak
**What:** Creating new chart objects on every tick without deleting old ones
**Warning Signs:** MT5 memory usage grows continuously; chart becomes sluggish
**Prevention:**
- Create objects once in Init(), update text/position in Update()
- Use `ObjectSetString()` to change text, not delete + recreate
- Delete ALL objects in Deinit() using prefix-based cleanup
- Monitor Activity Monitor on Mac during forward test
**Phase Impact:** Phase 5 (Dashboard)

## Medium-Severity Pitfalls

### P9: CopyBuffer Insufficient Bars
**What:** Requesting too few bars in CopyBuffer(); getting stale or zero values
**Prevention:** Always request `AtrPeriod + 10` bars minimum; check return value > 0

### P10: Timer Conflict with Multiple EAs
**What:** Multiple EA instances on same terminal fighting over EventSetTimer()
**Prevention:** Use millisecond timer if available; or gate timer events by MagicNumber

### P11: Weekend/Holiday Gap Handling
**What:** Supertrend signals generated on Monday open gap not reflecting true Friday close
**Prevention:** Ensure indicator uses bar[1] close (Friday close); Monday bar[0] is current

### P12: Spread Widening During News
**What:** EA opens trade during NFP with 200-point spread, eats into SL immediately
**Prevention:** MaxSpreadPoints filter checked at OrderSend() time, not just signal time

### P13: Pending Order Not Cancelling
**What:** Old pending orders from previous signals still active when new signal fires
**Prevention:** Cancel all existing pending orders before placing new ones; sweep on each signal

### P14: Break Even + Trailing Stop Conflict
**What:** Break even sets SL to entry, then trailing stop moves it back below entry
**Prevention:** Trailing stop must always check: `newSL >= entryPrice + offset` after BE triggered

## Low-Severity Pitfalls

### P15: Alert Spam
**What:** Same signal fires alerts multiple times across ticks
**Prevention:** Track last alert bar index; only alert once per unique bar + signal combination

### P16: Dashboard Overlapping Indicators
**What:** Panel fonts/position clash with other indicators or price scale
**Prevention:** Use configurable corner; offset from edge; test with 2-3 common indicators

---
*Researched: 2026-03-28*
