//+------------------------------------------------------------------+
//|                                              RSI_Basket_EA.mq5   |
//|                                  Copyright 2026, Meet Shah       |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, Meet Shah"
#property link      "https://www.mql5.com"
#property version   "1.00"
#property description "RSI Basket Grid EA for Silver - Mean Reversion Strategy"

#include <Trade\Trade.mqh>
#include <Trade\SymbolInfo.mqh>
#include <Trade\PositionInfo.mqh>
#include <Trade\AccountInfo.mqh>
#include <ChartObjects\ChartObjectsTxtControls.mqh>

enum ENUM_TRADE_DIR {
   DIR_BOTH,      // Both Directions
   DIR_BUY,       // Only Buy
   DIR_SELL       // Only Sell
};

enum ENUM_START_MODE {
   START_SIGNAL,  // Wait for RSI Signal
   START_IMMEDIATE// Start Immediately
};

enum ENUM_TP_LOGIC {
   TP_BASKET,     // Basket Close
   TP_INDIVIDUAL, // Individual TP
   TP_BOTH        // Both
};

enum ENUM_DASH_CORNER {
   DASH_LEFT_UPPER,
   DASH_RIGHT_UPPER,
   DASH_LEFT_LOWER,
   DASH_RIGHT_LOWER
};

//--- === [1] Identity & Risk ===
input group "=== [1] Identity & Risk ==="
input string      StrategyName               = "RSI-Basket-Silver";
input long        UniqueMagicNumber          = 789456;
input string      LicenseKey                 = "";
input bool        EnableLicence              = false;
input double      MaxDrawdownUSD             = 5000;
input bool        CloseAllOnMaxDD            = false;

//--- === [2] RSI Grid Execution ===
input group "=== [2] RSI Grid Execution ==="
input ENUM_TRADE_DIR AllowedTradeDirection   = DIR_BOTH;
input ENUM_START_MODE EntryMode              = START_SIGNAL;
input int         RSI_Period                 = 14;
input ENUM_TIMEFRAMES RSI_Timeframe          = PERIOD_CURRENT;
input double      Sell_RSI_Level_1           = 75.0;
input double      Buy_RSI_Level_1            = 25.0;
input double      StepIncrementPercent       = 5.0;
input string      LotSequence                = "0.05,0.10,0.15,0.20,0.25";
input int         MaxGridOrdersPerSide       = 5;
input double      Sell_BasketClose_RSI       = 40.0;
input double      Buy_BasketClose_RSI        = 60.0;
input double      MinBasketProfitUSD         = 40.0;
input bool        EnableAutoLotSizing        = false;
input double      AutoLotRiskPercent         = 1.0;

//--- === [3] Profit & Exit ===
input group "=== [3] Profit & Exit ==="
input ENUM_TP_LOGIC TakeProfitLogic          = TP_BASKET;
input int         IndividualTP_Points        = 0;
input bool        EnableTrailingStop         = false;
input int         TrailStartPoints           = 500;
input int         TrailStepPoints            = 100;
input bool        EnableLossLimit            = false;
input int         LossLimitPoints            = 10000;
input bool        EnablePartialClose         = false;
input double      PartialClosePercent        = 50.0;
input double      PartialCloseTriggerPercent = 0.5;

//--- === [4] Entry Filters ===
input group "=== [4] Entry Filters ==="
input int         CooldownSeconds            = 300;
input bool        ApplyTimeFilter            = false;
input string      StartTime                  = "08:00";
input string      StopTime                   = "20:00";
input bool        EnableSessionAware         = false;
input bool        TradeAsian                 = true;
input bool        TradeLondon                = true;
input bool        TradeNewYork               = true;

//--- === [5] Trend & Signal ===
input group "=== [5] Trend & Signal ==="
input bool        EnableTrendFilter_MA       = true;
input int         MA_Period                  = 100;
input bool        EnableRSI_Divergence       = false;
input bool        EnableMultiTF_RSI          = false;
input ENUM_TIMEFRAMES MTF_RSI_Timeframe      = PERIOD_H4;
input bool        EnableATR_Adaptation       = false;
input int         ATR_Period                 = 14;

//--- === [6] Dashboard & UI ===
input group "=== [6] Dashboard & UI ==="
input bool        EnableDashboard            = true;
input ENUM_DASH_CORNER DashboardCorner       = DASH_LEFT_UPPER;
input color       ThemeColor                 = clrSilver;
input bool        AutoDetectTheme            = true;
input bool        ShowRSIValue               = true;
input bool        ShowBasketPnL              = true;
input bool        ShowGridLevels             = true;
input bool        DrawRSILines               = true;

// Global Objects
CTrade         m_trade;
CSymbolInfo    m_symbol;
CPositionInfo  m_position;
CAccountInfo   m_account;

// Indicators Handles
int            m_rsi_handle;
int            m_ma_handle;
int            m_mtf_rsi_handle;
int            m_atr_handle;

// Buffers
double         m_rsi_buffer[];
double         m_ma_buffer[];
double         m_mtf_rsi_buffer[];
double         m_atr_buffer[];

// Global Variables
double         m_lot_array[];
bool           m_dd_breached = false;
datetime       m_last_buy_close = 0;
datetime       m_last_sell_close = 0;
int            m_consecutive_losses = 0;
datetime       m_equity_pause_until = 0;
double         m_average_atr = 0.0;
bool           m_buy_levels_filled[20];
bool           m_sell_levels_filled[20];

// UI Labels
CChartObjectRectLabel m_dash_bg;
CChartObjectLabel     m_dash_txt[8];

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   if(!ValidateLicence()) {
      Alert("Licence Validation Failed.");
      return INIT_FAILED;
   }

   m_symbol.Name(Symbol());
   RefreshRates();

   if(!ParseLotString(LotSequence, m_lot_array)) {
      Print("Invalid Lot Sequence format.");
      return INIT_PARAMETERS_INCORRECT;
   }

   m_rsi_handle = iRSI(Symbol(), RSI_Timeframe, RSI_Period, PRICE_CLOSE);
   if(m_rsi_handle == INVALID_HANDLE) return INIT_FAILED;
   ArraySetAsSeries(m_rsi_buffer, true);

   if(EnableTrendFilter_MA) {
      m_ma_handle = iMA(Symbol(), PERIOD_CURRENT, MA_Period, 0, MODE_SMA, PRICE_CLOSE);
      if(m_ma_handle == INVALID_HANDLE) return INIT_FAILED;
      ArraySetAsSeries(m_ma_buffer, true);
   }

   if(EnableMultiTF_RSI) {
      m_mtf_rsi_handle = iRSI(Symbol(), MTF_RSI_Timeframe, RSI_Period, PRICE_CLOSE);
      if(m_mtf_rsi_handle == INVALID_HANDLE) return INIT_FAILED;
      ArraySetAsSeries(m_mtf_rsi_buffer, true);
   }

   if(EnableATR_Adaptation) {
      m_atr_handle = iATR(Symbol(), PERIOD_CURRENT, ATR_Period);
      if(m_atr_handle == INVALID_HANDLE) return INIT_FAILED;
      ArraySetAsSeries(m_atr_buffer, true);
   }

   if(MaxGridOrdersPerSide > 20) {
      Print("MaxGridOrdersPerSide cannot be greater than 20.");
      return INIT_PARAMETERS_INCORRECT;
   }

   m_trade.SetExpertMagicNumber(UniqueMagicNumber);
   m_trade.SetMarginMode();

   ZeroMemory(m_buy_levels_filled);
   ZeroMemory(m_sell_levels_filled);

   if(EnableDashboard) CreateDashboard();

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(m_rsi_handle);
   if(EnableTrendFilter_MA) IndicatorRelease(m_ma_handle);
   if(EnableMultiTF_RSI) IndicatorRelease(m_mtf_rsi_handle);
   if(EnableATR_Adaptation) IndicatorRelease(m_atr_handle);
   CleanDashboard();
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   if(!RefreshRates()) return;

   CheckEquityProtection();

   // Only proceed if not in emergency drawdown and not in equity pause
   if(!m_dd_breached && TimeCurrent() > m_equity_pause_until) {
      ManageBuyBasket();
      ManageSellBasket();
   }

   if(EnableTrailingStop) ManageTrailingStop();

   if(EnableDashboard) UpdateDashboard();
}

//+------------------------------------------------------------------+
//| Refresh Rates                                                    |
//+------------------------------------------------------------------+
bool RefreshRates()
{
   return m_symbol.RefreshRates();
}

//+------------------------------------------------------------------+
//| Licence Validation                                               |
//+------------------------------------------------------------------+
bool ValidateLicence()
{
   if(!EnableLicence) return true;
   if(MQLInfoInteger(MQL_TESTER)) return true;
   if(LicenseKey == "") return false;
   return true;
}

//+------------------------------------------------------------------+
//| Parse Lot String                                                 |
//+------------------------------------------------------------------+
bool ParseLotString(string sequence, double &out_array[])
{
   string parts[];
   int count = StringSplit(sequence, ',', parts);
   if(count == 0) return false;

   ArrayResize(out_array, count);
   for(int i = 0; i < count; i++) {
      out_array[i] = StringToDouble(parts[i]);
      if(out_array[i] <= 0) return false;
   }
   return true;
}

//+------------------------------------------------------------------+
//| Get Lot For Level                                                |
//+------------------------------------------------------------------+
double GetLotForLevel(int levelIndex)
{
   if(EnableAutoLotSizing) {
      double riskAmount = m_account.Balance() * (AutoLotRiskPercent / 100.0);
      double stopDistance = (IndividualTP_Points > 0) ? IndividualTP_Points : 500; // approximation if stop not set
      double lot = riskAmount / (stopDistance * m_symbol.TickValue());
      return NormalizeLot(lot);
   } else {
      int maxIndex = ArraySize(m_lot_array) - 1;
      int idx = MathMin(levelIndex, maxIndex);
      return NormalizeLot(m_lot_array[idx]);
   }
}

double NormalizeLot(double lot) 
{
   double min_lot = m_symbol.LotsMin();
   double max_lot = m_symbol.LotsMax();
   double step_lot = m_symbol.LotsStep();
   if(step_lot <= 0) return lot; 
   double steps = MathRound(lot / step_lot);
   double norm_lot = steps * step_lot;
   if(norm_lot < min_lot) norm_lot = min_lot;
   if(norm_lot > max_lot) norm_lot = max_lot;
   return NormalizeDouble(norm_lot, 2);
}

//+------------------------------------------------------------------+
//| Check Equity & Drawdown Protection                               |
//+------------------------------------------------------------------+
void CheckEquityProtection()
{
   double current_dd = m_account.Balance() - m_account.Equity();
   if(current_dd > MaxDrawdownUSD) {
       if(!m_dd_breached) {
           SendAlert("Max Drawdown Hit! Trading suspended.");
           if(CloseAllOnMaxDD) CloseBasket(DIR_BOTH);
       }
       m_dd_breached = true;
   } else {
       m_dd_breached = false; 
   }
}

//+------------------------------------------------------------------+
//| Time & Session Filters                                           |
//+------------------------------------------------------------------+
bool IsTradingTimeAllowed()
{
   if(!ApplyTimeFilter && !EnableSessionAware) return true;
   
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);

   if(ApplyTimeFilter) {
      int current_mins = dt.hour * 60 + dt.min;
      string st_parts[]; StringSplit(StartTime, ':', st_parts);
      string sp_parts[]; StringSplit(StopTime, ':', sp_parts);
      int st_mins = (int)StringToInteger(st_parts[0])*60 + (int)StringToInteger(st_parts[1]);
      int sp_mins = (int)StringToInteger(sp_parts[0])*60 + (int)StringToInteger(sp_parts[1]);

      if(st_mins < sp_mins) {
         if(current_mins < st_mins || current_mins >= sp_mins) return false;
      } else {
         if(current_mins >= sp_mins && current_mins < st_mins) return false;
      }
   }

   if(EnableSessionAware) {
      int h = dt.hour;
      bool isAsian = (h >= 0 && h < 8);
      bool isLondon = (h >= 8 && h < 16);
      bool isNewYork = (h >= 13 && h < 21);

      bool active = false;
      if(isAsian && TradeAsian) active = true;
      if(isLondon && TradeLondon) active = true;
      if(isNewYork && TradeNewYork) active = true;

      if(!active) return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Trend & MTF Filter Check                                         |
//+------------------------------------------------------------------+
bool CheckTrendFilter(ENUM_TRADE_DIR dir)
{
   if(!EnableTrendFilter_MA) return true;
   if(CopyBuffer(m_ma_handle, 0, 0, 2, m_ma_buffer) < 2) return false;

   double ma_current = m_ma_buffer[0];
   double ma_previous = m_ma_buffer[1];

   // Mean-reversion trend filter:
   // Buy only if the overall trend is UP (MA is sloping up)
   // Sell only if the overall trend is DOWN (MA is sloping down)
   if(dir == DIR_BUY && ma_current < ma_previous) return false; 
   if(dir == DIR_SELL && ma_current > ma_previous) return false; 
   
   return true;
}

bool CheckMultiTFRSI(ENUM_TRADE_DIR dir)
{
   if(!EnableMultiTF_RSI) return true;
   if(CopyBuffer(m_mtf_rsi_handle, 0, 0, 1, m_mtf_rsi_buffer) < 1) return false;

   double mtf_rsi = m_mtf_rsi_buffer[0];
   if(dir == DIR_BUY && mtf_rsi > 50.0) return false; // Assume Buy needs MTF RSI < 50 or Oversold
   if(dir == DIR_SELL && mtf_rsi < 50.0) return false; // Assume Sell needs MTF RSI > 50 or Overbought
   return true;
}

bool DetectDivergence(ENUM_TRADE_DIR dir)
{
   if(!EnableRSI_Divergence) return true;
   // Simplified divergence check: compares current RSI and price with 10 bars ago
   if(CopyBuffer(m_rsi_handle, 0, 0, 10, m_rsi_buffer) < 10) return false;
   
   double pCurrent = iClose(Symbol(), PERIOD_CURRENT, 0);
   double pOld = iClose(Symbol(), PERIOD_CURRENT, 9);
   double rCurrent = m_rsi_buffer[0];
   double rOld = m_rsi_buffer[9];

   if(dir == DIR_BUY) {
      if(pCurrent < pOld && rCurrent > rOld) return true; // Bullish div
   } else {
      if(pCurrent > pOld && rCurrent < rOld) return true; // Bearish div
   }
   return false;
}

//+------------------------------------------------------------------+
//| Dynamic Step Calculation                                         |
//+------------------------------------------------------------------+
double CalculateDynamicStep()
{
   if(!EnableATR_Adaptation) return StepIncrementPercent;
   if(CopyBuffer(m_atr_handle, 0, 0, 20, m_atr_buffer) < 20) return StepIncrementPercent;
   
   double current_atr = m_atr_buffer[0];
   double sum = 0;
   for(int i=0; i<20; i++) sum += m_atr_buffer[i];
   double avg_atr = sum / 20.0;

   if(avg_atr == 0) return StepIncrementPercent;

   double dynamicStep = StepIncrementPercent * (current_atr / avg_atr);
   return dynamicStep;
}

//+------------------------------------------------------------------+
//| Basket Management - BUY                                          |
//+------------------------------------------------------------------+
void ManageBuyBasket()
{
   if(AllowedTradeDirection == DIR_SELL) return;

   int count = GetPositionCount(POSITION_TYPE_BUY);
   if(count == 0) {
      ZeroMemory(m_buy_levels_filled);
   }
   
   // 1. Check Basket Close Condition
   if(count > 0) {
      if(CopyBuffer(m_rsi_handle, 0, 0, 1, m_rsi_buffer) > 0) {
         double currentRSI = m_rsi_buffer[0];
         if(currentRSI >= Buy_BasketClose_RSI) {
            double pnl = CalculateBasketPnL(POSITION_TYPE_BUY);
            if(pnl >= MinBasketProfitUSD) {
               CloseBasket(DIR_BUY);
               ZeroMemory(m_buy_levels_filled);
               m_last_buy_close = TimeCurrent();
               return; // Basket closed, wait for next cycle
            }
         }
      }
   }

   // 2. Check Cooldown & Time Filters
   if(TimeCurrent() - m_last_buy_close < CooldownSeconds) return;
   if(!IsTradingTimeAllowed()) return;

   // 3. Grid Entry Check
   int next_level = -1;
   for(int i = 0; i < MaxGridOrdersPerSide; i++) {
      if(!m_buy_levels_filled[i]) {
         next_level = i;
         break;
      }
   }

   if(next_level != -1) {
      if(CopyBuffer(m_rsi_handle, 0, 0, 1, m_rsi_buffer) < 1) return;
      double currentRSI = m_rsi_buffer[0];
      
      double dynamicStep = CalculateDynamicStep();
      double targetLevel = Buy_RSI_Level_1 - (next_level * dynamicStep);
      targetLevel = MathMax(targetLevel, 0.0);

      bool signal = false;
      if(currentRSI <= targetLevel) {
         if(next_level == 0) {
            // First entry checks
            if(EntryMode == START_IMMEDIATE) signal = true;
            else {
               if(CheckTrendFilter(DIR_BUY) && CheckMultiTFRSI(DIR_BUY) && DetectDivergence(DIR_BUY)) {
                  signal = true;
               }
            }
         } else {
            // Subsequent grid entries only require RSI threshold
            signal = true;
         }
      }

      if(signal) {
         datetime current_bar = iTime(Symbol(), PERIOD_CURRENT, 0);
         static datetime last_buy_entry_bar = 0;
         if(last_buy_entry_bar != current_bar) {
            OpenPosition(POSITION_TYPE_BUY, next_level, targetLevel, currentRSI);
            m_buy_levels_filled[next_level] = true;
            last_buy_entry_bar = current_bar;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Basket Management - SELL                                         |
//+------------------------------------------------------------------+
void ManageSellBasket()
{
   if(AllowedTradeDirection == DIR_BUY) return;

   int count = GetPositionCount(POSITION_TYPE_SELL);
   if(count == 0) {
      ZeroMemory(m_sell_levels_filled);
   }
   
   // 1. Check Basket Close Condition
   if(count > 0) {
      if(CopyBuffer(m_rsi_handle, 0, 0, 1, m_rsi_buffer) > 0) {
         double currentRSI = m_rsi_buffer[0];
         if(currentRSI <= Sell_BasketClose_RSI) {
            double pnl = CalculateBasketPnL(POSITION_TYPE_SELL);
            if(pnl >= MinBasketProfitUSD) {
               CloseBasket(DIR_SELL);
               ZeroMemory(m_sell_levels_filled);
               m_last_sell_close = TimeCurrent();
               return; // Basket closed, wait for next cycle
            }
         }
      }
   }

   // 2. Check Cooldown & Time Filters
   if(TimeCurrent() - m_last_sell_close < CooldownSeconds) return;
   if(!IsTradingTimeAllowed()) return;

   // 3. Grid Entry Check
   int next_level = -1;
   for(int i = 0; i < MaxGridOrdersPerSide; i++) {
      if(!m_sell_levels_filled[i]) {
         next_level = i;
         break;
      }
   }

   if(next_level != -1) {
      if(CopyBuffer(m_rsi_handle, 0, 0, 1, m_rsi_buffer) < 1) return;
      double currentRSI = m_rsi_buffer[0];
      
      double dynamicStep = CalculateDynamicStep();
      double targetLevel = Sell_RSI_Level_1 + (next_level * dynamicStep);
      targetLevel = MathMin(targetLevel, 100.0);

      bool signal = false;
      if(currentRSI >= targetLevel) {
         if(next_level == 0) {
            // First entry checks
            if(EntryMode == START_IMMEDIATE) signal = true;
            else {
               if(CheckTrendFilter(DIR_SELL) && CheckMultiTFRSI(DIR_SELL) && DetectDivergence(DIR_SELL)) {
                  signal = true;
               }
            }
         } else {
            signal = true;
         }
      }

      if(signal) {
         datetime current_bar = iTime(Symbol(), PERIOD_CURRENT, 0);
         static datetime last_sell_entry_bar = 0;
         if(last_sell_entry_bar != current_bar) {
            OpenPosition(POSITION_TYPE_SELL, next_level, targetLevel, currentRSI);
            m_sell_levels_filled[next_level] = true;
            last_sell_entry_bar = current_bar;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Get Position Count                                               |
//+------------------------------------------------------------------+
int GetPositionCount(ENUM_POSITION_TYPE type)
{
   int count = 0;
   for(int i = 0; i < PositionsTotal(); i++) {
      if(m_position.SelectByIndex(i)) {
         if(m_position.Symbol() == Symbol() && m_position.Magic() == UniqueMagicNumber && m_position.PositionType() == type) {
            count++;
         }
      }
   }
   return count;
}

//+------------------------------------------------------------------+
//| Calculate Basket PnL                                             |
//+------------------------------------------------------------------+
double CalculateBasketPnL(ENUM_POSITION_TYPE type)
{
   double pnl = 0;
   for(int i = 0; i < PositionsTotal(); i++) {
      if(m_position.SelectByIndex(i)) {
         if(m_position.Symbol() == Symbol() && m_position.Magic() == UniqueMagicNumber && m_position.PositionType() == type) {
            pnl += m_position.Profit() + m_position.Swap() + m_position.Commission();
         }
      }
   }
   return pnl;
}

//+------------------------------------------------------------------+
//| Open Position (Guardrail Enforced)                               |
//+------------------------------------------------------------------+
void OpenPosition(ENUM_POSITION_TYPE type, int levelIndex, double targetRSI, double actualRSI)
{
   double lot = GetLotForLevel(levelIndex);
   
   double price = (type == POSITION_TYPE_BUY) ? m_symbol.Ask() : m_symbol.Bid();

   // Volume Guardrail
   double min_volume = SymbolInfoDouble(Symbol(), SYMBOL_VOLUME_MIN);
   double max_volume = SymbolInfoDouble(Symbol(), SYMBOL_VOLUME_MAX);
   if(lot < min_volume || lot > max_volume) return;

   // Margin Guardrail
   ENUM_ORDER_TYPE order_type = (type == POSITION_TYPE_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   double margin;
   if(!OrderCalcMargin(order_type, Symbol(), lot, price, margin)) return;
   if(margin > m_account.FreeMargin()) {
      LogMessage("Insufficient margin for order.");
      return;
   }
   double sl = 0, tp = 0;

   if(IndividualTP_Points > 0) {
      if(type == POSITION_TYPE_BUY) tp = price + IndividualTP_Points * m_symbol.Point();
      else tp = price - IndividualTP_Points * m_symbol.Point();
   }

   // Adjust Stop Levels to prevent FreezeLevel/StopLevel errors
   int stop_level = (int)SymbolInfoInteger(Symbol(), SYMBOL_TRADE_STOPS_LEVEL);
   int freeze_level = (int)SymbolInfoInteger(Symbol(), SYMBOL_TRADE_FREEZE_LEVEL);
   double min_dist = (MathMax(stop_level, freeze_level) + m_symbol.Spread() + 2) * m_symbol.Point();

   if(tp != 0) {
      if(type == POSITION_TYPE_BUY && (tp - price) < min_dist) tp = price + min_dist;
      if(type == POSITION_TYPE_SELL && (price - tp) < min_dist) tp = price - min_dist;
   }

   string dirStr = (type == POSITION_TYPE_BUY) ? "BUY" : "SELL";
   string comment = StringFormat("%s-%d-%.2f-%d", dirStr, (int)targetRSI, actualRSI, levelIndex + 1);
   
   if(type == POSITION_TYPE_BUY) {
      m_trade.Buy(lot, Symbol(), price, sl, tp, comment);
   } else {
      m_trade.Sell(lot, Symbol(), price, sl, tp, comment);
   }
}

bool ClosePositionWithComment(ulong ticket, string comment)
{
   if(!PositionSelectByTicket(ticket)) return false;
   
   MqlTradeRequest request;
   MqlTradeResult result;
   ZeroMemory(request);
   ZeroMemory(result);
   
   request.action = TRADE_ACTION_DEAL;
   request.position = ticket;
   request.symbol = PositionGetString(POSITION_SYMBOL);
   request.volume = PositionGetDouble(POSITION_VOLUME);
   request.deviation = 10;
   request.price = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? SymbolInfoDouble(request.symbol, SYMBOL_BID) : SymbolInfoDouble(request.symbol, SYMBOL_ASK);
   request.type = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
   request.magic = UniqueMagicNumber;
   request.comment = comment;
   
   return OrderSend(request, result);
}

//+------------------------------------------------------------------+
//| Close Basket                                                     |
//+------------------------------------------------------------------+
void CloseBasket(ENUM_TRADE_DIR dir)
{
   for(int i = PositionsTotal() - 1; i >= 0; i--) {
      if(m_position.SelectByIndex(i)) {
         if(m_position.Symbol() == Symbol() && m_position.Magic() == UniqueMagicNumber) {
            if(dir == DIR_BOTH || 
              (dir == DIR_BUY && m_position.PositionType() == POSITION_TYPE_BUY) ||
              (dir == DIR_SELL && m_position.PositionType() == POSITION_TYPE_SELL)) 
            {
               string closeComment = "CLOSE-" + m_position.Comment();
               ClosePositionWithComment(m_position.Ticket(), closeComment);
            }
         }
      }
   }
   SendAlert("Basket Closed Successfully.");
}

//+------------------------------------------------------------------+
//| Manage Trailing Stop                                             |
//+------------------------------------------------------------------+
void ManageTrailingStop()
{
   if(!EnableTrailingStop) return;
   
   for(int i = PositionsTotal() - 1; i >= 0; i--) {
      if(m_position.SelectByIndex(i) && m_position.Symbol() == Symbol() && m_position.Magic() == UniqueMagicNumber) {
         double point = m_symbol.Point();
         double current_price = (m_position.PositionType() == POSITION_TYPE_BUY) ? m_symbol.Bid() : m_symbol.Ask();
         double new_sl = 0;

         if(m_position.PositionType() == POSITION_TYPE_BUY) {
            if(current_price > m_position.PriceOpen() + TrailStartPoints * point) {
               new_sl = current_price - TrailStepPoints * point;
               if(new_sl > m_position.StopLoss() && new_sl > m_position.PriceOpen()) {
                  m_trade.PositionModify(m_position.Ticket(), new_sl, m_position.TakeProfit());
               }
            }
         } else {
            if(current_price < m_position.PriceOpen() - TrailStartPoints * point) {
               new_sl = current_price + TrailStepPoints * point;
               if((m_position.StopLoss() == 0 || new_sl < m_position.StopLoss()) && new_sl < m_position.PriceOpen()) {
                  m_trade.PositionModify(m_position.Ticket(), new_sl, m_position.TakeProfit());
               }
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Alerts & Logging                                                 |
//+------------------------------------------------------------------+
void SendAlert(string msg)
{
   Print(msg);
   // SendNotification(msg); // Enable if mobile push is configured
}

void LogMessage(string msg)
{
   Print(StrategyName, ": ", msg);
}

//+------------------------------------------------------------------+
//| Dashboard UI                                                     |
//+------------------------------------------------------------------+
void CreateDashboard()
{
   int x = 10, y = 20;
   if(DashboardCorner == DASH_RIGHT_UPPER) { x = 200; y = 20; }
   
   m_dash_bg.Create(0, "GSP_HUD_BG", 0, x, y, 350, 180);
   m_dash_bg.BackColor(clrWhite);
   if(AutoDetectTheme) {
      color bg = (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
      uchar r = (uchar)(bg & 0xFF);
      uchar g = (uchar)((bg >> 8) & 0xFF);
      uchar b = (uchar)((bg >> 16) & 0xFF);
      if((r + g + b) < 300) {
         m_dash_bg.BackColor(clrDarkSlateGray);
      } else {
         m_dash_bg.BackColor(clrWhite);
      }
   }

   for(int i=0; i<8; i++) {
      m_dash_txt[i].Create(0, "GSP_HUD_TXT_"+IntegerToString(i), 0, x+10, y+10 + (i*20));
      m_dash_txt[i].Color(ThemeColor);
      m_dash_txt[i].Font("Consolas");
      m_dash_txt[i].FontSize(10);
   }
}

void UpdateDashboard()
{
   if(!EnableDashboard) return;

   double rsi = 0;
   double rsi_prev = 0;
   if(CopyBuffer(m_rsi_handle, 0, 0, 2, m_rsi_buffer) >= 2) {
      rsi = m_rsi_buffer[0];
      rsi_prev = m_rsi_buffer[1];
   }

   int buyCount = GetPositionCount(POSITION_TYPE_BUY);
   int sellCount = GetPositionCount(POSITION_TYPE_SELL);
   double pnlBuy = CalculateBasketPnL(POSITION_TYPE_BUY);
   double pnlSell = CalculateBasketPnL(POSITION_TYPE_SELL);
   double totalPnl = pnlBuy + pnlSell;

   // Calculate next levels
   double dynamicStep = CalculateDynamicStep();
   
   string buyNextStr = "MAXED";
   if(buyCount < MaxGridOrdersPerSide) {
      double nextBuyRSI = Buy_RSI_Level_1 - (buyCount * dynamicStep);
      buyNextStr = StringFormat("%.2f", MathMax(nextBuyRSI, 0.0));
   }
   
   string sellNextStr = "MAXED";
   if(sellCount < MaxGridOrdersPerSide) {
      double nextSellRSI = Sell_RSI_Level_1 + (sellCount * dynamicStep);
      sellNextStr = StringFormat("%.2f", MathMin(nextSellRSI, 100.0));
   }

   // RSI Trend
   string rsiTrend = "■ FLAT";
   color rsiColor = clrLightGray;
   if(rsi > rsi_prev) { rsiTrend = "▲ UP"; rsiColor = clrLime; }
   else if(rsi < rsi_prev) { rsiTrend = "▼ DOWN"; rsiColor = clrRed; }

   m_dash_txt[0].Description(StrategyName + " EA v1.1");
   m_dash_txt[0].Color(ThemeColor);

   m_dash_txt[1].Description(StringFormat("RSI (14): %.2f (%s)", rsi, rsiTrend));
   m_dash_txt[1].Color(rsiColor);

   m_dash_txt[2].Description("Next BUY Lvl: " + buyNextStr);
   m_dash_txt[2].Color(clrLime);

   m_dash_txt[3].Description("Next SELL Lvl: " + sellNextStr);
   m_dash_txt[3].Color(clrRed);

   m_dash_txt[4].Description(StringFormat("BUY Exit: RSI >= %.2f (PnL: $%.2f / $%.2f)", Buy_BasketClose_RSI, pnlBuy, MinBasketProfitUSD));
   m_dash_txt[4].Color((buyCount > 0) ? (pnlBuy >= MinBasketProfitUSD ? clrLime : clrYellow) : clrDarkGray);

   m_dash_txt[5].Description(StringFormat("SELL Exit: RSI <= %.2f (PnL: $%.2f / $%.2f)", Sell_BasketClose_RSI, pnlSell, MinBasketProfitUSD));
   m_dash_txt[5].Color((sellCount > 0) ? (pnlSell >= MinBasketProfitUSD ? clrLime : clrYellow) : clrDarkGray);

   m_dash_txt[6].Description(StringFormat("Total P&L: $%.2f", totalPnl));
   m_dash_txt[6].Color((totalPnl >= 0) ? clrLime : clrRed);

   m_dash_txt[7].Description(StringFormat("Equity: $%.2f | DD: $%.2f", m_account.Equity(), (m_account.Balance() - m_account.Equity())));
   m_dash_txt[7].Color(ThemeColor);

   ChartRedraw();
}

void CleanDashboard()
{
   ObjectDelete(0, "GSP_HUD_BG");
   for(int i=0; i<8; i++) ObjectDelete(0, "GSP_HUD_TXT_"+IntegerToString(i));
   ChartRedraw();
}
