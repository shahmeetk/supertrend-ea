//+------------------------------------------------------------------+
//|  TradeExecutor.mqh — Karuna Bullion Order Execution & Exits      |
//|  SupertrendEA_MT5  v1.0.0                                        |
//+------------------------------------------------------------------+
#ifndef TRADE_EXECUTOR_MQH
#define TRADE_EXECUTOR_MQH

#include <Trade/Trade.mqh>
#include <Trade/PositionInfo.mqh>
#include <Trade/OrderInfo.mqh>
#include <Trade/SymbolInfo.mqh>
#include "Logger.mqh"
#include "Constants.mqh"

//+------------------------------------------------------------------+
//| CTradeExecutor                                                   |
//+------------------------------------------------------------------+
class CTradeExecutor
  {
private:
   CTrade            m_trade;
   CPositionInfo     m_pos;
   COrderInfo        m_order;
   CSymbolInfo       m_sym;
   CLogger          *m_log;

   //--- Config
   int               m_magicNumber;
   int               m_slippage;
   string            m_comment;
   int               m_trailingStep;

   //--- Normalize price to tick size
   double            NormalizePrice(double price)
     {
      double ts = m_sym.TickSize();
      if(ts <= 0) return NormalizeDouble(price, (int)m_sym.Digits());
      return NormalizeDouble(MathRound(price / ts) * ts, (int)m_sym.Digits());
     }

   //--- Execute order with retry logic
   bool              TryOpen(bool isBuy, double lot, double price, double sl, double tp, const string comment)
     {
      int retries = 3;
      for(int i = 0; i < retries; i++)
        {
         m_sym.RefreshRates();
         bool ok = isBuy
                   ? m_trade.Buy(lot, _Symbol, price, sl, tp, comment)
                   : m_trade.Sell(lot, _Symbol, price, sl, tp, comment);
         if(ok && m_trade.ResultRetcode() == TRADE_RETCODE_DONE)
           {
            if(m_log != NULL)
               m_log.Info(__FUNCTION__, "Order opened | ticket=" + IntegerToString((int)m_trade.ResultOrder()) +
                          " | lot=" + DoubleToString(lot, 2));
            return true;
           }
         uint rc = m_trade.ResultRetcode();
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "Order attempt " + IntegerToString(i + 1) + " failed | retcode=" + IntegerToString((int)rc));
         
         if(rc != TRADE_RETCODE_REQUOTE && rc != TRADE_RETCODE_REJECT) break;
         Sleep(500);
        }
      return false;
     }

public:
   CTradeExecutor() : m_log(NULL) {}

   bool              Init(int magic, int slippage, const string comment, int trailingStep, CLogger *log)
     {
      m_log          = log;
      m_magicNumber  = magic;
      m_slippage     = slippage;
      m_comment      = comment;
      m_trailingStep = MathMax(1, trailingStep);

      m_trade.SetExpertMagicNumber(magic);
      m_trade.SetDeviationInPoints(slippage);
      m_trade.SetTypeFilling(ORDER_FILLING_FOK);
      m_trade.SetAsyncMode(false);

      if(!m_sym.Name(_Symbol))
        {
         if(m_log != NULL) m_log.Error(__FUNCTION__, "CSymbolInfo init failed");
         return false;
        }
      m_sym.RefreshRates();
      return true;
     }

   //--- Open a new trade
   bool              OpenTrade(int signal, double lot, double sl, double tp, bool usePendingOrders, int entryOffsetPoints, int tradeNum)
     {
      m_sym.RefreshRates();
      double point = m_sym.Point();
      string comment = m_comment + "_" + ((signal == SIGNAL_BUY) ? "BUY" : "SELL") + "_" + IntegerToString(tradeNum);

      if(!usePendingOrders)
        {
         // Market Order Execution
         if(signal == SIGNAL_BUY)
            return TryOpen(true, lot, 0, NormalizePrice(sl), NormalizePrice(tp), comment);
         else
            return TryOpen(false, lot, 0, NormalizePrice(sl), NormalizePrice(tp), comment);
        }
      else
        {
         // Pending Stop Order Execution
         if(signal == SIGNAL_BUY)
           {
            double entry = m_sym.Ask() + entryOffsetPoints * point;
            entry = NormalizePrice(entry);
            m_trade.BuyStop(lot, entry, _Symbol, NormalizePrice(sl), NormalizePrice(tp), ORDER_TIME_GTC, 0, comment);
           }
         else
           {
            double entry = m_sym.Bid() - entryOffsetPoints * point;
            entry = NormalizePrice(entry);
            m_trade.SellStop(lot, entry, _Symbol, NormalizePrice(sl), NormalizePrice(tp), ORDER_TIME_GTC, 0, comment);
           }

         if(m_trade.ResultRetcode() == TRADE_RETCODE_PLACED || m_trade.ResultRetcode() == TRADE_RETCODE_DONE)
           {
            if(m_log != NULL)
               m_log.Info(__FUNCTION__, "Pending stop order placed | ticket=" + IntegerToString((int)m_trade.ResultOrder()));
            return true;
           }
         if(m_log != NULL)
            m_log.Error(__FUNCTION__, "Pending order placement failed | rc=" + IntegerToString((int)m_trade.ResultRetcode()));
         return false;
        }
     }

   //--- Get Last Entry Price
   double            GetLastEntryPrice(int signal)
     {
      double lastPrice = 0.0;
      datetime lastTime = 0;
      ENUM_POSITION_TYPE targetType = (signal == SIGNAL_BUY) ? POSITION_TYPE_BUY : POSITION_TYPE_SELL;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(!ticket) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber &&
            (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) == targetType)
           {
            datetime openTime = (datetime)PositionGetInteger(POSITION_TIME);
            if(openTime > lastTime)
              {
               lastTime = openTime;
               lastPrice = PositionGetDouble(POSITION_PRICE_OPEN);
              }
           }
        }
      return lastPrice;
     }

   //--- Get Last Entry Time
   datetime          GetLastEntryTime(int signal)
     {
      datetime lastTime = 0;
      ENUM_POSITION_TYPE targetType = (signal == SIGNAL_BUY) ? POSITION_TYPE_BUY : POSITION_TYPE_SELL;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(!ticket) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber &&
            (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) == targetType)
           {
            datetime openTime = (datetime)PositionGetInteger(POSITION_TIME);
            if(openTime > lastTime)
              {
               lastTime = openTime;
              }
           }
        }
      return lastTime;
     }

   //--- Close a position with a custom comment
   bool              ClosePositionWithComment(ulong ticket, string closeComment)
     {
      if(!m_pos.SelectByTicket(ticket)) return false;
      
      MqlTradeRequest request;
      MqlTradeResult result;
      ZeroMemory(request);
      ZeroMemory(result);
      
      request.action       = TRADE_ACTION_DEAL;
      request.position     = ticket;
      request.symbol       = m_pos.Symbol();
      request.volume       = m_pos.Volume();
      request.deviation    = m_slippage;
      request.magic        = m_magicNumber;
      
      // Determine order type to close
      if(m_pos.PositionType() == POSITION_TYPE_BUY)
        {
         request.type = ORDER_TYPE_SELL;
         request.price = m_sym.Bid();
        }
      else
        {
         request.type = ORDER_TYPE_BUY;
         request.price = m_sym.Ask();
        }
      
      request.comment = closeComment;
      
      if(!m_trade.OrderSend(request, result))
        {
         if(m_log != NULL)
            m_log.Error(__FUNCTION__, "CTrade::OrderSend failed for ticket=" + IntegerToString(ticket) + 
                        " | retcode=" + IntegerToString(result.retcode));
         return false;
        }
      return true;
     }

   //--- Close positions for a particular direction
   void              ClosePositions(int direction)
     {
      ENUM_POSITION_TYPE targetType = (direction == SIGNAL_BUY) ? POSITION_TYPE_BUY : POSITION_TYPE_SELL;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(!t) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber &&
            (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE) == targetType)
           {
            if(!m_pos.SelectByTicket(t)) continue;
            
            // Get trade number from the open comment
            string openComment = m_pos.Comment();
            int tradeNum = 0;
            int lastUnderscore = StringFind(openComment, "_", StringLen(openComment) - 3);
            if(lastUnderscore >= 0)
              {
               string numStr = StringSubstr(openComment, lastUnderscore + 1);
               tradeNum = (int)StringToInteger(numStr);
              }
            
            double profit = m_pos.Profit() + m_pos.Swap() + m_pos.Commission();
            string closeComment = "Close_" + (tradeNum > 0 ? "N" + IntegerToString(tradeNum) : "Unk") + "_P" + DoubleToString(profit, 2);
            
            if(ClosePositionWithComment(t, closeComment))
              {
               if(m_log != NULL)
                  m_log.Info(__FUNCTION__, "Closed position ticket=" + IntegerToString(t) + 
                             " | Trade=" + IntegerToString(tradeNum) + 
                             " | Profit=" + DoubleToString(profit, 2));
              }
           }
        }
     }

   //--- Close all positions and delete pending stop orders
   void              CloseAllPositions()
     {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(!t) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber)
           {
            if(!m_pos.SelectByTicket(t)) continue;
            
            string openComment = m_pos.Comment();
            int tradeNum = 0;
            int lastUnderscore = StringFind(openComment, "_", StringLen(openComment) - 3);
            if(lastUnderscore >= 0)
              {
               string numStr = StringSubstr(openComment, lastUnderscore + 1);
               tradeNum = (int)StringToInteger(numStr);
              }
            
            double profit = m_pos.Profit() + m_pos.Swap() + m_pos.Commission();
            string closeComment = "Close_" + (tradeNum > 0 ? "N" + IntegerToString(tradeNum) : "Unk") + "_P" + DoubleToString(profit, 2);
            
            if(ClosePositionWithComment(t, closeComment))
              {
               if(m_log != NULL)
                  m_log.Info(__FUNCTION__, "Closed position ticket=" + IntegerToString(t) + 
                             " | Trade=" + IntegerToString(tradeNum) + 
                             " | Profit=" + DoubleToString(profit, 2));
              }
           }
        }
      CancelPendingOrders();
     }

   //--- Cancel pending orders for this Magic Number
   void              CancelPendingOrders()
     {
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         ulong t = OrderGetTicket(i);
         if(!t) continue;
         if(OrderGetString(ORDER_SYMBOL) == _Symbol &&
            (int)OrderGetInteger(ORDER_MAGIC) == m_magicNumber)
            m_trade.OrderDelete(t);
        }
     }

   //--- Trailing stop logic for single positions
   void              ManageTrailingStop(int signal, int trailingPoints, int trailingStepPoints)
     {
      if(trailingPoints <= 0) return;
      double point = m_sym.Point();
      double tickSize = m_sym.TickSize();
      int digits = (int)m_sym.Digits();
      double step = trailingStepPoints * point;

      m_sym.RefreshRates();
      double bid = m_sym.Bid();
      double ask = m_sym.Ask();

      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(!ticket) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber)
           {
            if(!m_pos.SelectByTicket(ticket)) continue;
            
            double currentSL = m_pos.StopLoss();
            double newSL = currentSL;

            if(m_pos.PositionType() == POSITION_TYPE_BUY && signal == SIGNAL_BUY)
              {
               newSL = bid - trailingPoints * point;
               if(newSL > currentSL + step)
                 {
                  newSL = NormalizeDouble(MathRound(newSL / tickSize) * tickSize, digits);
                  m_trade.PositionModify(ticket, newSL, m_pos.TakeProfit());
                 }
              }
            else if(m_pos.PositionType() == POSITION_TYPE_SELL && signal == SIGNAL_SELL)
              {
               newSL = ask + trailingPoints * point;
               if(newSL < currentSL - step || currentSL <= 0)
                 {
                  newSL = NormalizeDouble(MathRound(newSL / tickSize) * tickSize, digits);
                  m_trade.PositionModify(ticket, newSL, m_pos.TakeProfit());
                 }
              }
           }
        }
     }

   //--- Break-even logic for single positions
   void              ManageBreakEven(int beTriggerPoints, int beOffsetPoints)
     {
      if(beTriggerPoints <= 0) return;
      double point = m_sym.Point();
      double tickSize = m_sym.TickSize();
      int digits = (int)m_sym.Digits();

      m_sym.RefreshRates();
      double bid = m_sym.Bid();
      double ask = m_sym.Ask();

      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(!ticket) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber)
           {
            if(!m_pos.SelectByTicket(ticket)) continue;
            
            double openPrice = m_pos.PriceOpen();
            double currentSL = m_pos.StopLoss();
            double newSL = currentSL;
            bool doModify = false;

            if(m_pos.PositionType() == POSITION_TYPE_BUY)
              {
               if(bid >= openPrice + beTriggerPoints * point)
                 {
                  newSL = openPrice + beOffsetPoints * point;
                  doModify = (newSL > currentSL);
                 }
              }
            else if(m_pos.PositionType() == POSITION_TYPE_SELL)
              {
               if(ask <= openPrice - beTriggerPoints * point)
                 {
                  newSL = openPrice - beOffsetPoints * point;
                  doModify = (newSL < currentSL || currentSL <= 0);
                 }
              }

            if(doModify)
              {
               newSL = NormalizeDouble(MathRound(newSL / tickSize) * tickSize, digits);
               m_trade.PositionModify(ticket, newSL, m_pos.TakeProfit());
              }
           }
        }
     }

   //--- Basket exit manager
   void              ManageBasketExits(int signal, int basketTPPoints, double basketTPUSD, int basketSLPoints, double basketSLUSD, int exitOffsetPoints)
     {
      int totalPos = 0;
      double totalPnL = 0.0;
      double totalEntry = 0.0;

      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(!ticket) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber)
           {
            ENUM_POSITION_TYPE type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
            if((signal == SIGNAL_BUY && type == POSITION_TYPE_BUY) ||
               (signal == SIGNAL_SELL && type == POSITION_TYPE_SELL))
              {
               totalPos++;
               totalPnL += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP) + PositionGetDouble(POSITION_COMMISSION);
               totalEntry += PositionGetDouble(POSITION_PRICE_OPEN);
              }
           }
        }

      if(totalPos == 0) return;

      double avgEntry = totalEntry / totalPos;
      m_sym.RefreshRates();
      double point = m_sym.Point();
      bool shouldClose = false;
      string reason = "";

      if(signal == SIGNAL_BUY)
        {
         double bid = m_sym.Bid();
         double currentProfitPts = (bid - avgEntry) / point;

         if(currentProfitPts >= (basketTPPoints + exitOffsetPoints))
           {
            shouldClose = true;
            reason = "Basket TP Points Reached";
           }
         else if(basketTPUSD > 0 && totalPnL >= basketTPUSD)
           {
            shouldClose = true;
            reason = "Basket TP USD Reached";
           }
         else if(currentProfitPts <= -(basketSLPoints - exitOffsetPoints))
           {
            shouldClose = true;
            reason = "Basket SL Points Reached";
           }
         else if(basketSLUSD > 0 && totalPnL <= -basketSLUSD)
           {
            shouldClose = true;
            reason = "Basket SL USD Reached";
           }
        }
      else if(signal == SIGNAL_SELL)
        {
         double ask = m_sym.Ask();
         double currentProfitPts = (avgEntry - ask) / point;

         if(currentProfitPts >= (basketTPPoints + exitOffsetPoints))
           {
            shouldClose = true;
            reason = "Basket TP Points Reached";
           }
         else if(basketTPUSD > 0 && totalPnL >= basketTPUSD)
           {
            shouldClose = true;
            reason = "Basket TP USD Reached";
           }
         else if(currentProfitPts <= -(basketSLPoints - exitOffsetPoints))
           {
            shouldClose = true;
            reason = "Basket SL Points Reached";
           }
         else if(basketSLUSD > 0 && totalPnL <= -basketSLUSD)
           {
            shouldClose = true;
            reason = "Basket SL USD Reached";
           }
        }

      if(shouldClose)
        {
         if(m_log != NULL)
            m_log.Info(__FUNCTION__, "Closing Basket: " + reason + " | Positions=" + IntegerToString(totalPos) + " | Total PnL=" + DoubleToString(totalPnL, 2));
         CloseAllPositions();
        }
     }
  };

#endif // TRADE_EXECUTOR_MQH
