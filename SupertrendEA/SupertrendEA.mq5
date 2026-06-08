//+------------------------------------------------------------------+
//|  SupertrendEA.mq5 — Main Expert Advisor Orchestrator             |
//|  SupertrendEA_MT5  v1.0.0                                        |
//+------------------------------------------------------------------+
#property copyright   "SupertrendEA_MT5 v1.0.0"
#property link        "https://www.mql5.com"
#property version     "1.00"
#property strict

//--- Include all modules
#include "includes/Logger.mqh"
#include "includes/SupertrendCore.mqh"
#include "includes/RiskManager.mqh"
#include "includes/TradeExecutor.mqh"
#include "includes/AlertManager.mqh"
#include "includes/Dashboard.mqh"

//=== INPUT PARAMETERS ================================================

//--- GROUP: SUPERTREND STRATEGY
input group              "--- Supertrend Parameters ---"
input int                AtrPeriod        = 10;             // ATR Period
input double             AtrMultiplier    = 3.0;            // ATR Multiplier
input ENUM_SOURCE_TYPE   SourceType       = SOURCE_HL2;     // Price Source
input bool               OnCandleClose    = true;           // Trade ONLY on Candle Close

//--- GROUP: VALIDATION SETTINGS
input group              "--- Validation & Compliance ---"
input ENUM_TIMEFRAMES    TradingTimeframe = PERIOD_CURRENT; // Trading Timeframe (e.g. PERIOD_H2)
input string             AllowedInstruments = "";           // Allowed symbols (comma separated, empty = all)

//--- GROUP: TREND CHANGE & OFFSETS
input group              "--- Exit Strategy ---"
input ENUM_EXIT_MODE     ExitMode = EXIT_ON_TREND_CHANGE;   // Exit Strategy (Trend Change vs TP/SL)
input bool               ReverseOnTrendChange = true;       // Close old positions on trend flip
input bool               EnterOnTrendChange   = true;       // Open new positions on trend flip
input int                TrendStartOffsetPoints = 0;        // Offset for initial entry after trend flip

//--- GROUP: LADDERING & BASKET SETTINGS
input group              "--- Laddering & Multi-Entry ---"
input bool               AllowMultipleEntries = true;       // Allow multiple entries in the same trend
input int                EntryOffsetPoints    = 50;         // Entry Offset (Points)
input int                ExitOffsetPoints     = 30;         // Exit Offset (Points)
input ENUM_CLOSE_MODE    CloseMode            = CLOSE_BASKET;// Exit Mode for TP/SL (Single close / Basket close)

//--- CLOSE_SINGLE Mode Parameters
input group              "--- Single Close Mode Parameters ---"
input int                StopLossPoints       = 500;        // SL Points (from entry price)
input int                TakeProfitPoints     = 1000;       // TP Points (from entry price)
input bool               UseTrailingStop      = true;       // Use trailing stop
input int                TrailingPoints       = 300;        // Trailing stop points
input int                TrailingStepPoints   = 50;         // Trailing step points
input bool               UseBreakEven         = true;       // Use break even
input int                BETriggerPoints      = 300;        // Break even trigger points
input int                BEOffsetPoints       = 30;         // Break even offset points

//--- CLOSE_BASKET Mode Parameters
input group              "--- Basket Close Mode Parameters ---"
input int                BasketProfitTargetPoints = 300;    // Basket Profit Target (average Points)
input double             BasketProfitTargetUSD    = 100.0;  // Basket Profit Target (USD, 0=disabled)
input int                BasketStopLossPoints     = 500;    // Basket Stop Loss (average Points)
input double             BasketStopLossUSD        = 200.0;  // Basket Stop Loss (USD, 0=disabled)

//--- GROUP: RISK MANAGEMENT
input group              "--- Risk Management ---"
input ENUM_LOT_SIZE_MODE LotSizeMode      = LOT_FIXED;      // Lot Mode (Fixed, % Balance, % Equity)
input double             FixedLot         = 0.01;           // Fixed Lot
input double             RiskPercent      = 1.0;            // Risk % per Trade
input double             MaxLotSize       = 10.0;           // Absolute Max Lot
input int                MagicNumber      = 123456;         // Magic Number
input int                MaxTradesPerDay  = 10;             // Daily Trade Cap
input int                MaxOpenPositions = 5;              // Max Parallel Positions

//--- GROUP: PROTECTION SWITCHES
input group              "--- Loss Protection (Kill Switches) ---"
input double             MaxDailyLossPct  = 3.0;            // Max Daily Loss %
input double             MaxDrawdownPct   = 10.0;           // Max Drawdown %
input bool               RequireManualReset = false;        // Require EA Restart

//--- GROUP: DASHBOARD & ALERTS
input group              "--- Dashboard & Visuals ---"
input bool               ShowDashboard    = true;           // Display Info Panel
input ENUM_DASHBOARD_CORNER DashCorner    = DASH_TOP_RIGHT; // Panel Location
input bool               ShowArrows       = true;           // Draw Entry Arrows & Tags
input color              BullishColor     = clrLime;        // Bullish Trend Color
input color              BearishColor     = clrRed;         // Bearish Trend Color
input color              ArrowBuyColor    = clrLime;        // Buy Arrow Color
input color              ArrowSellColor   = clrRed;         // Sell Arrow Color
input bool               AlertOnSignal    = true;           // Terminal Audio/Popup
input bool               PushNotification = true;           // Mobile Push Alert
input ENUM_LOG_LEVEL     LogLevel         = LOG_ALL;        // Logger Level

//=== MODULE INSTANCES ================================================

CLogger           g_log;
CSupertrendCore   g_st;
CRiskManager      g_risk;
CTradeExecutor    g_exec;
CAlertManager     g_alert;
CDashboard        g_dash;

//=== STATE ===========================================================

bool              g_eaActive          = true;
bool              g_dailyKillHandled  = false;
double            g_flipPrice         = 0.0;
bool              g_trendConfirmed    = true;
int               g_lastTradedTrend   = TREND_NONE;

//+------------------------------------------------------------------+
//| Expert initialization                                            |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_log.Init(LogLevel);
   g_log.Info("OnInit", "SupertrendEA initialising | symbol=" + _Symbol + " | tf=" + EnumToString(Period()));

   //--- Timeframe validation
   if(TradingTimeframe != PERIOD_CURRENT && Period() != TradingTimeframe)
     {
      g_log.Warn("OnInit", "Timeframe Warning: Chart period (" + EnumToString(Period()) + ") does not match configured TradingTimeframe (" + EnumToString(TradingTimeframe) + ")");
     }

   //--- Instrument validation
   if(StringLen(AllowedInstruments) > 0 && !IsSymbolAllowed(_Symbol))
     {
      g_log.Warn("OnInit", "Instrument Warning: Symbol " + _Symbol + " is not in the allowed basket.");
     }

   //--- Supertrend core engine
   ENUM_TIMEFRAMES tf = (TradingTimeframe == PERIOD_CURRENT) ? Period() : TradingTimeframe;
   if(!g_st.Init(AtrPeriod, AtrMultiplier, SourceType, _Symbol, tf, &g_log))
     {
      g_log.Error("OnInit", "SupertrendCore init failed");
      return INIT_FAILED;
     }

   //--- Risk manager
   if(!g_risk.Init(LotSizeMode, FixedLot, RiskPercent, MaxLotSize,
                   MaxDailyLossPct, MaxDrawdownPct, RequireManualReset,
                   MaxTradesPerDay, MaxOpenPositions, MagicNumber, &g_log))
     {
      g_log.Error("OnInit", "RiskManager init failed");
      return INIT_FAILED;
     }

   //--- Trade executor
   if(!g_exec.Init(MagicNumber, 10, "ST_EA", 5, &g_log))
     {
      g_log.Error("OnInit", "TradeExecutor init failed");
      return INIT_FAILED;
     }

   //--- Alert manager
   g_alert.Init(AlertOnSignal, PushNotification, false, false, true, &g_log);

   //--- Dashboard
   g_dash.Init(ShowDashboard, ShowArrows, DashCorner,
               BullishColor, BearishColor, ArrowBuyColor, ArrowSellColor, &g_log);

   g_log.Info("OnInit", "SupertrendEA initialised successfully");
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| Expert deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   g_st.Deinit();
   g_dash.Deinit();
   g_log.Info("OnDeinit", "SupertrendEA removed | reason=" + IntegerToString(reason));
  }

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   //--- STEP 1: Update peak equity and check drawdown kill switch
   g_risk.UpdateDrawdown();
   if(g_risk.IsDrawdownKillActive())
     {
      if(g_eaActive)
        {
         g_exec.CloseAllPositions();
         g_alert.SendKillSwitchAlert("MAX DRAWDOWN HIT — TRADING PERMANENTLY STOPPED");
         g_eaActive = false;
        }
      UpdateDashboard();
      return;
     }

   //--- STEP 2: Daily loss kill switch
   if(g_risk.CheckDailyLossKill())
     {
      if(!g_dailyKillHandled)
        {
         g_exec.CloseAllPositions();
         g_alert.SendKillSwitchAlert("DAILY LOSS LIMIT HIT — TRADING SUSPENDED FOR TODAY");
         g_dailyKillHandled = true;
        }
      UpdateDashboard();
      return;
     }

   if(!g_eaActive) return;

   //--- STEP 3: Timeframe & symbol safety check
   bool symValid = (StringLen(AllowedInstruments) == 0 || IsSymbolAllowed(_Symbol));
   if(!symValid)
     {
      UpdateDashboard();
      return;
     }

   //--- STEP 4: Calculate Supertrend
   int calcShift = OnCandleClose ? 1 : 0;
   double oldBand = g_st.GetBandValue();
   g_st.Calculate(calcShift);
   int signal = g_st.GetSignal();
   int trend = g_st.GetTrend();

   //--- STEP 5: Manage Exits
   if(ExitMode == EXIT_ON_TP_SL)
     {
      if(CloseMode == CLOSE_BASKET)
        {
         g_exec.ManageBasketExits(trend, BasketProfitTargetPoints, BasketProfitTargetUSD, BasketStopLossPoints, BasketStopLossUSD, ExitOffsetPoints);
        }
      else
        {
         g_exec.ManageTrailingStop(trend, TrailingPoints, TrailingStepPoints);
         g_exec.ManageBreakEven(BETriggerPoints, BEOffsetPoints);
        }
     }

   //--- STEP 6: Reversal signal logic
   bool triggerReversalEntry = false;
   if(signal != SIGNAL_NONE)
     {
      triggerReversalEntry = true;
      g_trendConfirmed = true;
      g_log.Info("OnTick", "Trend flip detected. Reversing positions immediately.");
      if(ReverseOnTrendChange || ExitMode == EXIT_ON_TREND_CHANGE)
        {
         int closeDir = (trend == TREND_BULLISH) ? SIGNAL_SELL : SIGNAL_BUY;
         g_exec.ClosePositions(closeDir);
         g_log.Info("OnTick", "Closed opposite positions on trend flip.");
        }
     }

   //--- STEP 7: Check count and open positions
   int currentTrendPositions = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(!ticket) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (int)PositionGetInteger(POSITION_MAGIC) == MagicNumber)
        {
         ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
         if(trend == TREND_BULLISH && posType == POSITION_TYPE_BUY)
            currentTrendPositions++;
         else if(trend == TREND_BEARISH && posType == POSITION_TYPE_SELL)
            currentTrendPositions++;
        }
     }

   int totalOpenPositions = g_risk.CountOpenPositions();

   if(g_risk.CanOpenTrade())
     {
      bool triggerEntry = false;
      double entryPrice = 0.0;
      
      // Determine if initial entry or ladder entry is needed
      if(currentTrendPositions == 0)
        {
         // Initial Entry
         if(triggerReversalEntry)
           {
            triggerEntry = true;
            entryPrice = (trend == TREND_BULLISH) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
           }
         else if(g_lastTradedTrend != trend && EnterOnTrendChange)
           {
            triggerEntry = true;
            entryPrice = (trend == TREND_BULLISH) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
           }
        }
      else if(AllowMultipleEntries && totalOpenPositions < MaxOpenPositions)
        {
         // Ladder Entry Check (Touch & Go logic)
         if(trend == TREND_BULLISH)
           {
            datetime lastTime = g_exec.GetLastEntryTime(SIGNAL_BUY);
            double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
            double stValue = g_st.GetBandValue();
            
            bool touched = false;
            if(OnCandleClose)
              {
               double low1 = iLow(_Symbol, Period(), 1);
               if(low1 <= stValue + EntryOffsetPoints * _Point) touched = true;
              }
            else
              {
               if(ask <= stValue + EntryOffsetPoints * _Point) touched = true;
              }
              
            if(touched && iTime(_Symbol, Period(), 0) > lastTime)
              {
               triggerEntry = true;
               entryPrice = ask;
              }
           }
         else if(trend == TREND_BEARISH)
           {
            datetime lastTime = g_exec.GetLastEntryTime(SIGNAL_SELL);
            double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
            double stValue = g_st.GetBandValue();
            
            bool touched = false;
            if(OnCandleClose)
              {
               double high1 = iHigh(_Symbol, Period(), 1);
               if(high1 >= stValue - EntryOffsetPoints * _Point) touched = true;
              }
            else
              {
               if(bid >= stValue - EntryOffsetPoints * _Point) touched = true;
              }
              
            if(touched && iTime(_Symbol, Period(), 0) > lastTime)
              {
               triggerEntry = true;
               entryPrice = bid;
              }
           }
        }

      if(triggerEntry)
        {
         int tradeSignal = (trend == TREND_BULLISH) ? SIGNAL_BUY : SIGNAL_SELL;
         
         double sl = 0.0;
         double tp = 0.0;
         
         // Only set SL/TP on entry if CloseMode is CLOSE_SINGLE and ExitMode is EXIT_ON_TP_SL
         if(CloseMode == CLOSE_SINGLE && ExitMode == EXIT_ON_TP_SL)
           {
            sl = g_risk.CalcSLPrice(tradeSignal, entryPrice, StopLossPoints, ExitOffsetPoints);
            tp = g_risk.CalcTPPrice(tradeSignal, entryPrice, TakeProfitPoints, ExitOffsetPoints);
           }
         
         double slDist = (sl > 0) ? MathAbs(entryPrice - sl) : StopLossPoints * _Point;
         double lot = g_risk.CalculateLot(slDist);
         
         int tradeNum = currentTrendPositions + 1;

         if(g_exec.OpenTrade(tradeSignal, lot, sl, tp, (EntryOffsetPoints > 0), EntryOffsetPoints, tradeNum))
           {
            g_risk.IncrementTradeCount();
            g_alert.SendSignalAlert(tradeSignal, entryPrice, 0.0);
            g_lastTradedTrend = trend;
            
            // Draw signal visual tag
            datetime arrTime = iTime(_Symbol, Period(), calcShift);
            double arrPrice = (tradeSignal == SIGNAL_BUY)
                              ? iLow(_Symbol, Period(), calcShift) * 0.9995
                              : iHigh(_Symbol, Period(), calcShift) * 1.0005;
            g_dash.DrawArrow(tradeSignal, arrTime, arrPrice);
            g_dash.DrawTag(tradeSignal, arrTime, arrPrice);
           }
        }
     }

   //--- Draw Supertrend line on chart
   double stValues[];
   int stTrends[];
   g_st.CalculateHistory(stValues, stTrends, 150);
   g_dash.DrawSupertrendLine(stValues, stTrends, 150);

   UpdateDashboard();
  }

//+------------------------------------------------------------------+
//| Update the dashboard with current stats                          |
//+------------------------------------------------------------------+
void UpdateDashboard()
  {
   if(!ShowDashboard) return;
   
   bool symValid = (StringLen(AllowedInstruments) == 0 || IsSymbolAllowed(_Symbol));
   int openCount = g_risk.CountOpenPositions();
   int trend = g_st.GetTrend();
   int openSide = (g_exec.GetLastEntryPrice(SIGNAL_BUY) > 0) ? SIGNAL_BUY : ((g_exec.GetLastEntryPrice(SIGNAL_SELL) > 0) ? SIGNAL_SELL : SIGNAL_NONE);
   
   double nextLadderPrice = 0.0;
   if(openCount > 0 && openCount < MaxOpenPositions)
     {
      nextLadderPrice = g_st.GetBandValue();
     }
     
   string lastTradeStr = "None";
   if(openSide == SIGNAL_BUY)
     {
      double p = g_exec.GetLastEntryPrice(SIGNAL_BUY);
      if(p > 0) lastTradeStr = "BUY @ " + DoubleToString(p, _Digits);
     }
   else if(openSide == SIGNAL_SELL)
     {
      double p = g_exec.GetLastEntryPrice(SIGNAL_SELL);
      if(p > 0) lastTradeStr = "SELL @ " + DoubleToString(p, _Digits);
     }
     
   double pnl = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(!ticket) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (int)PositionGetInteger(POSITION_MAGIC) == MagicNumber)
        {
         ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
         if((trend == TREND_BULLISH && type == POSITION_TYPE_BUY) ||
            (trend == TREND_BEARISH && type == POSITION_TYPE_SELL))
           {
            pnl += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP) + PositionGetDouble(POSITION_COMMISSION);
           }
        }
     }

   g_dash.Update(
      g_eaActive && symValid,
      trend,
      openSide,
      pnl,
      g_risk.GetDailyPnL(),
      g_risk.GetDailyTradeCount(), MaxTradesPerDay,
      g_risk.GetDailyLossPercent(), MaxDailyLossPct,
      g_risk.GetDrawdownPercent(),  MaxDrawdownPct,
      symValid, openCount, nextLadderPrice, lastTradeStr,
      g_trendConfirmed, g_flipPrice, TrendStartOffsetPoints
   );
  }

//+------------------------------------------------------------------+
//| Helper to verify if symbol is in configured allowed basket       |
//+------------------------------------------------------------------+
bool IsSymbolAllowed(string symbol)
  {
   string allowed[];
   int total = StringSplit(AllowedInstruments, ',', allowed);
   for(int i = 0; i < total; i++)
     {
      string sym = allowed[i];
      StringTrimLeft(sym);
      StringTrimRight(sym);
      if(sym == symbol) return true;
     }
   return false;
  }
