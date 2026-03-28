//+------------------------------------------------------------------+
//|  SignalFilter.mqh — EMA, RSI, ATR volatility, spread filters     |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  All filters are optional and independently configurable.        |
//|  Blocked signals are logged with specific reason.                |
//|  Spread check occurs at OrderSend() time, not signal time.       |
//+------------------------------------------------------------------+
#ifndef SIGNAL_FILTER_MQH
#define SIGNAL_FILTER_MQH

#include <Trade/SymbolInfo.mqh>
#include "Logger.mqh"
#include "Constants.mqh"

//--- EMA source enum
enum ENUM_EMA_SOURCE
  {
   EMA_CLOSE = 0,
   EMA_OPEN  = 1,
   EMA_HIGH  = 2,
   EMA_LOW   = 3,
   EMA_HL2   = 4,
   EMA_HLC3  = 5,
   EMA_OHLC4 = 6
  };

//+------------------------------------------------------------------+
//| CSignalFilter                                                    |
//+------------------------------------------------------------------+
class CSignalFilter
  {
private:
   //--- EMA filter
   bool              m_useEMA;
   int               m_emaPeriod;
   ENUM_EMA_SOURCE   m_emaSource;
   int               m_emaHandle;
   bool              m_showEMA;

   //--- RSI filter
   bool              m_useRSI;
   int               m_rsiPeriod;
   int               m_rsiOverbought;
   int               m_rsiOversold;
   int               m_rsiHandle;

   //--- ATR volatility filter
   bool              m_useATRFilter;
   double            m_minATR;

   //--- Spread filter
   int               m_maxSpreadPoints;

   CSymbolInfo       m_sym;
   CLogger          *m_log;

   //--- Map EMA source enum to ENUM_APPLIED_PRICE
   ENUM_APPLIED_PRICE EMASourceToApplied()
     {
      switch(m_emaSource)
        {
         case EMA_CLOSE: return PRICE_CLOSE;
         case EMA_OPEN:  return PRICE_OPEN;
         case EMA_HIGH:  return PRICE_HIGH;
         case EMA_LOW:   return PRICE_LOW;
         case EMA_HL2:   return PRICE_MEDIAN;
         case EMA_HLC3:  return PRICE_TYPICAL;
         case EMA_OHLC4: return PRICE_WEIGHTED;
         default:        return PRICE_CLOSE;
        }
     }

   //--- Safely read one buffer value
   double            ReadBuffer(int handle, int shift)
     {
      double buf[1];
      if(CopyBuffer(handle, 0, shift, 1, buf) != 1) return 0.0;
      return buf[0];
     }

public:
   CSignalFilter() : m_emaHandle(INVALID_HANDLE), m_rsiHandle(INVALID_HANDLE),
                     m_log(NULL) {}

   //--- Initialise — call in OnInit()
   bool              Init(
      bool useEMA, int emaPeriod, ENUM_EMA_SOURCE emaSource, bool showEMA,
      bool useRSI, int rsiPeriod, int rsiOverbought, int rsiOversold,
      double minATRFilter, int maxSpreadPoints,
      CLogger *log)
     {
      m_log           = log;
      m_useEMA        = useEMA;
      m_emaPeriod     = MathMax(1, MathMin(500, emaPeriod));
      m_emaSource     = emaSource;
      m_showEMA       = showEMA;
      m_useRSI        = useRSI;
      m_rsiPeriod     = MathMax(2, MathMin(200, rsiPeriod));
      m_rsiOverbought = MathMax(50, MathMin(99, rsiOverbought));
      m_rsiOversold   = MathMax(1,  MathMin(50, rsiOversold));
      m_useATRFilter  = (minATRFilter > 0.0);
      m_minATR        = minATRFilter;
      m_maxSpreadPoints = MathMax(0, maxSpreadPoints);

      if(!m_sym.Name(_Symbol))
        {
         if(m_log != NULL) m_log.Error(__FUNCTION__, "CSymbolInfo init failed");
         return false;
        }

      //--- Create EMA handle if needed
      if(m_useEMA)
        {
         m_emaHandle = iMA(_Symbol, PERIOD_CURRENT, m_emaPeriod, 0,
                           MODE_EMA, EMASourceToApplied());
         if(m_emaHandle == INVALID_HANDLE)
           {
            if(m_log != NULL) m_log.Error(__FUNCTION__, "EMA handle failed");
            return false;
           }
        }

      //--- Create RSI handle if needed
      if(m_useRSI)
        {
         m_rsiHandle = iRSI(_Symbol, PERIOD_CURRENT, m_rsiPeriod, PRICE_CLOSE);
         if(m_rsiHandle == INVALID_HANDLE)
           {
            if(m_log != NULL) m_log.Error(__FUNCTION__, "RSI handle failed");
            return false;
           }
        }

      if(m_log != NULL)
         m_log.Info(__FUNCTION__, "SignalFilter initialised | EMA=" +
                    (string)m_useEMA + " | RSI=" + (string)m_useRSI +
                    " | minATR=" + DoubleToString(m_minATR, 4) +
                    " | maxSpread=" + IntegerToString(m_maxSpreadPoints));
      return true;
     }

   //--- Run all filters for the given signal and ATR value
   //--- Returns true if trade is ALLOWED; false if blocked
   bool              PassesAllFilters(int signal, double atrValue)
     {
      //--- EMA trend filter
      if(m_useEMA)
        {
         double ema   = ReadBuffer(m_emaHandle, 1);
         double close = iClose(_Symbol, PERIOD_CURRENT, 1);
         if(signal == SIGNAL_BUY && close < ema)
           {
            if(m_log != NULL)
               m_log.Warn(__FUNCTION__, "EMA filter blocked BUY | close=" +
                          DoubleToString(close, (int)m_sym.Digits()) +
                          " < EMA=" + DoubleToString(ema, (int)m_sym.Digits()));
            return false;
           }
         if(signal == SIGNAL_SELL && close > ema)
           {
            if(m_log != NULL)
               m_log.Warn(__FUNCTION__, "EMA filter blocked SELL | close=" +
                          DoubleToString(close, (int)m_sym.Digits()) +
                          " > EMA=" + DoubleToString(ema, (int)m_sym.Digits()));
            return false;
           }
        }

      //--- RSI filter (reversal prevention)
      if(m_useRSI)
        {
         double rsi = ReadBuffer(m_rsiHandle, 1);
         if(signal == SIGNAL_BUY && rsi >= m_rsiOverbought)
           {
            if(m_log != NULL)
               m_log.Warn(__FUNCTION__, "RSI filter blocked BUY | RSI=" +
                          DoubleToString(rsi, 1) + " >= " + IntegerToString(m_rsiOverbought));
            return false;
           }
         if(signal == SIGNAL_SELL && rsi <= m_rsiOversold)
           {
            if(m_log != NULL)
               m_log.Warn(__FUNCTION__, "RSI filter blocked SELL | RSI=" +
                          DoubleToString(rsi, 1) + " <= " + IntegerToString(m_rsiOversold));
            return false;
           }
        }

      //--- ATR volatility filter
      if(m_useATRFilter && atrValue < m_minATR)
        {
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "ATR volatility filter blocked | ATR=" +
                       DoubleToString(atrValue, 4) +
                       " < min=" + DoubleToString(m_minATR, 4));
         return false;
        }

      return true;
     }

   //--- Spread check — call AT point of order entry (not at signal time)
   bool              PassesSpreadFilter()
     {
      if(m_maxSpreadPoints <= 0) return true;
      m_sym.RefreshRates();
      double spread = m_sym.Ask() - m_sym.Bid();
      double maxAllowed = m_maxSpreadPoints * m_sym.Point();
      if(spread > maxAllowed)
        {
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "Spread too wide | spread=" +
                       DoubleToString(spread / m_sym.Point(), 0) + " pts | max=" +
                       IntegerToString(m_maxSpreadPoints) + " pts");
         return false;
        }
      return true;
     }

   //--- Get EMA value for dashboard
   double            GetEMAValue()
     {
      if(!m_useEMA || m_emaHandle == INVALID_HANDLE) return 0.0;
      return ReadBuffer(m_emaHandle, 0);
     }

   //--- Deinit
   void              Deinit()
     {
      if(m_emaHandle != INVALID_HANDLE)
        { IndicatorRelease(m_emaHandle); m_emaHandle = INVALID_HANDLE; }
      if(m_rsiHandle != INVALID_HANDLE)
        { IndicatorRelease(m_rsiHandle); m_rsiHandle = INVALID_HANDLE; }
     }
  };

#endif // SIGNAL_FILTER_MQH
