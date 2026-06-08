# Project Roadmap

**Project**: SupertrendEA_MT5
**Goal**: Restructured Karuna Bullion Supertrend EA (Mac Wine compatible)

## Phase 1: Core Engine & Validations
**Goal**: Restructure Supertrend calculations and implement timeframe & symbol compliance checks.

- **Requirements**:
  - VAL-01, VAL-02, VAL-03
- **Success Criteria**:
  - EA only initializes on configured hour timeframe (default H1).
  - EA only initializes on allowed instruments (default XAUUSD, XAGUSD, etc.).
  - Supertrend calculates bands correctly.

## Phase 2: Fixed-Difference Laddering & Offset
**Goal**: Implement multi-entry laddering and entry/exit offset adjustments.

- **Requirements**:
  - LAD-01, LAD-02, LAD-03, LAD-04
  - OFF-01, OFF-02
- **Success Criteria**:
  - Ladder entries trigger on price pullback by `EntryGapPoints` with green/red bar confirmation.
  - Limit 1 entry per H1 bar (no duplicate validation).
  - Entry is executed with `EntryOffsetPoints` pending stops, and exits are adjusted by `ExitOffsetPoints`.

## Phase 3: Exit Modes
**Goal**: Implement Single Close (trailing/BE) and Basket Close (average target/limit) logic.

- **Requirements**:
  - EXT-01, EXT-02, EXT-03
- **Success Criteria**:
  - In `CLOSE_SINGLE` mode, positions are closed by individual SL/TP or trailed/moved to BE.
  - In `CLOSE_BASKET` mode, positions are closed as a basket when average profit/loss (points/USD) is reached.
  - Trend flip immediately closes all open trades.

## Phase 4: Risk Management & UI Dashboard
**Goal**: Rebuild risk kill switches and custom chart panel.

- **Requirements**:
  - RISK-01, RISK-02
  - VIS-01, VIS-02
- **Success Criteria**:
  - Daily loss and drawdown kill switches close all positions.
  - Dashboard shows validation status, trend, open counts, basket P&L, next ladder level.
