# Project Roadmap

**Project**: SupertrendEA_MT5
**Goal**: Production-grade Supertrend EA for MetaTrader 5 (Mac Wine compatible)

## Phase 1: Core Engine & Logging
**Goal**: Build trading foundation and accurate Supertrend calculations.

- **Requirements**:
  - INFRA-01, INFRA-03
  - SIG-01, SIG-02, SIG-03, SIG-04, SIG-05, SIG-06, SIG-07, SIG-08, SIG-09, SIG-10
- **Success Criteria**:
  - `Logger.mqh` outputs structured logs with levels INFO/WARN/ERROR.
  - `SupertrendCore.mqh` calculates ATR and bands matching TradingView within 0.001%.
  - Unit test `test_supertrend.mq5` passes for accuracy.
- **Dependencies**: None
- **Context**: 
  - Zero DLL imports.
  - iATR built-in provides Wilder's SMMA natively.

## Phase 2: Risk Management & Lot Sizing
**Goal**: Build configurable boundaries for risk and limits.

- **Requirements**:
  - LOT-01, LOT-02, LOT-03, LOT-04, LOT-05, LOT-06
  - BROK-01, BROK-02, BROK-03
  - SL-01, SL-02, SL-03, SL-04
  - TP-01, TP-02, TP-03
  - RISK-01, RISK-02, RISK-03, RISK-04, RISK-05, RISK-06, RISK-07
- **Success Criteria**:
  - `RiskManager.mqh` properly normalizes lot sizes according to broker specs.
  - `test_lot_calc.mq5` verifies correct sizing against account balance/equity.
  - Kill switches detect and trigger on balance/equity thresholds.
  - `test_risk_limits.mq5` verifies limit checking.

## Phase 3: Trade Execution & Trailing
**Goal**: Reliable market/pending entry, and position management.

- **Requirements**:
  - EXEC-01, EXEC-02, EXEC-03, EXEC-04, EXEC-05, EXEC-06, EXEC-07
  - TRAIL-01, TRAIL-02, TRAIL-03, TRAIL-04, TRAIL-05
  - BE-01, BE-02, BE-03
- **Success Criteria**:
  - `TradeExecutor.mqh` successfully places orders via `CTrade` with retries.
  - Trailing stop logic never moves SL backwards (asserted invariant).
  - Break-even is respected before trailing activates.

## Phase 4: Confluence & Session Filters
**Goal**: Gate trades via technical and time filters.

- **Requirements**:
  - FILT-01, FILT-02, FILT-03, FILT-04, FILT-05, FILT-06
  - TIME-01, TIME-02, TIME-03, TIME-04, TIME-05
- **Success Criteria**:
  - `SignalFilter.mqh` checks EMA, RSI, ATR, and spread at execution time.
  - `SessionFilter.mqh` gates trades based on combinations of pre-defined/custom times.

## Phase 5: Dashboard & Alerts
**Goal**: Create chart overlays and external notifications.

- **Requirements**:
  - VIS-01, VIS-02, VIS-03, VIS-04, VIS-05, VIS-06
  - ALERT-01, ALERT-02, ALERT-03, ALERT-04, ALERT-05, ALERT-06
- **Success Criteria**:
  - `Dashboard.mqh` creates and manages a read-only on-chart panel without memory leaks.
  - Signal arrows appear accurately at entry points.
  - `AlertManager.mqh` coordinates sound/push/email alerts without duplicate spam.

## Phase 6: EA Orchestration & Final Delivery
**Goal**: Connect modules into `SupertrendEA.mq5` and finalize documentation.

- **Requirements**:
  - INFRA-02, INFRA-04, INFRA-05
  - TEST-01, TEST-02, TEST-03
- **Success Criteria**:
  - `SupertrendEA.mq5` passes compilation with 0 errors/warnings on MQL5 build >3000.
  - EA executes flawlessly in strategy tester visual mode without look-ahead bias.
  - `README.md` documents all 60 parameters and provides a Mac environment guide.
