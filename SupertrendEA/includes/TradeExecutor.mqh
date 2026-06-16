//+------------------------------------------------------------------+
//|                                                TradeExecutor.mqh |
//|                                                        Meet Shah |
//|                                      https://www.metatrader5.com |
//+------------------------------------------------------------------+
#property copyright "Meet Shah"
#property link      "https://www.metatrader5.com"
#property version   "1.00"

#include <Trade/Trade.mqh>
#include <Trade/PositionInfo.mqh>
#include <Trade/SymbolInfo.mqh>
#include "Constants.mqh"
#include "Logger.mqh"
#include "RiskManager.mqh"

//+------------------------------------------------------------------+
//| CTradeExecutor class                                             |
//+------------------------------------------------------------------+
class CTradeExecutor
  {
private:
   CTrade            m_trade;
   CPositionInfo     m_position;
   CSymbolInfo       m_symbol_info;
   
   CRiskManager      *m_risk;
   CLogger           *m_logger;
   
   long              m_magic;
   int               m_max_ladder;
   int               m_retest_tol_pts;
   int               m_min_bars_between;
   int               m_min_dist_pts;
   ENUM_BOUNCE_CONFIRMATION m_bounce_mode;
   
   ENUM_TP_LOGIC     m_tp_logic;
   int               m_fixed_tp_pts;
   double            m_basket_tp_usd;
   double            m_basket_tp_pct;
   
   bool              m_trail_enabled;
   int               m_trail_start;
   int               m_trail_step;
   
   bool              m_be_enabled;
   int               m_be_trigger;
   int               m_be_offset;
   
   int               m_ladder_count;
   datetime          m_last_entry_time;
   double            m_last_entry_price;
   double            m_trend_start_price;
   int               m_consecutive_losses;
   
   bool              ExecuteOrderWithRetries(ENUM_ORDER_TYPE type, double vol, double price, double sl, double tp, string comment="");
   bool              ClosePositionWithComment(ulong ticket, string comment);
   int               BarsSinceLastEntry();
   bool              IsBounceConfirmed(ENUM_TREND_DIRECTION dir, double st_value, double prev_st_value);

public:
                     CTradeExecutor(long magic, int max_ladder, int retest_tol, int min_bars, int min_dist, ENUM_BOUNCE_CONFIRMATION bounce,
                                    ENUM_TP_LOGIC tp_logic, int fixed_tp, double b_tp_usd, double b_tp_pct,
                                    bool trail, int trail_start, int trail_step, bool be, int be_trigger, int be_offset,
                                    CRiskManager *risk, CLogger *logger);
                    ~CTradeExecutor();

   double            CloseAllByDirection(ENUM_TREND_DIRECTION dir);
   void              ResetLadderState();
   bool              OpenInitialEntry(ENUM_TREND_DIRECTION dir, double st_value, double current_atr);
   bool              CheckRetestAndLadder(ENUM_TREND_DIRECTION dir, double st_value, double prev_st_value, double current_atr);
   void              ManageExistingPositions(ENUM_TREND_DIRECTION dir);
   
   int               GetLadderCount() const { return m_ladder_count; }
   int               GetConsecutiveLosses() const { return m_consecutive_losses; }
   double            GetBasketPnL();
   int               GetPositionsCount();
   double            GetAvgEntryPrice();
   double            GetTotalVolume();
   double            GetTrendStartPrice() const { return m_trend_start_price; }
   datetime          GetLastEntryTime() const { return m_last_entry_time; }
   double            GetLastEntryPrice() const { return m_last_entry_price; }
  };

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CTradeExecutor::CTradeExecutor(long magic, int max_ladder, int retest_tol, int min_bars, int min_dist, ENUM_BOUNCE_CONFIRMATION bounce,
                               ENUM_TP_LOGIC tp_logic, int fixed_tp, double b_tp_usd, double b_tp_pct,
                               bool trail, int trail_start, int trail_step, bool be, int be_trigger, int be_offset,
                               CRiskManager *risk, CLogger *logger)
  {
   m_magic = magic;
   m_max_ladder = max_ladder;
   m_retest_tol_pts = retest_tol;
   m_min_bars_between = min_bars;
   m_min_dist_pts = min_dist;
   m_bounce_mode = bounce;
   
   m_tp_logic = tp_logic;
   m_fixed_tp_pts = fixed_tp;
   m_basket_tp_usd = b_tp_usd;
   m_basket_tp_pct = b_tp_pct;
   
   m_trail_enabled = trail;
   m_trail_start = trail_start;
   m_trail_step = trail_step;
   
   m_be_enabled = be;
   m_be_trigger = be_trigger;
   m_be_offset = be_offset;
   
   m_risk = risk;
   m_logger = logger;
   
   m_symbol_info.Name(_Symbol);
   m_trade.SetExpertMagicNumber(m_magic);
   
   ResetLadderState();
   m_consecutive_losses = 0;
  }

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CTradeExecutor::~CTradeExecutor()
  {
  }

//+------------------------------------------------------------------+
//| Reset Ladder State                                               |
//+------------------------------------------------------------------+
void CTradeExecutor::ResetLadderState()
  {
   m_ladder_count = 0;
   m_last_entry_time = 0;
   m_last_entry_price = 0.0;
   m_trend_start_price = 0.0;
  }

//+------------------------------------------------------------------+
//| Execute Order with Retries                                       |
//+------------------------------------------------------------------+
bool CTradeExecutor::ExecuteOrderWithRetries(ENUM_ORDER_TYPE type, double vol, double price, double sl, double tp, string comment="")
  {
   int retries = 3;
   for(int i=0; i<retries; i++)
     {
      bool res = false;
      if(type == ORDER_TYPE_BUY)
         res = m_trade.Buy(vol, _Symbol, price, sl, tp, comment);
      else if(type == ORDER_TYPE_SELL)
         res = m_trade.Sell(vol, _Symbol, price, sl, tp, comment);
         
      if(res)
        {
         m_logger.Info("Order executed successfully. Ticket: " + IntegerToString(m_trade.ResultOrder()));
         return true;
        }
      else
        {
         m_logger.Error("Order execution failed. Code: " + IntegerToString(m_trade.ResultRetcode()) + ". Retrying...");
         Sleep(500);
        }
     }
   m_logger.Error("Order failed after " + IntegerToString(retries) + " retries.");
   return false;
  }

//+------------------------------------------------------------------+
//| Close all by direction                                           |
//+------------------------------------------------------------------+
double CTradeExecutor::CloseAllByDirection(ENUM_TREND_DIRECTION dir)
  {
   double total_pnl = 0.0;
   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      if(m_position.SelectByIndex(i))
        {
         if(m_position.Symbol() == _Symbol && m_position.Magic() == m_magic)
           {
            bool match = false;
            if(dir == TREND_BULLISH && m_position.PositionType() == POSITION_TYPE_BUY) match = true;
            if(dir == TREND_BEARISH && m_position.PositionType() == POSITION_TYPE_SELL) match = true;
            
            if(match)
              {
               double pos_pnl = m_position.Profit() + m_position.Swap() + m_position.Commission();
               total_pnl += pos_pnl;
               
               // Build close comment: close-buy-1@ClosePrice(PL:+/-value)
               // Extract direction and trade number from open comment (e.g. "buy-1-4450.00")
               string open_comment = m_position.Comment();
               string dir_num = "";
               // Split at second '-' to get "buy-1"
               int first_dash = StringFind(open_comment, "-");
               if(first_dash >= 0)
                 {
                  int second_dash = StringFind(open_comment, "-", first_dash + 1);
                  if(second_dash >= 0)
                     dir_num = StringSubstr(open_comment, 0, second_dash);
                  else
                     dir_num = open_comment;
                 }
               else
                 {
                  dir_num = open_comment;
                 }
               
               // Get actual close price
               double close_price = (m_position.PositionType() == POSITION_TYPE_BUY) ? 
                                     SymbolInfoDouble(_Symbol, SYMBOL_BID) : 
                                     SymbolInfoDouble(_Symbol, SYMBOL_ASK);
               
               // Format: close-buy-1@4460.50(PL:+10.50) or close-sell-2@4350.00(PL:-5.20)
               string pnl_sign = (pos_pnl >= 0) ? "+" : "";
               string close_comment = "close-" + dir_num + "@" 
                                    + DoubleToString(close_price, _Digits) 
                                    + "(PL:" + pnl_sign + DoubleToString(pos_pnl, 2) + ")";
               
               if(!ClosePositionWithComment(m_position.Ticket(), close_comment))
                 {
                  m_logger.Error("Failed to close position " + IntegerToString(m_position.Ticket()));
                 }
              }
           }
        }
     }
   
   if(total_pnl < 0 && dir != TREND_NONE) m_consecutive_losses++;
   else if(total_pnl > 0 && dir != TREND_NONE) m_consecutive_losses = 0;
   
   return total_pnl;
  }

//+------------------------------------------------------------------+
//| Open Initial Entry                                               |
//+------------------------------------------------------------------+
bool CTradeExecutor::OpenInitialEntry(ENUM_TREND_DIRECTION dir, double st_value, double current_atr)
  {
   if(m_ladder_count >= m_max_ladder) return false;
   
   double entry_price = (dir == TREND_BULLISH) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = m_risk.CalculateStopLoss(dir, entry_price, st_value, current_atr);
   double tp = 0.0;
   
   if(m_tp_logic == TP_FIXED || m_tp_logic == TP_COMBINED)
     {
      if(m_fixed_tp_pts > 0)
        {
         if(dir == TREND_BULLISH) tp = entry_price + (m_fixed_tp_pts * _Point);
         else if(dir == TREND_BEARISH) tp = entry_price - (m_fixed_tp_pts * _Point);
        }
     }
     
   double lot = m_risk.GetLotForLevel(m_ladder_count, entry_price, sl);
   
   ENUM_ORDER_TYPE otype = (dir == TREND_BULLISH) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   string dir_str = (dir == TREND_BULLISH) ? "buy" : "sell";
   string comment = dir_str + "-" + IntegerToString(m_ladder_count+1) + "-" + DoubleToString(entry_price, _Digits);
   
   if(ExecuteOrderWithRetries(otype, lot, entry_price, sl, tp, comment))
     {
      if(m_ladder_count == 0) m_trend_start_price = entry_price;
      m_ladder_count++;
      m_last_entry_time = iTime(_Symbol, PERIOD_CURRENT, 0);
      m_last_entry_price = entry_price;
      return true;
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Bars since last entry                                            |
//+------------------------------------------------------------------+
int CTradeExecutor::BarsSinceLastEntry()
  {
   if(m_last_entry_time == 0) return 999999;
   int shift = iBarShift(_Symbol, PERIOD_CURRENT, m_last_entry_time);
   return shift;
  }

//+------------------------------------------------------------------+
//| Is Bounce Confirmed                                              |
//+------------------------------------------------------------------+
bool CTradeExecutor::IsBounceConfirmed(ENUM_TREND_DIRECTION dir, double st_value, double prev_st_value)
  {
   double candleClose = iClose(_Symbol, PERIOD_CURRENT, 1);
   if(m_bounce_mode == BOUNCE_CANDLE_CLOSE)
     {
      if(dir == TREND_BULLISH && candleClose > st_value) return true;
      if(dir == TREND_BEARISH && candleClose < st_value) return true;
     }
   else if(m_bounce_mode == BOUNCE_WICK_TOUCH_NEXT_CANDLE)
     {
      if(dir == TREND_BULLISH && candleClose > st_value) return true;
      if(dir == TREND_BEARISH && candleClose < st_value) return true;
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Check Retest and Ladder                                          |
//+------------------------------------------------------------------+
bool CTradeExecutor::CheckRetestAndLadder(ENUM_TREND_DIRECTION dir, double st_value, double prev_st_value, double current_atr)
  {
   if(m_ladder_count >= m_max_ladder) return false;
   
   double current_price = (dir == TREND_BULLISH) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   
   if(m_ladder_count > 0)
     {
      if(BarsSinceLastEntry() < m_min_bars_between) return false;
      if(MathAbs(current_price - m_last_entry_price) < m_min_dist_pts * _Point) return false;
     }
     
   double tolerance = m_retest_tol_pts * _Point;
   
   bool retest_triggered = false;
   if(m_bounce_mode == BOUNCE_CANDLE_CLOSE)
     {
      double candleLow = iLow(_Symbol, PERIOD_CURRENT, 1);
      double candleHigh = iHigh(_Symbol, PERIOD_CURRENT, 1);
      if(dir == TREND_BULLISH && candleLow <= st_value + tolerance)
         retest_triggered = true;
      else if(dir == TREND_BEARISH && candleHigh >= st_value - tolerance)
         retest_triggered = true;
     }
   else if(m_bounce_mode == BOUNCE_WICK_TOUCH_NEXT_CANDLE)
     {
      double prevLow = iLow(_Symbol, PERIOD_CURRENT, 2);
      double prevHigh = iHigh(_Symbol, PERIOD_CURRENT, 2);
      if(dir == TREND_BULLISH && prevLow <= prev_st_value + tolerance)
         retest_triggered = true;
      else if(dir == TREND_BEARISH && prevHigh >= prev_st_value - tolerance)
         retest_triggered = true;
     }
     
   if(retest_triggered && IsBounceConfirmed(dir, st_value, prev_st_value))
     {
      m_logger.Info("Retest & Bounce confirmed. Opening entry #" + IntegerToString(m_ladder_count+1));
      return OpenInitialEntry(dir, st_value, current_atr);
     }
     
   return false;
  }

//+------------------------------------------------------------------+
//| Manage Existing Positions (TP, Trailing, BE)                     |
//+------------------------------------------------------------------+
void CTradeExecutor::ManageExistingPositions(ENUM_TREND_DIRECTION dir)
  {
   if(GetPositionsCount() == 0) return;
   
   // Check Basket TP
   if(m_tp_logic == TP_BASKET || m_tp_logic == TP_COMBINED)
     {
      double basket_pnl = GetBasketPnL();
      bool target_reached = false;
      if(m_basket_tp_usd > 0 && basket_pnl >= m_basket_tp_usd) target_reached = true;
      if(m_basket_tp_pct > 0)
        {
         double bal = AccountInfoDouble(ACCOUNT_BALANCE);
         if(basket_pnl >= bal * (m_basket_tp_pct / 100.0)) target_reached = true;
        }
      if(target_reached)
        {
         m_logger.Info("Basket TP reached. Closing positions.");
         CloseAllByDirection(dir);
         ResetLadderState();
         return;
        }
     }
     
   // Trailing and BE
   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      if(m_position.SelectByIndex(i))
        {
         if(m_position.Symbol() == _Symbol && m_position.Magic() == m_magic)
           {
            double pos_price = m_position.PriceOpen();
            double sl = m_position.StopLoss();
            double tp = m_position.TakeProfit();
            long type = m_position.PositionType();
            
            double current_price = (type == POSITION_TYPE_BUY) ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
            
            // Breakeven
            if(m_be_enabled && m_be_trigger > 0)
              {
               if(type == POSITION_TYPE_BUY)
                 {
                  if(current_price - pos_price >= m_be_trigger * _Point)
                    {
                     double new_sl = pos_price + m_be_offset * _Point;
                     if(sl < new_sl || sl == 0)
                        m_trade.PositionModify(m_position.Ticket(), new_sl, tp);
                    }
                 }
               else
                 {
                  if(pos_price - current_price >= m_be_trigger * _Point)
                    {
                     double new_sl = pos_price - m_be_offset * _Point;
                     if(sl > new_sl || sl == 0)
                        m_trade.PositionModify(m_position.Ticket(), new_sl, tp);
                    }
                 }
              }
              
            // Trailing Stop
            if(m_trail_enabled && m_trail_start > 0 && m_trail_step > 0)
              {
               if(type == POSITION_TYPE_BUY)
                 {
                  if(current_price - pos_price >= m_trail_start * _Point)
                    {
                     double new_sl = current_price - m_trail_start * _Point;
                     // round to step
                     new_sl = MathFloor(new_sl / (m_trail_step*_Point)) * (m_trail_step*_Point);
                     if(sl < new_sl || sl == 0)
                        m_trade.PositionModify(m_position.Ticket(), new_sl, tp);
                    }
                 }
               else
                 {
                  if(pos_price - current_price >= m_trail_start * _Point)
                    {
                     double new_sl = current_price + m_trail_start * _Point;
                     new_sl = MathCeil(new_sl / (m_trail_step*_Point)) * (m_trail_step*_Point);
                     if(sl > new_sl || sl == 0)
                        m_trade.PositionModify(m_position.Ticket(), new_sl, tp);
                    }
                 }
              }
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| Get Basket PnL                                                   |
//+------------------------------------------------------------------+
double CTradeExecutor::GetBasketPnL()
  {
   double pnl = 0.0;
   for(int i=0; i<PositionsTotal(); i++)
     {
      if(m_position.SelectByIndex(i))
        {
         if(m_position.Symbol() == _Symbol && m_position.Magic() == m_magic)
           {
            pnl += m_position.Profit() + m_position.Swap() + m_position.Commission();
           }
        }
     }
   return pnl;
  }

//+------------------------------------------------------------------+
//| Get Positions Count                                              |
//+------------------------------------------------------------------+
int CTradeExecutor::GetPositionsCount()
  {
   int count = 0;
   for(int i=0; i<PositionsTotal(); i++)
     {
      if(m_position.SelectByIndex(i))
        {
         if(m_position.Symbol() == _Symbol && m_position.Magic() == m_magic)
            count++;
        }
     }
   return count;
  }

//+------------------------------------------------------------------+
//| Get Average Entry Price                                          |
//+------------------------------------------------------------------+
double CTradeExecutor::GetAvgEntryPrice()
  {
   double sum_vol = 0;
   double sum_val = 0;
   for(int i=0; i<PositionsTotal(); i++)
     {
      if(m_position.SelectByIndex(i))
        {
         if(m_position.Symbol() == _Symbol && m_position.Magic() == m_magic)
           {
            double vol = m_position.Volume();
            sum_vol += vol;
            sum_val += (vol * m_position.PriceOpen());
           }
        }
     }
   if(sum_vol > 0) return sum_val / sum_vol;
   return 0.0;
  }

//+------------------------------------------------------------------+
//| Get Total Volume                                                 |
//+------------------------------------------------------------------+
double CTradeExecutor::GetTotalVolume()
  {
   double sum_vol = 0.0;
   for(int i=0; i<PositionsTotal(); i++)
     {
      if(m_position.SelectByIndex(i))
        {
         if(m_position.Symbol() == _Symbol && m_position.Magic() == m_magic)
           {
            sum_vol += m_position.Volume();
           }
        }
     }
   return sum_vol;
  }

//+------------------------------------------------------------------+
//| Close Position with custom comment                              |
//+------------------------------------------------------------------+
bool CTradeExecutor::ClosePositionWithComment(ulong ticket, string comment)
  {
   if(!PositionSelectByTicket(ticket)) return false;
   
   MqlTradeRequest request;
   MqlTradeResult result;
   ZeroMemory(request);
   ZeroMemory(result);
   
   string symbol = PositionGetString(POSITION_SYMBOL);
   double vol = PositionGetDouble(POSITION_VOLUME);
   ENUM_POSITION_TYPE pos_type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
   
   request.action = TRADE_ACTION_DEAL;
   request.position = ticket;
   request.symbol = symbol;
   request.volume = vol;
   request.deviation = 10;
   request.price = (pos_type == POSITION_TYPE_BUY) ? SymbolInfoDouble(symbol, SYMBOL_BID) : SymbolInfoDouble(symbol, SYMBOL_ASK);
   request.type = (pos_type == POSITION_TYPE_BUY) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
   request.magic = m_magic;
   request.comment = comment;
   
   int retries = 3;
   for(int i=0; i<retries; i++)
     {
      if(OrderSend(request, result))
        {
         if(result.retcode == TRADE_RETCODE_DONE || result.retcode == TRADE_RETCODE_PLACED)
           {
            m_logger.Info("Position close deal submitted successfully. Ticket: " + IntegerToString(ticket));
            return true;
           }
        }
      m_logger.Error("Close order failed. Code: " + IntegerToString(result.retcode) + ". Retrying in 500ms...");
      Sleep(500);
      request.price = (pos_type == POSITION_TYPE_BUY) ? SymbolInfoDouble(symbol, SYMBOL_BID) : SymbolInfoDouble(symbol, SYMBOL_ASK);
     }
   return false;
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
