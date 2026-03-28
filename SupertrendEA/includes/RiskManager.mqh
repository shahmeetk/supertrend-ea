//+------------------------------------------------------------------+
//|  RiskManager.mqh — Position sizing, kill switches, drawdown      |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Responsibilities:                                               |
//|  • Three lot sizing modes (FIXED, RISK_BALANCE, RISK_EQUITY)     |
//|  • Daily loss kill switch (resets midnight)                      |
//|  • Maximum drawdown kill switch (permanent until restart)        |
//|  • Daily trade count cap                                         |
//|  • Max concurrent positions cap                                  |
//|  • Dynamic point/digit detection per symbol                      |
//+------------------------------------------------------------------+
#ifndef RISK_MANAGER_MQH
#define RISK_MANAGER_MQH

#include <Trade/AccountInfo.mqh>
#include <Trade/SymbolInfo.mqh>
#include <Trade/PositionInfo.mqh>
#include "Logger.mqh"

//--- Lot sizing modes
enum ENUM_LOT_SIZE_MODE
  {
   LOT_FIXED        = 0,  // Fixed lot size
   LOT_RISK_BALANCE = 1,  // Risk % of account balance
   LOT_RISK_EQUITY  = 2   // Risk % of current equity
  };

//--- Stop loss modes
enum ENUM_SL_MODE
  {
   SL_ATR_BASED      = 0,  // SL = entry ± (SLAtrMult × ATR)
   SL_FIXED_PIPS     = 1,  // SL = entry ± SLPips × Point
   SL_SUPERTREND     = 2   // SL = Supertrend band value at entry
  };

//--- Take profit modes
enum ENUM_TP_MODE
  {
   TP_ATR_BASED  = 0,  // TP = entry ± (TPAtrMult × ATR)
   TP_FIXED_PIPS = 1,  // TP = entry ± TPPips × Point
   TP_NONE       = 2   // No TP — trail or reverse only
  };

//+------------------------------------------------------------------+
//| CRiskManager                                                     |
//+------------------------------------------------------------------+
class CRiskManager
  {
private:
   //--- Input params
   ENUM_LOT_SIZE_MODE m_lotMode;
   double            m_fixedLot;
   double            m_riskPercent;
   double            m_maxLotSize;
   ENUM_SL_MODE      m_slMode;
   double            m_slAtrMult;
   int               m_slPips;
   ENUM_TP_MODE      m_tpMode;
   double            m_tpAtrMult;
   int               m_tpPips;
   double            m_maxDailyLossPct;
   double            m_maxDrawdownPct;
   bool              m_requireManualReset;
   int               m_maxTradesPerDay;
   int               m_maxOpenPositions;
   int               m_magicNumber;

   //--- Runtime state
   double            m_peakEquity;
   double            m_dailyStartBalance;
   double            m_dailyRealizedPnL;
   int               m_dailyTradeCount;
   datetime          m_lastDayReset;
   bool              m_dailyKillActive;
   bool              m_drawdownKillActive;
   bool              m_tradingSuspended;   // covers both kills

   //--- Standard library refs
   CAccountInfo      m_account;
   CSymbolInfo       m_symbol;
   CPositionInfo     m_position;
   CLogger          *m_log;

   //--- Internal: normalize lot to broker step/min/max
   double            NormalizeLot(double lot)
     {
      double minLot  = m_symbol.LotsMin();
      double maxLot  = MathMin(m_symbol.LotsMax(), m_maxLotSize);
      double lotStep = m_symbol.LotsStep();
      if(lotStep <= 0.0) lotStep = 0.01;
      lot = MathFloor(lot / lotStep) * lotStep;
      lot = MathMax(minLot, MathMin(maxLot, lot));
      return NormalizeDouble(lot, 2);
     }

   //--- Internal: reset daily counters at server midnight
   void              CheckDayReset()
     {
      datetime now    = TimeCurrent();
      MqlDateTime dt;
      TimeToStruct(now, dt);
      // Build today's midnight timestamp
      MqlDateTime midnight = dt;
      midnight.hour = 0; midnight.min = 0; midnight.sec = 0;
      datetime todayStart = StructToTime(midnight);
      if(m_lastDayReset < todayStart)
        {
         m_dailyStartBalance = m_account.Balance();
         m_dailyRealizedPnL  = 0.0;
         m_dailyTradeCount   = 0;
         m_lastDayReset      = todayStart;
         if(!m_requireManualReset)
            m_dailyKillActive = false;
         m_tradingSuspended = m_dailyKillActive || m_drawdownKillActive;
         if(m_log != NULL)
            m_log.Info(__FUNCTION__, "Daily counters reset | startBalance=" +
                       DoubleToString(m_dailyStartBalance, 2));
        }
     }

public:
   CRiskManager() : m_peakEquity(0), m_dailyStartBalance(0),
                    m_dailyRealizedPnL(0), m_dailyTradeCount(0),
                    m_lastDayReset(0), m_dailyKillActive(false),
                    m_drawdownKillActive(false), m_tradingSuspended(false),
                    m_log(NULL) {}

   //--- Initialise — call in OnInit()
   bool              Init(
      ENUM_LOT_SIZE_MODE lotMode, double fixedLot, double riskPct, double maxLot,
      ENUM_SL_MODE slMode, double slAtrMult, int slPips,
      ENUM_TP_MODE tpMode, double tpAtrMult, int tpPips,
      double maxDailyLossPct, double maxDrawdownPct, bool requireManualReset,
      int maxTradesPerDay, int maxOpenPositions, int magicNumber,
      CLogger *log)
     {
      m_log = log;

      //--- Validate & clamp lot params
      m_lotMode     = lotMode;
      m_fixedLot    = MathMax(0.01, fixedLot);
      m_riskPercent = MathMax(0.1, MathMin(10.0, riskPct));
      m_maxLotSize  = MathMax(0.01, maxLot);
      if(riskPct > 10.0 && m_log != NULL)
         m_log.Warn(__FUNCTION__, "RiskPercent capped at 10 | input=" + DoubleToString(riskPct, 2));

      //--- SL / TP
      m_slMode    = slMode;
      m_slAtrMult = MathMax(0.1, MathMin(10.0, slAtrMult));
      m_slPips    = MathMax(1, slPips);
      m_tpMode    = tpMode;
      m_tpAtrMult = MathMax(0.1, MathMin(20.0, tpAtrMult));
      m_tpPips    = MathMax(1, tpPips);

      //--- Risk limits
      m_maxDailyLossPct   = maxDailyLossPct;   // 0 = disabled
      m_maxDrawdownPct    = maxDrawdownPct;
      m_requireManualReset= requireManualReset;
      m_maxTradesPerDay   = MathMax(1, maxTradesPerDay);
      m_maxOpenPositions  = MathMax(1, maxOpenPositions);
      m_magicNumber       = magicNumber;

      //--- Set up symbol info
      if(!m_symbol.Name(_Symbol))
        {
         if(m_log != NULL)
            m_log.Error(__FUNCTION__, "Failed to init CSymbolInfo");
         return false;
        }
      m_symbol.RefreshRates();

      //--- Initialise baselines
      m_peakEquity        = m_account.Equity();
      m_dailyStartBalance = m_account.Balance();
      m_lastDayReset      = TimeCurrent();

      if(m_log != NULL)
         m_log.Info(__FUNCTION__, "RiskManager initialised | magic=" +
                    IntegerToString(m_magicNumber) + " | maxDD=" +
                    DoubleToString(m_maxDrawdownPct, 1) + "%");
      return true;
     }

   //--- Calculate lot size for a given SL distance (in price units)
   double            CalculateLot(double slDistance)
     {
      double lot = m_fixedLot;
      if(m_lotMode == LOT_FIXED) return NormalizeLot(lot);

      double accountBase = (m_lotMode == LOT_RISK_EQUITY)
                           ? m_account.Equity()
                           : m_account.Balance();
      if(accountBase <= 0 || slDistance <= 0) return NormalizeLot(m_fixedLot);

      m_symbol.RefreshRates();
      double tickValue = m_symbol.TickValue();
      double tickSize  = m_symbol.TickSize();
      double point     = m_symbol.Point();

      if(tickValue <= 0 || tickSize <= 0 || point <= 0)
        {
         if(m_log != NULL)
            m_log.Error(__FUNCTION__, "Invalid symbol tick data — using fixed lot");
         return NormalizeLot(m_fixedLot);
        }

      double riskAmount   = accountBase * (m_riskPercent / 100.0);
      double slInTicks    = slDistance / tickSize;
      double riskPerLot   = slInTicks * tickValue;
      if(riskPerLot <= 0) return NormalizeLot(m_fixedLot);

      lot = riskAmount / riskPerLot;
      if(m_log != NULL)
         m_log.InfoKV2(__FUNCTION__, "Lot calculated",
                       "risk", DoubleToString(riskAmount, 2),
                       "lot", DoubleToString(lot, 3));
      return NormalizeLot(lot);
     }

   //--- Calculate SL price from entry
   double            CalcSLPrice(int signal, double entryPrice, double atrValue, double bandValue)
     {
      double point = m_symbol.Point();
      double sl    = 0.0;
      if(signal == 1) // BUY
        {
         switch(m_slMode)
           {
            case SL_ATR_BASED:  sl = entryPrice - m_slAtrMult * atrValue; break;
            case SL_FIXED_PIPS: sl = entryPrice - m_slPips * point;       break;
            case SL_SUPERTREND: sl = bandValue;                            break;
           }
        }
      else // SELL
        {
         switch(m_slMode)
           {
            case SL_ATR_BASED:  sl = entryPrice + m_slAtrMult * atrValue; break;
            case SL_FIXED_PIPS: sl = entryPrice + m_slPips * point;       break;
            case SL_SUPERTREND: sl = bandValue;                            break;
           }
        }
      return NormalizeDouble(sl, (int)m_symbol.Digits());
     }

   //--- Calculate TP price from entry
   double            CalcTPPrice(int signal, double entryPrice, double atrValue)
     {
      if(m_tpMode == TP_NONE) return 0.0;
      double point = m_symbol.Point();
      double tp    = 0.0;
      if(signal == 1) // BUY
        {
         tp = (m_tpMode == TP_ATR_BASED)
              ? entryPrice + m_tpAtrMult * atrValue
              : entryPrice + m_tpPips * point;
        }
      else // SELL
        {
         tp = (m_tpMode == TP_ATR_BASED)
              ? entryPrice - m_tpAtrMult * atrValue
              : entryPrice - m_tpPips * point;
        }
      return NormalizeDouble(tp, (int)m_symbol.Digits());
     }

   //--- Update peak equity and check drawdown kill switch — call each tick
   void              UpdateDrawdown()
     {
      double equity = m_account.Equity();
      if(equity > m_peakEquity) m_peakEquity = equity;

      if(m_peakEquity > 0 && m_maxDrawdownPct > 0)
        {
         double dd = (m_peakEquity - equity) / m_peakEquity * 100.0;
         if(dd >= m_maxDrawdownPct && !m_drawdownKillActive)
           {
            m_drawdownKillActive = true;
            m_tradingSuspended   = true;
            if(m_log != NULL)
               m_log.Error(__FUNCTION__,
                           "MAX DRAWDOWN KILL SWITCH TRIGGERED | dd=" +
                           DoubleToString(dd, 2) + "% >= " +
                           DoubleToString(m_maxDrawdownPct, 2) + "%");
           }
        }
     }

   //--- Check daily loss kill switch — call each tick; returns true if kill fired
   bool              CheckDailyLossKill()
     {
      CheckDayReset();
      if(m_maxDailyLossPct <= 0 || m_dailyKillActive) return m_dailyKillActive;

      double equity        = m_account.Equity();
      double floatingLoss  = equity - m_account.Balance();
      double totalDayPnL   = m_dailyRealizedPnL + MathMin(0.0, floatingLoss);
      double dailyLossPct  = (m_dailyStartBalance > 0)
                             ? (-totalDayPnL / m_dailyStartBalance * 100.0)
                             : 0.0;

      if(dailyLossPct >= m_maxDailyLossPct)
        {
         m_dailyKillActive  = true;
         m_tradingSuspended = true;
         if(m_log != NULL)
            m_log.Error(__FUNCTION__,
                        "DAILY LOSS KILL SWITCH TRIGGERED | loss=" +
                        DoubleToString(dailyLossPct, 2) + "% >= " +
                        DoubleToString(m_maxDailyLossPct, 2) + "%");
         return true;
        }
      return false;
     }

   //--- Call after every successful trade open to increment counter
   void              IncrementTradeCount()
     {
      m_dailyTradeCount++;
      if(m_log != NULL)
         m_log.Info(__FUNCTION__, "Trade count today=" + IntegerToString(m_dailyTradeCount) +
                    "/" + IntegerToString(m_maxTradesPerDay));
     }

   //--- Called when a trade closes to update realized P&L
   void              RecordClosedProfit(double profit)
     {
      m_dailyRealizedPnL += profit;
     }

   //--- Returns true if a new trade may be opened
   bool              CanOpenTrade()
     {
      CheckDayReset();
      if(m_tradingSuspended) return false;
      if(m_dailyTradeCount >= m_maxTradesPerDay)
        {
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "Max daily trades reached | count=" +
                       IntegerToString(m_dailyTradeCount));
         return false;
        }
      if(CountOpenPositions() >= m_maxOpenPositions)
        {
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "Max open positions cap hit | open=" +
                       IntegerToString(CountOpenPositions()));
         return false;
        }
      return true;
     }

   //--- Count open positions for this EA's magic number on current symbol
   int               CountOpenPositions()
     {
      int count = 0;
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
            (int)PositionGetInteger(POSITION_MAGIC) == m_magicNumber)
            count++;
        }
      return count;
     }

   //--- True if any kill switch is blocking trading
   bool              IsTradingSuspended()   const { return m_tradingSuspended; }
   bool              IsDailyKillActive()    const { return m_dailyKillActive; }
   bool              IsDrawdownKillActive() const { return m_drawdownKillActive; }

   //--- Metrics for dashboard
   double            GetDailyLossPercent()
     {
      CheckDayReset();
      double equity       = m_account.Equity();
      double floatingLoss = equity - m_account.Balance();
      double totalDayPnL  = m_dailyRealizedPnL + MathMin(0.0, floatingLoss);
      return (m_dailyStartBalance > 0)
             ? (-totalDayPnL / m_dailyStartBalance * 100.0)
             : 0.0;
     }

   double            GetDrawdownPercent()
     {
      double equity = m_account.Equity();
      return (m_peakEquity > 0)
             ? ((m_peakEquity - equity) / m_peakEquity * 100.0)
             : 0.0;
     }

   int               GetDailyTradeCount()  const { return m_dailyTradeCount; }
   double            GetPeakEquity()       const { return m_peakEquity; }
  };

#endif // RISK_MANAGER_MQH
