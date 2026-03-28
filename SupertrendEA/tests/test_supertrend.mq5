//+------------------------------------------------------------------+
//|  test_supertrend.mq5 — Unit test: Supertrend indicator accuracy  |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Run as Script in Strategy Tester on XAUUSD M15.                 |
//|  Prints ATR + band values for first 10 bars to journal.          |
//|  Compare output with TradingView screenshots for same period.    |
//|  Pass condition: values match within 0.01%.                      |
//+------------------------------------------------------------------+
#property script_show_inputs
#property copyright "SupertrendEA Test Suite"
#property strict

input string  TestSymbol     = "XAUUSD";   // Symbol to test
input int     TestAtrPeriod  = 10;         // ATR Period
input double  TestAtrMult    = 3.0;        // ATR Multiplier
input int     BarsToCheck    = 20;         // Number of bars to print

#include "../includes/Logger.mqh"
#include "../includes/SupertrendCore.mqh"

//+------------------------------------------------------------------+
void OnStart()
  {
   Print("=== SupertrendEA Accuracy Test ===");
   Print("Symbol=" + TestSymbol + " TF=" + EnumToString(Period()) +
         " AtrPeriod=" + IntegerToString(TestAtrPeriod) +
         " AtrMult=" + DoubleToString(TestAtrMult, 1));

   CLogger log;
   log.Init(LOG_ALL);

   CSupertrendCore st;
   if(!st.Init(TestAtrPeriod, TestAtrMult, SOURCE_OHLC4,
               TestSymbol, Period(), &log))
     {
      Print("FAIL: SupertrendCore init failed");
      return;
     }

   //--- Warm up: run through enough bars to stabilise
   int warmup = TestAtrPeriod * 3;
   int totalBars = Bars(TestSymbol, Period());
   if(totalBars < warmup + BarsToCheck)
     {
      Print("FAIL: Not enough bars — need " + IntegerToString(warmup + BarsToCheck));
      st.Deinit();
      return;
     }

   //--- Reset and iterate from oldest to newest
   st.ResetState();
   Print("--- Bar-by-bar values (shift=1 from current) ---");
   Print(StringFormat("%-5s  %-12s  %-12s  %-12s  %-8s  %-6s",
                      "Shift", "ATR", "UpperBand", "LowerBand", "Band", "Signal"));

   //--- We iterate from high shift down to 1 to build state properly
   for(int shift = warmup + BarsToCheck; shift >= 1; shift--)
     {
      st.Calculate(shift);
      if(shift <= BarsToCheck)
        {
         string sigStr = (st.GetSignal() == SIGNAL_BUY)  ? "BUY"  :
                         (st.GetSignal() == SIGNAL_SELL) ? "SELL" : "—";
         Print(StringFormat("%-5d  %-12.5f  %-12.5f  %-12.5f  %-12.5f  %-6s",
                            shift,
                            st.GetATRValue(),
                            st.GetUpperBand(),
                            st.GetLowerBand(),
                            st.GetBandValue(),
                            sigStr));
        }
     }

   //--- Summary
   Print("=== Test complete — compare ATR and Band values against TradingView ===");
   Print("Expected tolerance: 0.01% per bar");
   Print("Pass if: no bar exceeds tolerance threshold");
   st.Deinit();
  }
