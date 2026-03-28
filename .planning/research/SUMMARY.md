# Research Summary: SupertrendEA_MT5

## Key Findings

### Stack
- **Pure MQL5** with Standard Library (CTrade, CPositionInfo, CSymbolInfo, CAccountInfo)
- MT5's built-in `iATR()` already uses Wilder's SMMA — no manual ATR needed
- Handle-based indicator pattern: create in OnInit(), read via CopyBuffer(), release in OnDeinit()
- Zero DLL dependencies — mandatory for Mac Wine compatibility

### Table Stakes
- Candle-close signal confirmation (prevents tick noise false entries)
- Anti-duplicate signal guard (one position per direction)
- SL/TP on every order at entry time
- Dynamic point/digit detection per symbol
- Lot step normalization to broker specs
- Kill switches (daily loss + max drawdown)

### Architecture
- **8 modular .mqh files** — one class per file, orchestrated from main .mq5
- Build order: Logger → SupertrendCore → RiskManager → TradeExecutor → SignalFilter → SessionFilter → AlertManager → Dashboard → Main EA
- OnTick() critical path: KillSwitch check → NewBar check → Signal calc → Filter gate → Execute
- Performance target: < 5ms per tick

### Watch Out For
1. **Look-ahead bias** — MUST use bar[1] for confirmed signals, not bar[0]
2. **ATR method mismatch** — use iATR() directly (already Wilder's SMMA)
3. **Wine DLL failures** — zero #import directives, no Windows API
4. **Hardcoded points** — always SymbolInfoDouble(SYMBOL_POINT)
5. **Trailing stop direction** — invariant: SL only moves toward profit
6. **Dashboard memory leak** — create objects once, update text only
7. **Break even + trailing conflict** — trailing must respect BE floor

### Recommendations for Roadmap
- Phase 1: Core infrastructure (Logger) + Supertrend calculation engine
- Phase 2: Risk management + lot sizing + kill switches  
- Phase 3: Trade execution + trailing stop + break even
- Phase 4: Signal filters (EMA, RSI, ATR, spread) + session filters
- Phase 5: Dashboard + alerts + visual elements
- Phase 6: Main EA orchestration + integration + unit tests
- Phase 7: README + documentation + parameter validation table

---
*Synthesized: 2026-03-28*
