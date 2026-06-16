//+------------------------------------------------------------------+
//|                                                SupertrendEA.mq5 |
//|                                                        Meet Shah |
//|                                      https://www.metatrader5.com |
//+------------------------------------------------------------------+
#property copyright "Meet Shah"
#property link      "https://www.metatrader5.com"
#property version   "1.00"
#property description "Supertrend Multi-Entry Laddering EA"

#include "includes/Constants.mqh"
#include "includes/Logger.mqh"
#include "includes/SupertrendCore.mqh"
#include "includes/RiskManager.mqh"
#include "includes/TradeExecutor.mqh"
#include "includes/Dashboard.mqh"

//--- === [1] Identity & Risk ===
input group "=== [1] Identity & Risk ==="
input string               StrategyName         = "ST-Ladder";      // Strategy Name
input long                 UniqueMagicNumber    = 456789;           // Unique Magic Number
input string               LicenseKey           = "";               // Licence Key
input bool                 EnableLicence        = false;            // Enable Licence
input double               MaxDrawdownUSD       = 5000.0;           // Max Drawdown ($)
input bool                 CloseAllOnMaxDD      = false;            // Close All on Max DD
input int                  MaxSpreadPoints      = 50;               // Max Spread (Points)

//--- === [2] Supertrend Config ===
input group "=== [2] Supertrend Config ==="
input int                  ST_Period            = 10;               // ST ATR Period
input double               ST_Multiplier        = 3.0;              // ST Multiplier
input ENUM_TIMEFRAMES      ST_Timeframe         = PERIOD_CURRENT;   // ST Timeframe
input bool                 EnableMultiTF        = false;            // Enable Multi-TF Conf
input ENUM_TIMEFRAMES      HTF_Timeframe        = PERIOD_H4;        // Higher Timeframe
input ENUM_ENTRY_CONFIRMATION EntryConf         = ENTRY_CANDLE_CLOSE; // Entry Confirmation
input bool                 DrawSupertrend       = true;             // Draw ST on Chart
input color                BullishColor         = clrLime;          // Bullish Line Color
input color                BearishColor         = clrRed;           // Bearish Line Color
input int                  LineThickness        = 2;                // Line Thickness

//--- === [3] Multi-Entry Laddering ===
input group "=== [3] Multi-Entry Laddering ==="
input bool                 EnableLaddering      = true;             // Enable Laddering
input int                  MaxLadderEntries     = 5;                // Max Ladder Entries
input int                  RetestTolPoints      = 50;               // Retest Tolerance (Points)
input ENUM_BOUNCE_CONFIRMATION BounceConf       = BOUNCE_CANDLE_CLOSE; // Bounce Confirmation
input int                  MinBarsBetween       = 3;                // Min Bars Between Entries
input int                  MinDistBetween       = 100;              // Min Dist Between Entries
input ENUM_LADDER_LOT_MODE LadderLotMode        = LOT_FIXED;        // Ladder Lot Mode
input double               FixedLotSize         = 0.05;             // Fixed Lot Size
input string               LotSequence          = "0.05,0.08,0.10,0.15,0.20"; // Lot Sequence
input double               MartingaleMult       = 1.5;              // Martingale Multiplier
input double               AutoRiskPercent      = 1.0;              // Auto Risk (%)

//--- === [4] Profit & Exit ===
input group "=== [4] Profit & Exit ==="
input ENUM_TP_LOGIC        TPLogic              = TP_TREND_CHANGE;  // Take Profit Logic
input int                  FixedTP_Points       = 0;                // Fixed TP (Points)
input double               BasketTP_USD         = 0.0;              // Basket TP ($)
input double               BasketTP_Percent     = 0.0;              // Basket TP (%)
input bool                 EnableTrailing       = false;            // Enable Trailing Stop
input int                  TrailStartPoints     = 500;              // Trailing Start (Points)
input int                  TrailStepPoints      = 100;              // Trailing Step (Points)
input bool                 EnableBreakeven      = false;            // Enable Breakeven
input int                  BreakevenTrigger     = 300;              // Breakeven Trigger (Points)
input int                  BreakevenOffset      = 10;               // Breakeven Offset (Points)
input ENUM_SL_MODE         SLMode               = SL_NONE;          // Stop Loss Mode
input int                  FixedSL_Points       = 0;                // Fixed SL (Points)
input double               ATRSL_Multiplier     = 1.5;              // ATR SL Multiplier

//--- === [5] Entry Filters ===
input group "=== [5] Entry Filters ==="
input ENUM_START_MODE      StartMode            = START_IMMEDIATELY; // First Trade Mode
input bool                 AutoReverseOnFlip    = true;             // Auto-Reverse on Flip
input int                  CooldownBars         = 0;                // Cooldown After Flip (Bars)
input bool                 EnableTimeFilter     = false;            // Enable Time Filter
input string               StartTime            = "08:00";          // Start Time
input string               StopTime             = "20:00";          // Stop Time
input bool                 EnableSession        = false;            // Enable Session Filter
input ENUM_SESSION_FILTER  PreferredSession     = SESSION_ALL;      // Preferred Session
input bool                 CloseBeforeWknd      = false;            // Close Before Weekend
input string               FridayCloseTime      = "20:00";          // Friday Close Time

//--- === [6] Trend & Signal Filters ===
input group "=== [6] Trend & Signal Filters ==="
input bool                 EnableMATrend        = false;            // Enable MA Filter
input int                  MAPeriod             = 200;              // MA Period
input bool                 EnableADX            = false;            // Enable ADX Filter
input int                  ADXPeriod            = 14;               // ADX Period
input double               ADXThreshold         = 25.0;             // ADX Threshold
input bool                 EnableVolume         = false;            // Enable Volume Filter
input double               VolumeMultiplier     = 1.5;              // Volume Multiplier

//--- === [7] Dashboard & UI ===
input group "=== [7] Dashboard & UI ==="
input bool                 EnableDashboard      = true;             // Enable Dashboard
input ENUM_BASE_CORNER     DashboardCorner      = CORNER_LEFT_UPPER;// Dashboard Corner
input color                ThemeColor           = clrDodgerBlue;    // Theme Color
input bool                 AutoDetectTheme      = true;             // Auto Detect Theme
input bool                 ShowCurrentTrend     = true;             // Show Current Trend
input bool                 ShowSTValue          = true;             // Show ST Value
input bool                 ShowNextEntryCalc    = true;             // Show Next Entry Calc
input bool                 ShowLadderCount      = true;             // Show Ladder Count
input bool                 ShowBasketPnL        = true;             // Show Basket PnL
input bool                 ShowATRValue         = true;             // Show ATR Value
input bool                 ShowSpread           = true;             // Show Spread

// Global Pointers
CLogger           *g_logger;
CSupertrendCore   *g_st_core;
CRiskManager      *g_risk;
CTradeExecutor    *g_executor;
CDashboard        *g_dashboard;

datetime          g_last_bar_time = 0;
datetime          g_last_flip_time = 0;
bool              g_mid_candle_acted = false; // Prevent repeated mid-candle flips on same bar

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_logger = new CLogger(StrategyName, true);
   
   if(EnableLicence && LicenseKey == "")
     {
      g_logger.Error("Licence key is empty. Halting.");
      return INIT_FAILED;
     }
     
   g_st_core = new CSupertrendCore(_Symbol, ST_Timeframe, ST_Period, ST_Multiplier, 
                                   DrawSupertrend, BullishColor, BearishColor, LineThickness, StrategyName, g_logger);
   if(!g_st_core.Init()) return INIT_FAILED;
   g_st_core.CalculateHistorical(500); // Pre-calculate
   
   g_risk = new CRiskManager(MaxDrawdownUSD, CloseAllOnMaxDD, LadderLotMode, FixedLotSize, LotSequence, MartingaleMult, AutoRiskPercent,
                             SLMode, FixedSL_Points, ATRSL_Multiplier, g_logger);
                             
   g_executor = new CTradeExecutor(UniqueMagicNumber, MaxLadderEntries, RetestTolPoints, MinBarsBetween, MinDistBetween, BounceConf,
                                   TPLogic, FixedTP_Points, BasketTP_USD, BasketTP_Percent,
                                   EnableTrailing, TrailStartPoints, TrailStepPoints, EnableBreakeven, BreakevenTrigger, BreakevenOffset,
                                   g_risk, g_logger);
                                   
   g_dashboard = new CDashboard(EnableDashboard, DashboardCorner, ThemeColor, AutoDetectTheme,
                                ShowCurrentTrend, ShowSTValue, ShowNextEntryCalc, ShowLadderCount,
                                ShowBasketPnL, ShowATRValue, ShowSpread, StrategyName);
   g_dashboard.Init();
   
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   delete g_dashboard;
   delete g_executor;
   delete g_risk;
   delete g_st_core;
   delete g_logger;
  }

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   // Check pre-conditions (Spread)
   int spread = (int)SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   
   // Handle new bar
   datetime current_time = iTime(_Symbol, PERIOD_CURRENT, 0);
   bool is_new_bar = false;
   if(current_time != g_last_bar_time)
     {
      is_new_bar = true;
      g_last_bar_time = current_time;
      g_mid_candle_acted = false; // Reset on new bar
      
      // Calculate ST on new bar
      int shift = (EntryConf == ENTRY_CANDLE_CLOSE) ? 1 : 0;
      if(g_st_core.CalculateCurrentBar(shift))
        {
         ENUM_TREND_DIRECTION current_trend = g_st_core.GetCurrentTrend();
         ENUM_TREND_DIRECTION prev_trend = g_st_core.GetPreviousTrend();
         double st_val = g_st_core.GetCurrentSTValue();
         
         double atr_val = 0;
         double atr_buf[];
         if(CopyBuffer(iATR(_Symbol, ST_Timeframe, ST_Period), 0, 1, 1, atr_buf) > 0) atr_val = atr_buf[0];
         
         // Flip detection
         if(prev_trend != TREND_NONE && current_trend != prev_trend)
           {
            g_logger.Info("Trend Flipped!");
            g_last_flip_time = current_time;
            
            // Close old
            g_executor.CloseAllByDirection(prev_trend);
            g_executor.ResetLadderState();
            
            // Open new
            if(AutoReverseOnFlip && spread <= MaxSpreadPoints)
              {
               g_executor.OpenInitialEntry(current_trend, st_val, atr_val);
              }
           }
         else
           {
            // Retest & Ladder Logic
            if(EnableLaddering && spread <= MaxSpreadPoints && current_trend != TREND_NONE)
              {
               // Cooldown check
               int bars_since_flip = iBarShift(_Symbol, PERIOD_CURRENT, g_last_flip_time);
               if(bars_since_flip >= CooldownBars)
                 {
                  double prev_st_val = g_st_core.GetPreviousSTValue();
                  g_executor.CheckRetestAndLadder(current_trend, st_val, prev_st_val, atr_val);
                 }
              }
           }
        }
     }
   
   //--- Mid-candle trend flip detection (tick-level) ---
   if(EntryConf == ENTRY_MID_CANDLE && !is_new_bar && !g_mid_candle_acted)
     {
      ENUM_TREND_DIRECTION flip_trend = TREND_NONE;
      double flip_st_value = 0.0;
      
      if(g_st_core.CheckMidCandleFlip(flip_trend, flip_st_value))
        {
         ENUM_TREND_DIRECTION old_trend = g_st_core.GetCurrentTrend();
         g_logger.Info("Mid-candle trend flip detected! Closing " + 
                       ((old_trend == TREND_BULLISH) ? "BUY" : "SELL") + " positions.");
         
         g_executor.CloseAllByDirection(old_trend);
         g_executor.ResetLadderState();
         
         g_st_core.CalculateCurrentBar(0);
         g_last_flip_time = current_time;
         
         if(AutoReverseOnFlip && spread <= MaxSpreadPoints)
           {
            double atr_val = 0;
            double atr_buf[];
            if(CopyBuffer(iATR(_Symbol, ST_Timeframe, ST_Period), 0, 0, 1, atr_buf) > 0) atr_val = atr_buf[0];
            g_executor.OpenInitialEntry(flip_trend, flip_st_value, atr_val);
           }
         
         g_mid_candle_acted = true;
        }
     }
     
   //--- Initial Trade Immediately Check ---
   static bool initial_checked = false;
   if(!initial_checked)
     {
      initial_checked = true;
      if(StartMode == START_IMMEDIATELY && g_executor.GetPositionsCount() == 0)
        {
         ENUM_TREND_DIRECTION current_trend = g_st_core.GetCurrentTrend();
         if(current_trend != TREND_NONE)
           {
            double st_val = g_st_core.GetCurrentSTValue();
            double atr_val = 0;
            double atr_buf[];
            if(CopyBuffer(iATR(_Symbol, ST_Timeframe, ST_Period), 0, 1, 1, atr_buf) > 0) atr_val = atr_buf[0];
            
            g_logger.Info("Starting immediately: opening first trade in " + 
                          ((current_trend == TREND_BULLISH) ? "BUY" : "SELL") + " direction.");
            g_executor.OpenInitialEntry(current_trend, st_val, atr_val);
           }
        }
     }
      
    // Manage Positions on every tick for Trailing / TP
   ENUM_TREND_DIRECTION curr = g_st_core.GetCurrentTrend();
   g_executor.ManageExistingPositions(curr);
   
   // Max Drawdown Check
   double pnl = g_executor.GetBasketPnL();
   if(g_risk.CheckMaxDrawdown(pnl))
     {
      g_executor.CloseAllByDirection(TREND_BULLISH);
      g_executor.CloseAllByDirection(TREND_BEARISH);
     }
     
   // Update Dashboard
   if(EnableDashboard)
     {
      double atr_val = 0;
      double atr_buf[];
      if(CopyBuffer(iATR(_Symbol, ST_Timeframe, ST_Period), 0, 0, 1, atr_buf) > 0) atr_val = atr_buf[0];
      
      g_dashboard.Update(g_st_core.GetCurrentTrend(), g_st_core.GetCurrentSTValue(), g_executor.GetTrendStartPrice(),
                         atr_val, spread, g_executor.GetLadderCount(), MaxLadderEntries, pnl, g_executor.GetPositionsCount(),
                         g_executor.GetTotalVolume(), g_executor.GetAvgEntryPrice(), AccountInfoDouble(ACCOUNT_EQUITY));
     }
  }
//+------------------------------------------------------------------+
