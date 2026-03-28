//+------------------------------------------------------------------+
//|  TradeExecutor.mqh — Order execution, trailing, break-even       |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Responsibilities:                                               |
//|  • Market + pending order placement via CTrade                   |
//|  • 3× retry with error-code inspection                           |
//|  • Trailing stop (ATR / Fixed / Supertrend line)                 |
//|  • Break-even logic (one-shot, respects trailing floor)          |
//|  • Pending order expiry by candle count                          |
//|  • Reverse-on-opposite-signal (close + flip)                     |
//+------------------------------------------------------------------+
#ifndef TRADE_EXECUTOR_MQH
#define TRADE_EXECUTOR_MQH

#include <Trade/Trade.mqh>
#include <Trade/PositionInfo.mqh>
#include <Trade/OrderInfo.mqh>
#include <Trade/SymbolInfo.mqh>
#include "Logger.mqh"
#include "Constants.mqh"
#include "RiskManager.mqh"

//--- Trailing stop mode enum
enum ENUM_TRAILING_MODE
  {
   TRAIL_ATR          = 0,  // Trail by ATR multiple
   TRAIL_FIXED_PIPS   = 1,  // Fixed pip distance
   TRAIL_SUPERTREND   = 2   // Follow Supertrend band line
  };

//--- Pending order tracking
struct SPendingOrder
  {
   ulong    ticket;
   int      signal;
   datetime openedBar;
   int      barCount;
  };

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
   string            m_tradeComment;
   bool              m_pendingMode;
   int               m_pendingOffsetPts;
   int               m_pendingExpireBars;
   bool              m_reverseOnOpposite;
   ENUM_TRAILING_MODE m_trailingMode;
   double            m_trailAtrMult;
   int               m_trailFixedPips;
   int               m_trailingStep;
   bool              m_useBreakEven;
   int               m_beTriggerPips;
   int               m_beOffsetPips;

   //--- Runtime state
   SPendingOrder     m_pend;
   bool              m_hasPending;
   bool              m_beTriggered;   // per-position flag

   //--- Internal: attempt order open with retry (up to maxRetries)
   bool              TryOpen(bool isBuy, double lot, double price,
                             double sl, double tp, const string comment)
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
               m_log.Info(__FUNCTION__, "Order opened | ticket=" +
                          IntegerToString((int)m_trade.ResultOrder()) +
                          " | lot=" + DoubleToString(lot, 2));
            return true;
           }
         uint rc = m_trade.ResultRetcode();
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "Order attempt " + IntegerToString(i + 1) +
                       " failed | retcode=" + IntegerToString((int)rc));
         //--- Only retry on TRANSIENT errors:
         //    10004=REQUOTE, 10006=REJECT (server-side)
         //    10016=INVALID_STOPS is permanent (logic error) — do NOT retry
         if(rc != TRADE_RETCODE_REQUOTE && rc != TRADE_RETCODE_REJECT) break;
         Sleep(500);
        }
      if(m_log != NULL)
         m_log.Error(__FUNCTION__, "Order failed after retries | lastError=" +
                     IntegerToString((int)GetLastError()));
      return false;
     }

   //--- Build order comment with direction + date
   string            BuildComment(int signal)
     {
      string dir = (signal == SIGNAL_BUY) ? "BUY" : "SELL";
      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      string ts = StringFormat("%04d%02d%02d", dt.year, dt.mon, dt.day);
      return m_tradeComment + "_" + dir + "_" + ts;
     }

   //--- Normalize price to symbol tick size
   double            NormalizePrice(double price)
     {
      double ts = m_sym.TickSize();
      if(ts <= 0) return NormalizeDouble(price, (int)m_sym.Digits());
      return NormalizeDouble(MathRound(price / ts) * ts, (int)m_sym.Digits());
     }

   //--- Find this EA's open position ticket on current symbol
   ulong             FindOpenPosition()
     {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(!t) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber)
            return t;
        }
      return 0;
     }

public:
   CTradeExecutor() : m_log(NULL), m_hasPending(false), m_beTriggered(false) {}

   //--- Initialise — call once in OnInit()
   bool              Init(int magic, int slippage, const string comment,
                          bool pendingMode, int pendingOffsetPts, int pendingExpireBars,
                          bool reverseOnOpposite,
                          ENUM_TRAILING_MODE trailMode, double trailAtrMult,
                          int trailFixedPips, int trailStep,
                          bool useBreakEven, int beTrigger, int beOffset,
                          CLogger *log)
     {
      m_log               = log;
      m_magicNumber       = magic;
      m_slippage          = slippage;
      m_tradeComment      = comment;
      m_pendingMode       = pendingMode;
      m_pendingOffsetPts  = pendingOffsetPts;
      m_pendingExpireBars = pendingExpireBars;
      m_reverseOnOpposite = reverseOnOpposite;
      m_trailingMode      = trailMode;
      m_trailAtrMult      = MathMax(0.1, trailAtrMult);
      m_trailFixedPips    = MathMax(1, trailFixedPips);
      m_trailingStep      = MathMax(1, trailStep);
      m_useBreakEven      = useBreakEven;
      m_beTriggerPips     = MathMax(1, beTrigger);
      m_beOffsetPips      = MathMax(0, beOffset);

      m_trade.SetExpertMagicNumber(magic);
      m_trade.SetDeviationInPoints(slippage);
      m_trade.SetTypeFilling(ORDER_FILLING_FOK);
      m_trade.SetAsyncMode(false);

      if(!m_sym.Name(_Symbol))
        {
         if(m_log != NULL) m_log.Error(__FUNCTION__, "CSymbolInfo init failed");
         return false;
        }
      if(m_log != NULL)
         m_log.Info(__FUNCTION__, "TradeExecutor initialised | magic=" +
                    IntegerToString(magic));
      return true;
     }

   //--- Open a new trade (market or pending depending on mode)
   bool              OpenTrade(int signal, double lot, double sl, double tp)
     {
      m_sym.RefreshRates();
      m_beTriggered = false;

      string comment = BuildComment(signal);

      if(!m_pendingMode)
        {
         //--- Market order
         if(signal == SIGNAL_BUY)
           {
            double price = m_sym.Ask();
            return TryOpen(true, lot, 0, NormalizePrice(sl), NormalizePrice(tp), comment);
           }
         else
           {
            double price = m_sym.Bid();
            return TryOpen(false, lot, 0, NormalizePrice(sl), NormalizePrice(tp), comment);
           }
        }
      else
        {
         //--- Pending stop order
         double point = m_sym.Point();
         if(signal == SIGNAL_BUY)
           {
            double entry = m_sym.Ask() + m_pendingOffsetPts * point;
            entry = NormalizePrice(entry);
            m_trade.BuyStop(lot, entry, _Symbol, NormalizePrice(sl), NormalizePrice(tp),
                            ORDER_TIME_GTC, 0, comment);
           }
         else
           {
            double entry = m_sym.Bid() - m_pendingOffsetPts * point;
            entry = NormalizePrice(entry);
            m_trade.SellStop(lot, entry, _Symbol, NormalizePrice(sl), NormalizePrice(tp),
                             ORDER_TIME_GTC, 0, comment);
           }
         if(m_trade.ResultRetcode() == TRADE_RETCODE_PLACED ||
            m_trade.ResultRetcode() == TRADE_RETCODE_DONE)
           {
            m_pend.ticket    = m_trade.ResultOrder();
            m_pend.signal    = signal;
            m_pend.openedBar = iTime(_Symbol, PERIOD_CURRENT, 0);
            m_pend.barCount  = 0;
            m_hasPending     = true;
            if(m_log != NULL)
               m_log.Info(__FUNCTION__, "Pending order placed | ticket=" +
                          IntegerToString((int)m_pend.ticket));
            return true;
           }
         if(m_log != NULL)
            m_log.Error(__FUNCTION__, "Pending order failed | rc=" +
                        IntegerToString((int)m_trade.ResultRetcode()));
         return false;
        }
     }

   //--- Close the EA's open position on current symbol
   bool              ClosePosition()
     {
      ulong ticket = FindOpenPosition();
      if(ticket == 0) return false;
      m_trade.PositionClose(ticket, m_slippage);
      bool ok = (m_trade.ResultRetcode() == TRADE_RETCODE_DONE);
      if(m_log != NULL)
        {
         if(ok) m_log.Info(__FUNCTION__, "Position closed | ticket=" + IntegerToString((int)ticket));
         else   m_log.Error(__FUNCTION__, "Close failed | rc=" + IntegerToString((int)m_trade.ResultRetcode()));
        }
      return ok;
     }

   //--- Close all positions managed by this EA (for kill switch)
   void              CloseAllPositions()
     {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong t = PositionGetTicket(i);
         if(!t) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber)
            m_trade.PositionClose(t, m_slippage);
        }
      CancelPendingOrders();
     }

   //--- Cancel all pending orders for this EA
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
      m_hasPending = false;
     }

   //--- Cancel pending if opposite signal fires
   void              CancelPendingOnOpposite(int newSignal)
     {
      if(m_hasPending && m_pend.signal != newSignal)
        {
         m_trade.OrderDelete(m_pend.ticket);
         m_hasPending = false;
         if(m_log != NULL)
            m_log.Info(__FUNCTION__, "Pending cancelled on opposite signal");
        }
     }

   //--- Handle pending order expiry (call on each new bar)
   void              CheckPendingExpiry()
     {
      if(!m_hasPending) return;
      //--- Check if order still exists
      bool stillOpen = false;
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         if(OrderGetTicket(i) == m_pend.ticket) { stillOpen = true; break; }
        }
      if(!stillOpen) { m_hasPending = false; return; }

      m_pend.barCount++;
      if(m_pend.barCount >= m_pendingExpireBars)
        {
         m_trade.OrderDelete(m_pend.ticket);
         m_hasPending = false;
         if(m_log != NULL)
            m_log.Info(__FUNCTION__,
                       "Pending expired after " + IntegerToString(m_pend.barCount) + " bars");
        }
     }

   //--- Trailing stop management — call each tick on open positions
   void              ManageTrailingStop(double atrValue, double supertrendBand)
     {
      ulong ticket = FindOpenPosition();
      if(ticket == 0) return;
      if(!m_pos.SelectByTicket(ticket)) return;

      double currentSL  = m_pos.StopLoss();
      double openPrice  = m_pos.PriceOpen();
      double point      = m_sym.Point();
      double tickSize   = m_sym.TickSize();
      int    digits     = (int)m_sym.Digits();
      bool   isBuy      = (m_pos.PositionType() == POSITION_TYPE_BUY);
      double stepPoints = m_trailingStep * point;

      m_sym.RefreshRates();
      double bid = m_sym.Bid();
      double ask = m_sym.Ask();

      double newSL = currentSL;

      if(isBuy)
        {
         switch(m_trailingMode)
           {
            case TRAIL_ATR:
               newSL = bid - m_trailAtrMult * atrValue;
               break;
            case TRAIL_FIXED_PIPS:
               newSL = bid - m_trailFixedPips * point;
               break;
            case TRAIL_SUPERTREND:
               newSL = supertrendBand;
               break;
           }
         //--- Invariant: SL only moves UP for BUY trades
         if(newSL <= currentSL + stepPoints) return;
         //--- Respect break-even floor
         if(m_beTriggered && newSL < openPrice + m_beOffsetPips * point)
            newSL = openPrice + m_beOffsetPips * point;
        }
      else // SELL
        {
         switch(m_trailingMode)
           {
            case TRAIL_ATR:
               newSL = ask + m_trailAtrMult * atrValue;
               break;
            case TRAIL_FIXED_PIPS:
               newSL = ask + m_trailFixedPips * point;
               break;
            case TRAIL_SUPERTREND:
               newSL = supertrendBand;
               break;
           }
         //--- Invariant: SL only moves DOWN for SELL trades
         if(newSL >= currentSL - stepPoints) return;
         //--- Respect break-even floor
         if(m_beTriggered && newSL > openPrice - m_beOffsetPips * point)
            newSL = openPrice - m_beOffsetPips * point;
        }

      //--- Normalize and apply
      newSL = NormalizeDouble(MathRound(newSL / tickSize) * tickSize, digits);
      double currentTP = m_pos.TakeProfit();
      m_trade.PositionModify(ticket, newSL, currentTP);
      if(m_trade.ResultRetcode() != TRADE_RETCODE_DONE && m_log != NULL)
         m_log.Warn(__FUNCTION__, "Trail modify failed | rc=" +
                    IntegerToString((int)m_trade.ResultRetcode()));
     }

   //--- Break-even logic — call each tick
   void              ManageBreakEven()
     {
      if(!m_useBreakEven || m_beTriggered) return;
      ulong ticket = FindOpenPosition();
      if(ticket == 0) return;
      if(!m_pos.SelectByTicket(ticket)) return;

      double openPrice = m_pos.PriceOpen();
      double currentSL = m_pos.StopLoss();
      double point     = m_sym.Point();
      double tickSize  = m_sym.TickSize();
      int    digits    = (int)m_sym.Digits();
      bool   isBuy     = (m_pos.PositionType() == POSITION_TYPE_BUY);
      double triggerDist = m_beTriggerPips * point;
      double offsetDist  = m_beOffsetPips * point;

      m_sym.RefreshRates();
      double bid = m_sym.Bid();
      double ask = m_sym.Ask();

      double newSL = currentSL;
      bool   doModify = false;

      if(isBuy && bid >= openPrice + triggerDist)
        {
         newSL     = openPrice + offsetDist;
         doModify  = (newSL > currentSL);
        }
      else if(!isBuy && ask <= openPrice - triggerDist)
        {
         newSL     = openPrice - offsetDist;
         doModify  = (newSL < currentSL || currentSL <= 0);
        }

      if(doModify)
        {
         newSL = NormalizeDouble(MathRound(newSL / tickSize) * tickSize, digits);
         m_trade.PositionModify(ticket, newSL, m_pos.TakeProfit());
         if(m_trade.ResultRetcode() == TRADE_RETCODE_DONE)
           {
            m_beTriggered = true;
            if(m_log != NULL)
               m_log.Info(__FUNCTION__,
                          "Break-even set | newSL=" + DoubleToString(newSL, digits));
           }
         else if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "BE modify failed | rc=" +
                       IntegerToString((int)m_trade.ResultRetcode()));
        }
     }

   //--- Query open position direction (SIGNAL_BUY / SIGNAL_SELL / SIGNAL_NONE)
   int               GetOpenPositionSide()
     {
      ulong t = FindOpenPosition();
      if(t == 0) return SIGNAL_NONE;
      if(!m_pos.SelectByTicket(t)) return SIGNAL_NONE;
      return (m_pos.PositionType() == POSITION_TYPE_BUY) ? SIGNAL_BUY : SIGNAL_SELL;
     }

   bool              HasPendingOrder() const { return m_hasPending; }
   bool              IsBreakEvenTriggered() const { return m_beTriggered; }
  };

#endif // TRADE_EXECUTOR_MQH
