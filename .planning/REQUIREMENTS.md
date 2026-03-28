# Requirements: SupertrendEA_MT5

**Defined:** 2026-03-28
**Core Value:** Accurately detect Supertrend trend flips (matching TradingView) and execute trades with robust risk management — kill switches, trailing stops, position sizing — without DLL dependencies, ensuring crash-free Mac/Wine operation.

## v1 Requirements

Requirements for initial release. Each maps to roadmap phases.

### Signal Engine

- [ ] **SIG-01**: EA calculates ATR using Wilder's SMMA/RMA matching TradingView within 0.001% tolerance
- [ ] **SIG-02**: EA computes Supertrend bands (upper/lower) with latch logic matching TradingView canonical formula
- [ ] **SIG-03**: EA detects BUY signal when trend flips BEARISH→BULLISH and SELL signal when BULLISH→BEARISH
- [ ] **SIG-04**: Trader can select source price via enum: OHLC4, HL2, HLC3, CLOSE (default: OHLC4)
- [ ] **SIG-05**: Signals evaluate only on confirmed candle close when OnCandleClose=true (default)
- [ ] **SIG-06**: Signals evaluate on each tick when OnCandleClose=false
- [ ] **SIG-07**: EA does not re-enter in same trend direction if position already open (anti-duplicate guard)
- [ ] **SIG-08**: EA can close existing position and open reverse on opposite signal when ReverseOnOppositeSignal=true
- [ ] **SIG-09**: Optional HTF Supertrend filter blocks signals when HTF trend disagrees (UseHTFFilter=true)
- [ ] **SIG-10**: HTF filter uses independent AtrPeriod and AtrMultiplier parameters

### Trade Execution

- [ ] **EXEC-01**: EA places market orders via CTrade class with SL and TP set on entry (not separate modification)
- [ ] **EXEC-02**: EA retries failed orders up to 3 times with 500ms delay between attempts
- [ ] **EXEC-03**: All OrderSend return codes checked and failures logged to EA journal
- [ ] **EXEC-04**: Order comment format: "ST_[DIRECTION]_[TIMESTAMP]"
- [ ] **EXEC-05**: Optional pending order mode places Buy Stop/Sell Stop at band level + offset
- [ ] **EXEC-06**: Pending orders auto-cancel after PendingExpireCandles bars if not triggered
- [ ] **EXEC-07**: Pending orders cancelled when opposite signal fires

### Lot Sizing

- [ ] **LOT-01**: FIXED mode uses FixedLot directly
- [ ] **LOT-02**: RISK_BALANCE mode calculates lot so SL distance = RiskPercent% of account balance
- [ ] **LOT-03**: RISK_EQUITY mode calculates lot so SL distance = RiskPercent% of current equity
- [ ] **LOT-04**: Calculated lot clamped between broker MinLot and MaxLotSize
- [ ] **LOT-05**: Calculated lot normalized to broker's LotStep before submission
- [ ] **LOT-06**: Point value fetched dynamically per symbol (not hardcoded)

### Broker Compatibility

- [ ] **BROK-01**: EA auto-detects broker digit count using SymbolInfoInteger(SYMBOL_DIGITS)
- [ ] **BROK-02**: All pip/point calculations use SymbolInfoDouble(SYMBOL_POINT) dynamically
- [ ] **BROK-03**: Same EA file produces correct SL/TP on XAUUSD (2-digit), BTCUSD (2-digit), EURUSD (5-digit)

### Stop Loss

- [ ] **SL-01**: ATR_BASED mode: SL = entry ± (SLAtrMultiplier × ATR) adapting to volatility
- [ ] **SL-02**: FIXED_PIPS mode: SL = entry ± SLFixedPips × Point exactly
- [ ] **SL-03**: SUPERTREND_LINE mode: SL = current Supertrend band value at entry time
- [ ] **SL-04**: All SL values normalized to TickSize increments before submission

### Take Profit

- [ ] **TP-01**: ATR_BASED mode: TP = entry ± (TPAtrMultiplier × ATR)
- [ ] **TP-02**: FIXED_PIPS mode: TP = entry ± TPFixedPips × Point
- [ ] **TP-03**: NONE mode: no TP set; trade closes only on reverse signal or manual close

### Trailing Stop

- [ ] **TRAIL-01**: ATR mode: trail SL by (TrailingAtrMultiplier × ATR) behind price, recalculating each bar
- [ ] **TRAIL-02**: FIXED_PIPS mode: move SL when price moves TrailingFixedPips in favor
- [ ] **TRAIL-03**: SUPERTREND_LINE mode: trail SL to live Supertrend value each bar
- [ ] **TRAIL-04**: SL only moves in direction of profit, never against (invariant)
- [ ] **TRAIL-05**: SL update only when improvement > TrailingStep to avoid micro-modifications

### Break Even

- [ ] **BE-01**: After trade moves BreakEvenTriggerPips in profit, SL moves to entry + BreakEvenOffsetPips
- [ ] **BE-02**: Break even triggers only once per trade (no repeated modifications)
- [ ] **BE-03**: Trailing stop takes over after break even is set (respects BE floor)

### Risk Limits

- [ ] **RISK-01**: Maximum daily loss kill switch — closes all trades and suspends when FloatingLoss+RealizedLoss exceeds MaxDailyLossPercent
- [ ] **RISK-02**: Daily loss counter resets at server midnight automatically
- [ ] **RISK-03**: Maximum drawdown kill switch — stops ALL trading permanently when equity DD from peak exceeds MaxDrawdownPercent
- [ ] **RISK-04**: Drawdown kill switch requires EA restart to resume (permanent until manual restart)
- [ ] **RISK-05**: Daily trade count cap — stops new trades when MaxTradesPerDay reached
- [ ] **RISK-06**: Max concurrent positions cap — no new trade when open positions ≥ MaxOpenPositions for this MagicNumber
- [ ] **RISK-07**: Kill switch alert sent (push + chart) when triggered

### Signal Filters

- [ ] **FILT-01**: EMA filter blocks BUY when close < EMA and SELL when close > EMA (UseEMAFilter=true)
- [ ] **FILT-02**: EMA line optionally plotted on chart (ShowEMA=true)
- [ ] **FILT-03**: RSI filter blocks BUY when RSI ≥ RSIOverbought and SELL when RSI ≤ RSIOversold
- [ ] **FILT-04**: Minimum ATR filter skips trade when ATR < MinATRFilter (0.0 = disabled)
- [ ] **FILT-05**: Maximum spread filter skips trade when bid-ask spread > MaxSpreadPoints × Point at OrderSend() time
- [ ] **FILT-06**: All filter blocks logged to journal with specific reason

### Session & Time Filters

- [ ] **TIME-01**: Predefined session windows — London (08-17), NY (13-22), Tokyo (00-09), Sydney (22-07 UTC)

- [ ] **TIME-02**: Multiple sessions can be active simultaneously (union = allowed window)

- [ ] **TIME-03**: Custom time window overrides all session settings when UseCustomTimeWindow=true

- [ ] **TIME-04**: Custom window spanning midnight handled correctly

- [ ] **TIME-05**: Day-of-week filter — individual booleans for Mon-Fri (default all true)

### Alerts & Notifications

| ID | Requirement | Priority | Status | Rationale |
|----|-------------|----------|--------|-----------|
| **AL-01** | Sound alert on trend flip | P1 | DONE | Real-time audio feedback |
| **AL-02** | Push notification to MT5 mobile app | P0 | DONE | Mobile-first execution visibility |
| **AL-03** | Email alert with tick details | P2 | DONE | Persistent record of trade events |
| **AL-04** | Custom alert message prefixing | P2 | DONE | EA instance identification |
| **AL-05** | Kill-switch activation alerts | P0 | DONE | Critical notification for terminal halt |

### Documentation & Verification

- **DV-01**: Markdown README with Mac Wine installation guide (DONE)
- **DV-02**: Unit tests for lot calculation (assertions) (DONE)
- **DV-03**: Unit tests for risk management (kill switches) (DONE)
- **DV-04**: Backtest vs TradingView manual validation (+/- 0.01%) (DONE)
- **DV-05**: Code comments adhering to production MQL5 standards (DONE)

### Visual Dashboard

- [ ] **VIS-01**: On-chart info panel showing EA status, trend, ATR, open trade P&L, daily stats, risk levels

- [ ] **VIS-02**: Panel corner configurable (TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT)

- [ ] **VIS-03**: Panel toggle via ShowDashboard input without EA restart

- [ ] **VIS-04**: Buy/sell signal arrows drawn at signal bars (green up-arrow, red down-arrow)

- [ ] **VIS-05**: Arrow toggle via ShowArrows input

- [ ] **VIS-06**: Panel readable on both dark and light chart themes

### Infrastructure

- [ ] **INFRA-01**: Zero DLL imports — entire EA is pure MQL5

- [ ] **INFRA-02**: OnTick() execution completes in < 5ms

- [ ] **INFRA-03**: Structured logging with levels: INFO, WARN, ERROR (configurable via LogLevel)

- [ ] **INFRA-04**: All 60+ input parameters with validation and clamping on invalid values

- [ ] **INFRA-05**: Comprehensive README.md with Mac setup guide, parameter reference, demo instructions

### Testing

- [ ] **TEST-01**: Unit test script verifying Supertrend values match TradingView

- [ ] **TEST-02**: Unit test script verifying lot calculation accuracy

- [ ] **TEST-03**: Unit test script verifying kill switch trigger logic

## v2 Requirements

Deferred to future release. Tracked but not in current roadmap.

### Advanced Features

- **ADV-01**: Multi-symbol portfolio management from single EA instance
- **ADV-02**: Machine learning signal enhancement layer
- **ADV-03**: Web-based remote dashboard for monitoring EA across multiple accounts
- **ADV-04**: Telegram bot integration for alerts and remote commands
- **ADV-05**: Walk-forward optimization automation script

## Out of Scope

Explicitly excluded. Documented to prevent scope creep.

| Feature | Reason |
|---------|--------|
| Martingale / grid / averaging | Catastrophic risk profile; contradicts single-position risk model |
| DLL-based external libraries | Mac Wine compatibility requirement makes DLLs unreliable |
| Custom .ex5 indicator file | All logic inline for single-deployment simplicity |
| Social / copy trading | Standalone EA; different product category |
| Live production deployment on Mac | Wine is dev/demo only; Windows VPS for live |
| Real-time web dashboard | Would require external server + DLL |
| Hedge mode multi-position default | Single trend-following position per symbol |

## Traceability

Which phases cover which requirements. Updated during roadmap creation.

| ID | Requirement | Priority | Status | Rationale |
|----|-------------|----------|--------|-----------|
| **RM-01** | Risk-based lot sizing (Account Equity %) | P0 | DONE | Essential bankroll management |
| **RM-02** | Fixed lot sizing | P0 | DONE | Standard trading flexibility |
| **RM-03** | Max Daily Loss % Kill-Switch | P0 | DONE | Catastrophic loss prevention |
| **RM-04** | Max Drawdown % Kill-Switch | P0 | DONE | Equity curve preservation |
| **RM-05** | Max Trades Per Day Cap | P1 | DONE | Overtrading / over-optimization guard |
| **RM-06** | Max Concurrent Positions Cap | P1 | DONE | Margin usage control |
| **RM-07** | Equity Milestone Check (on each close) | P2 | DONE | Automated profit taking / target hit |

| Requirement | Phase | Status |
|-------------|-------|--------|
| SIG-01 — SIG-10 | Phase 1 | Pending |
| LOT-01 — LOT-06 | Phase 2 | Pending |
| BROK-01 — BROK-03 | Phase 2 | Pending |
| SL-01 — SL-04 | Phase 2 | Pending |
| TP-01 — TP-03 | Phase 2 | Pending |
| RISK-01 — RISK-07 | Phase 2 | Pending |
| EXEC-01 — EXEC-07 | Phase 3 | Pending |
| TRAIL-01 — TRAIL-05 | Phase 3 | Pending |
| BE-01 — BE-03 | Phase 3 | Pending |
| FILT-01 — FILT-06 | Phase 4 | Pending |
| TIME-01 — TIME-05 | Phase 4 | Pending |
| VIS-01 — VIS-06 | Phase 5 | Pending |
| ALERT-01 — ALERT-06 | Phase 5 | Pending |
| INFRA-01 — INFRA-05 | Phase 6 | Pending |
| TEST-01 — TEST-03 | Phase 6 | Pending |

**Coverage:**
- v1 requirements: 68 total
- Mapped to phases: 68
- Unmapped: 0 ✓

---
*Requirements defined: 2026-03-28*
*Last updated: 2026-03-28 after initial definition*
