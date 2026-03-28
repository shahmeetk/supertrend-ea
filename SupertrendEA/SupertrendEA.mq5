//+------------------------------------------------------------------+
//|  SupertrendEA.mq5 — Main Expert Advisor Orchestrator             |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Architecture: thin orchestrator — all logic in .mqh classes.    |
//|  OnTick() critical path targets < 5ms on M1 MacBook Pro.         |
//|  Zero DLL dependencies — runs on macOS via MetaQuotes Wine MT5.  |
//|                                                                  |
//|  Author:  SupertrendEA Project                                   |
//|  Version: 1.0.0                                                  |
//|  Build:   MT5 3000+                                              |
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
#include "includes/SignalFilter.mqh"
#include "includes/SessionFilter.mqh"
#include "includes/AlertManager.mqh"
#include "includes/Dashboard.mqh"

//=== INPUT PARAMETERS ================================================

//--- GROUP: SUPERTREND CORE
input group              "=== SUPERTREND CORE ==="
input int                AtrPeriod        = 10;             // ATR Period
input double             AtrMultiplier    = 3.0;            // ATR Multiplier
input ENUM_SOURCE_TYPE   SourceType       = SOURCE_OHLC4;   // Source Price
input bool               OnCandleClose    = true;           // Signal on Candle Close Only

//--- GROUP: HTF FILTER
input group              "=== HTF FILTER ==="
input bool               UseHTFFilter     = false;          // Use Higher TF Confirmation
input ENUM_TIMEFRAMES    HTFTimeframe     = PERIOD_H1;      // HTF Timeframe
input int                HTFAtrPeriod     = 10;             // HTF ATR Period
input double             HTFAtrMultiplier = 3.0;            // HTF ATR Multiplier

//--- GROUP: TRADE SETTINGS
input group              "=== TRADE SETTINGS ==="
input int                MagicNumber            = 123456;   // Magic Number
input string             TradeComment           = "ST_EA";  // Trade Comment
input int                MaxSlippagePoints      = 30;       // Max Slippage (points)
input bool               PendingOrderMode       = false;    // Use Pending Orders
input int                PendingOffsetPoints    = 50;       // Pending Order Offset (pts)
input int                PendingExpireCandles   = 3;        // Pending Expire After (bars)
input bool               ReverseOnOppositeSignal = false;   // Reverse on Opposite Signal

//--- GROUP: LOT SIZING
input group              "=== LOT SIZING ==="
input ENUM_LOT_SIZE_MODE LotSizeMode      = LOT_FIXED;     // Lot Size Mode
input double             FixedLot         = 0.01;          // Fixed Lot Size
input double             RiskPercent      = 1.0;           // Risk % per Trade
input double             MaxLotSize       = 10.0;          // Maximum Lot Size

//--- GROUP: STOP LOSS
input group              "=== STOP LOSS ==="
input ENUM_SL_MODE       StopLossMode     = SL_ATR_BASED;  // SL Mode
input double             SLAtrMultiplier  = 1.5;           // SL ATR Multiplier
input int                SLFixedPips      = 50;            // SL Fixed Pips

//--- GROUP: TAKE PROFIT
input group              "=== TAKE PROFIT ==="
input ENUM_TP_MODE       TakeProfitMode   = TP_ATR_BASED;  // TP Mode
input double             TPAtrMultiplier  = 2.0;           // TP ATR Multiplier
input int                TPFixedPips      = 100;           // TP Fixed Pips

//--- GROUP: TRAILING STOP
input group              "=== TRAILING STOP ==="
input bool               UseTrailingStop     = true;              // Enable Trailing Stop
input ENUM_TRAILING_MODE TrailingMode        = TRAIL_SUPERTREND;  // Trailing Mode
input double             TrailingAtrMultiplier = 1.0;             // Trail ATR Multiplier
input int                TrailingFixedPips   = 30;               // Trail Fixed Pips
input int                TrailingStep        = 10;               // Trailing Step (pips)

//--- GROUP: BREAK EVEN
input group              "=== BREAK EVEN ==="
input bool               UseBreakEven         = true;   // Enable Break Even
input int                BreakEvenTriggerPips = 30;     // BE Trigger (pips)
input int                BreakEvenOffsetPips  = 5;      // BE Offset (pips)

//--- GROUP: RISK LIMITS
input group              "=== RISK LIMITS ==="
input double             MaxDailyLossPercent  = 3.0;    // Max Daily Loss %
input double             MaxDrawdownPercent   = 10.0;   // Max Drawdown %
input bool               RequireManualReset   = false;  // Require Manual Restart after Kill
input int                MaxTradesPerDay      = 5;      // Max Trades Per Day
input int                MaxOpenPositions     = 1;      // Max Open Positions

//--- GROUP: EMA FILTER
input group              "=== EMA FILTER ==="
input bool               UseEMAFilter   = true;          // Use EMA Trend Filter
input int                EMAPeriod      = 9;             // EMA Period
input ENUM_EMA_SOURCE    EMASource      = EMA_CLOSE;     // EMA Source
input bool               ShowEMA        = true;          // Show EMA on Chart

//--- GROUP: RSI FILTER
input group              "=== RSI FILTER ==="
input bool               UseRSIFilter   = false;  // Use RSI Filter
input int                RSIPeriod      = 14;     // RSI Period
input int                RSIOverbought  = 70;     // RSI Overbought Level
input int                RSIOversold    = 30;     // RSI Oversold Level

//--- GROUP: VOLATILITY & SPREAD
input group              "=== VOLATILITY & SPREAD ==="
input double             MinATRFilter     = 0.0;   // Minimum ATR Value (0=off)
input int                MaxSpreadPoints  = 50;    // Max Spread (points)

//--- GROUP: SESSION FILTER
input group              "=== SESSION FILTER ==="
input bool               UseLondonSession    = true;   // Trade London Session
input bool               UseNewYorkSession   = true;   // Trade New York Session
input bool               UseTokyoSession     = false;  // Trade Tokyo Session
input bool               UseSydneySession    = false;  // Trade Sydney Session
input bool               UseCustomTimeWindow = false;  // Use Custom Time Window
input int                CustomStartHour     = 8;      // Custom Window Start Hour
input int                CustomStartMinute   = 0;      // Custom Window Start Minute
input int                CustomEndHour       = 20;     // Custom Window End Hour
input int                CustomEndMinute     = 0;      // Custom Window End Minute
input bool               TradeMon            = true;   // Trade Monday
input bool               TradeTue            = true;   // Trade Tuesday
input bool               TradeWed            = true;   // Trade Wednesday
input bool               TradeThu            = true;   // Trade Thursday
input bool               TradeFri            = true;   // Trade Friday

//--- GROUP: ALERTS
input group              "=== ALERTS ==="
input bool               AlertOnSignal     = true;   // Chart Alert on Signal
input bool               PushNotification  = true;   // Push Notification (mobile)
input bool               EmailAlert        = false;  // Email Alert
input bool               SoundAlert        = true;   // Sound Alert
input bool               AlertOnKillSwitch = true;   // Alert on Risk Kill Switch

//--- GROUP: VISUALS
input group              "=== VISUALS ==="
input bool                   ShowDashboard   = true;              // Show Info Panel
input ENUM_DASHBOARD_CORNER  DashboardCorner = DASH_TOP_RIGHT;    // Panel Corner
input bool                   ShowArrows      = true;              // Show Signal Arrows
input color                  BullishColor    = clrLime;           // Bullish Line Color
input color                  BearishColor    = clrRed;            // Bearish Line Color
input color                  ArrowBuyColor   = clrDodgerBlue;     // Buy Arrow Color
input color                  ArrowSellColor  = clrOrangeRed;      // Sell Arrow Color

//--- GROUP: LOGGING
input group              "=== LOGGING ==="
input ENUM_LOG_LEVEL     LogLevel = LOG_ERROR_ONLY;  // Log Level

//=== MODULE INSTANCES ================================================

CLogger           g_log;
CSupertrendCore   g_st;
CHTFSupertrend    g_htf;
CRiskManager      g_risk;
CTradeExecutor    g_exec;
CSignalFilter     g_filter;
CSessionFilter    g_session;
CAlertManager     g_alert;
CDashboard        g_dash;

//=== STATE ===========================================================

datetime          g_lastBarTime       = 0;   // New-bar detection
bool              g_eaActive          = true;
bool              g_dailyKillHandled  = false; // Prevent repeated close on every tick

//+------------------------------------------------------------------+
//| Expert initialization                                            |
//+------------------------------------------------------------------+
int OnInit()
  {
   //--- Logger (first module — others depend on it)
   g_log.Init(LogLevel);
   g_log.Info("OnInit", "SupertrendEA v1.0.0 initialising | symbol=" +
              _Symbol + " | tf=" + EnumToString(Period()));

   //--- Supertrend core engine
   if(!g_st.Init(AtrPeriod, AtrMultiplier, SourceType, _Symbol, Period(), &g_log))
     {
      g_log.Error("OnInit", "SupertrendCore init failed");
      return INIT_FAILED;
     }

   //--- HTF filter (initialises silently if UseHTFFilter=false)
   if(!g_htf.Init(UseHTFFilter, HTFAtrPeriod, HTFAtrMultiplier, SourceType,
                  _Symbol, HTFTimeframe, &g_log))
     {
      g_log.Error("OnInit", "HTF filter init failed");
      return INIT_FAILED;
     }

   //--- Risk manager
   if(!g_risk.Init(LotSizeMode, FixedLot, RiskPercent, MaxLotSize,
                   StopLossMode, SLAtrMultiplier, SLFixedPips,
                   TakeProfitMode, TPAtrMultiplier, TPFixedPips,
                   MaxDailyLossPercent, MaxDrawdownPercent, RequireManualReset,
                   MaxTradesPerDay, MaxOpenPositions, MagicNumber, &g_log))
     {
      g_log.Error("OnInit", "RiskManager init failed");
      return INIT_FAILED;
     }

   //--- Trade executor
   if(!g_exec.Init(MagicNumber, MaxSlippagePoints, TradeComment,
                   PendingOrderMode, PendingOffsetPoints, PendingExpireCandles,
                   ReverseOnOppositeSignal,
                   TrailingMode, TrailingAtrMultiplier, TrailingFixedPips, TrailingStep,
                   UseBreakEven, BreakEvenTriggerPips, BreakEvenOffsetPips, &g_log))
     {
      g_log.Error("OnInit", "TradeExecutor init failed");
      return INIT_FAILED;
     }

   //--- Signal filter
   if(!g_filter.Init(UseEMAFilter, EMAPeriod, EMASource, ShowEMA,
                     UseRSIFilter, RSIPeriod, RSIOverbought, RSIOversold,
                     MinATRFilter, MaxSpreadPoints, &g_log))
     {
      g_log.Error("OnInit", "SignalFilter init failed");
      return INIT_FAILED;
     }

   //--- Session filter
   g_session.Init(UseLondonSession, UseNewYorkSession, UseTokyoSession, UseSydneySession,
                  UseCustomTimeWindow, CustomStartHour, CustomStartMinute,
                  CustomEndHour, CustomEndMinute,
                  TradeMon, TradeTue, TradeWed, TradeThu, TradeFri,
                  &g_log);

   //--- Alert manager
   g_alert.Init(AlertOnSignal, PushNotification, EmailAlert, SoundAlert,
                AlertOnKillSwitch, &g_log);

   //--- Dashboard
   g_dash.Init(ShowDashboard, ShowArrows, DashboardCorner,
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
   g_htf.Deinit();
   g_filter.Deinit();
   g_dash.Deinit();
   g_log.Info("OnDeinit", "SupertrendEA removed | reason=" + IntegerToString(reason));
  }

//+------------------------------------------------------------------+
//| Expert tick function — critical path, target < 5ms              |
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

   //--- STEP 2: Daily loss kill switch — act only on first trigger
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

   //--- STEP 3: Manage open position (trailing + break-even) — every tick
   if(UseTrailingStop)
      g_exec.ManageTrailingStop(g_st.GetATRValue(), g_st.GetBandValue());
   if(UseBreakEven)
      g_exec.ManageBreakEven();

   //--- STEP 4: Pending order expiry check on new bar
   bool isNewBar = CheckNewBar();
   if(isNewBar)
      g_exec.CheckPendingExpiry();

   //--- STEP 5: Signal evaluation
   //--- If OnCandleClose=true, only process on new bar; otherwise every tick
   bool doProcess = OnCandleClose ? isNewBar : true;
   if(!doProcess)
     {
      UpdateDashboard();
      return;
     }

   //--- STEP 6: Calculate Supertrend (shift=1 for candle close, =0 for tick)
   int calcShift = OnCandleClose ? 1 : 0;
   g_st.Calculate(calcShift);
   int signal = g_st.GetSignal();

   if(signal == SIGNAL_NONE)
     {
      UpdateDashboard();
      return;
     }

   //--- STEP 7: Session gate
   if(!g_session.IsTradingAllowed())
     {
      UpdateDashboard();
      return;
     }

   //--- STEP 8: HTF confirmation
   if(!g_htf.Confirms(signal))
     {
      UpdateDashboard();
      return;
     }

   //--- STEP 9: Handle opposite signal on existing position
   int openSide = g_exec.GetOpenPositionSide();
   if(openSide != SIGNAL_NONE && openSide != signal)
     {
      //--- Cancel any pending in opposite direction
      g_exec.CancelPendingOnOpposite(signal);

      if(ReverseOnOppositeSignal)
        {
         //--- Close existing, then open new below
         g_exec.ClosePosition();
         g_log.Info("OnTick", "Reversed position | newSignal=" + IntegerToString(signal));
        }
      else
        {
         //--- Just close, don't open new
         g_exec.ClosePosition();
         UpdateDashboard();
         return;
        }
     }
   else if(openSide == signal)
     {
      //--- Same direction already open — anti-duplicate guard
      g_log.Info("OnTick", "Signal ignored — position already open in same direction");
      UpdateDashboard();
      return;
     }

   //--- STEP 10: Signal filters (EMA, RSI, ATR volatility)
   if(!g_filter.PassesAllFilters(signal, g_st.GetATRValue()))
     {
      UpdateDashboard();
      return;
     }

   //--- STEP 11: Risk gate (daily cap, position cap)
   if(!g_risk.CanOpenTrade())
     {
      UpdateDashboard();
      return;
     }

   //--- STEP 12: Spread check at execution time
   if(!g_filter.PassesSpreadFilter())
     {
      UpdateDashboard();
      return;
     }

   //--- STEP 13: Calculate lot + SL + TP
   double entryPrice = (signal == SIGNAL_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                                               : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = g_risk.CalcSLPrice(signal, entryPrice,
                                  g_st.GetATRValue(), g_st.GetBandValue());
   double slDist = MathAbs(entryPrice - sl);
   double lot    = g_risk.CalculateLot(slDist);
   double tp     = g_risk.CalcTPPrice(signal, entryPrice, g_st.GetATRValue());

   //--- STEP 14: Execute trade
   if(g_exec.OpenTrade(signal, lot, sl, tp))
     {
      g_risk.IncrementTradeCount();
      g_alert.SendSignalAlert(signal, entryPrice, g_st.GetATRValue());

      //--- Draw signal arrow at confirmed bar
      datetime arrTime = iTime(_Symbol, Period(), calcShift);
      double   arrPrice = (signal == SIGNAL_BUY)
                          ? iLow(_Symbol, Period(), calcShift) * 0.9995
                          : iHigh(_Symbol, Period(), calcShift) * 1.0005;
      g_dash.DrawArrow(signal, arrTime, arrPrice);
     }

   UpdateDashboard();
  }

//+------------------------------------------------------------------+
//| New bar detector — returns true on first tick of each candle     |
//+------------------------------------------------------------------+
bool CheckNewBar()
  {
   datetime currentBar = iTime(_Symbol, Period(), 0);
   if(currentBar != g_lastBarTime)
     {
      g_lastBarTime = currentBar;
      return true;
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Consolidate dashboard data and update panel                      |
//+------------------------------------------------------------------+
void UpdateDashboard()
  {
   if(!ShowDashboard) return;

   int openSide = g_exec.GetOpenPositionSide();
   double entryPrice = 0.0, pnl = 0.0;

   if(openSide != SIGNAL_NONE)
     {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(!t) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == MagicNumber)
           {
            entryPrice = PositionGetDouble(POSITION_PRICE_OPEN);
            pnl        = PositionGetDouble(POSITION_PROFIT);
            break;
           }
        }
     }

   g_dash.Update(
      g_eaActive && !g_risk.IsTradingSuspended(),
      g_st.GetTrend(),
      g_st.GetATRValue(),
      openSide, entryPrice, pnl,
      0.0,   // dailyPnl — simplified (full impl tracks via account history)
      g_risk.GetDailyTradeCount(), MaxTradesPerDay,
      g_risk.GetDailyLossPercent(), MaxDailyLossPercent,
      g_risk.GetDrawdownPercent(),  MaxDrawdownPercent,
      g_risk.IsDailyKillActive(),
      g_risk.IsDrawdownKillActive()
   );
  }
//+------------------------------------------------------------------+
