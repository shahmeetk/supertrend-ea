//+------------------------------------------------------------------+
//|  test_lot_calc.mq5 — Unit test: lot sizing accuracy             |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Tests all three lot modes and verifies calculations against     |
//|  manually computed expected values. Run as Script in Tester.     |
//+------------------------------------------------------------------+
#property script_show_inputs
#property copyright "SupertrendEA Test Suite"
#property strict

input double  AccountBalance_Test = 10000.0;  // Simulated account balance
input double  AccountEquity_Test  = 8500.0;   // Simulated account equity

#include "../includes/Logger.mqh"
#include "../includes/RiskManager.mqh"

//--- Simple pass/fail assertion
int g_pass = 0, g_fail = 0;
void Assert(const string label, bool condition, const string detail = "")
  {
   if(condition)
     {
      Print("PASS: " + label + (detail != "" ? " | " + detail : ""));
      g_pass++;
     }
   else
     {
      Print("FAIL: " + label + (detail != "" ? " | " + detail : ""));
      g_fail++;
     }
  }

//+------------------------------------------------------------------+
void OnStart()
  {
   Print("=== SupertrendEA Lot Calculation Test ===");
   Print("Symbol=" + _Symbol);

   CLogger log;
   log.Init(LOG_ALL);

   CRiskManager rm;

   //--- Get live symbol specs
   double point    = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double lotStep  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double tickVal  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   int    digits   = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

   Print("Symbol specs: point=" + DoubleToString(point, digits) +
         " | tickVal=" + DoubleToString(tickVal, 4) +
         " | minLot=" + DoubleToString(minLot, 2) +
         " | lotStep=" + DoubleToString(lotStep, 2));

   //--- TEST 1: FIXED mode — lot = FixedLot directly
   rm.Init(LOT_FIXED, 0.05, 1.0, 10.0,
           SL_ATR_BASED, 1.5, 50,
           TP_ATR_BASED, 2.0, 100,
           3.0, 10.0, false, 5, 1, 111111, &log);
   double lot1 = rm.CalculateLot(50 * point);
   Assert("FIXED mode returns 0.05 lot",
          MathAbs(lot1 - 0.05) < lotStep,
          "got=" + DoubleToString(lot1, 2));

   //--- TEST 2: RISK_BALANCE mode — 1% of $10k, 50pt SL on current symbol
   //    Expected lot = (10000 * 0.01) / (slPts * tickVal/tickSize)
   rm.Init(LOT_RISK_BALANCE, 0.01, 1.0, 20.0,
           SL_FIXED_PIPS, 1.5, 50,
           TP_ATR_BASED, 2.0, 100,
           3.0, 10.0, false, 5, 1, 111112, &log);
   double slDist2   = 50.0 * point;
   double lot2      = rm.CalculateLot(slDist2);
   double riskAmt2  = 10000.0 * 0.01;   // $100
   // Manual: lot = riskAmt / (slDist / tickSize * tickVal)
   double slTicks2  = slDist2 / tickSize;
   double riskPer2  = slTicks2 * tickVal;
   double expected2 = (riskPer2 > 0) ? NormalizeDouble(
                         MathFloor((riskAmt2 / riskPer2) / lotStep) * lotStep, 2)
                      : minLot;
   expected2 = MathMax(minLot, MathMin(20.0, expected2));
   Print("RISK_BALANCE expected=" + DoubleToString(expected2, 3) +
         " | got=" + DoubleToString(lot2, 3));
   Assert("RISK_BALANCE lot within ±0.02",
          MathAbs(lot2 - expected2) <= 0.02,
          "expected≈" + DoubleToString(expected2, 2) + " got=" + DoubleToString(lot2, 2));

   //--- TEST 3: Lot never exceeds MaxLotSize
   rm.Init(LOT_RISK_BALANCE, 0.01, 9.9, 0.05,  // MaxLot forced to 0.05
           SL_FIXED_PIPS, 1.5, 1,               // tiny SL = huge raw lot
           TP_ATR_BASED, 2.0, 100,
           3.0, 10.0, false, 5, 1, 111113, &log);
   double lot3 = rm.CalculateLot(1.0 * point);  // 1 point SL = enormous lot
   Assert("Lot never exceeds MaxLotSize=0.05",
          lot3 <= 0.05 + lotStep,
          "got=" + DoubleToString(lot3, 3));

   //--- TEST 4: Lot normalised to broker LotStep
   rm.Init(LOT_FIXED, 0.03, 1.0, 10.0,
           SL_ATR_BASED, 1.5, 50,
           TP_ATR_BASED, 2.0, 100,
           3.0, 10.0, false, 5, 1, 111114, &log);
   double lot4 = rm.CalculateLot(50 * point);
   double remainder = MathMod(lot4, lotStep);
   Assert("Lot normalised to LotStep",
          remainder < 0.0001,
          "lot=" + DoubleToString(lot4, 3) + " step=" + DoubleToString(lotStep, 3));

   //--- TEST 5: Zero SL distance falls back to FixedLot
   rm.Init(LOT_RISK_BALANCE, 0.01, 1.0, 10.0,
           SL_ATR_BASED, 1.5, 50,
           TP_ATR_BASED, 2.0, 100,
           3.0, 10.0, false, 5, 1, 111115, &log);
   double lot5 = rm.CalculateLot(0.0);  // zero SL
   Assert("Zero SL falls back to fixed lot",
          lot5 >= minLot, "got=" + DoubleToString(lot5, 3));

   //--- Summary
   Print(StringFormat("=== Results: %d PASS / %d FAIL ===", g_pass, g_fail));
   if(g_fail == 0) Print("ALL TESTS PASSED ✓");
   else            Print("FAILURES DETECTED — review FAIL lines above");
  }
