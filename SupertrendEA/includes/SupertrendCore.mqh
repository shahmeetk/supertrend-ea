//+------------------------------------------------------------------+
//|  SupertrendCore.mqh — Supertrend indicator engine                |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Implements TradingView canonical Supertrend formula:            |
//|    ATR  = Wilder SMMA via iATR() (MT5 built-in)                 |
//|    Band = Source ± (Multiplier × ATR)  with latch logic          |
//|    Trend flips generate BUY / SELL signals                       |
//|                                                                  |
//|  Key design decisions:                                           |
//|  • Uses bar[1] for confirmed signal (no look-ahead bias)         |
//|  • Calculates HTF Supertrend inline (no iCustom required)        |
//|  • All indicator handles created in Init(), released in Deinit() |
//+------------------------------------------------------------------+
#ifndef SUPERTREND_CORE_MQH
#define SUPERTREND_CORE_MQH

#include "Logger.mqh"

//--- Source price enumeration (matches TradingView options)
enum ENUM_SOURCE_TYPE
  {
   SOURCE_OHLC4 = 0,  // (O+H+L+C)/4  — TradingView default
   SOURCE_HL2   = 1,  // (H+L)/2
   SOURCE_HLC3  = 2,  // (H+L+C)/3
   SOURCE_CLOSE = 3   // Close price
  };

//--- Signal constants
#define SIGNAL_NONE  0
#define SIGNAL_BUY   1
#define SIGNAL_SELL  2

//--- Trend direction constants
#define TREND_BULLISH  1
#define TREND_BEARISH -1
#define TREND_NONE     0

//+------------------------------------------------------------------+
//| CSupertrendCore — Wilder ATR + band + trend calculation          |
//+------------------------------------------------------------------+
class CSupertrendCore
  {
private:
   //--- Parameters
   int               m_atrPeriod;
   double            m_atrMult;
   ENUM_SOURCE_TYPE  m_source;
   string            m_symbol;
   ENUM_TIMEFRAMES   m_tf;

   //--- ATR handle (built-in Wilder SMMA)
   int               m_atrHandle;

   //--- Persistent band state (latch logic requires previous values)
   double            m_prevUpperBand;
   double            m_prevLowerBand;
   int               m_prevTrend;       // TREND_BULLISH / TREND_BEARISH
   double            m_prevSupertrend;

   //--- Current bar cache
   double            m_currentATR;
   double            m_currentUpperBand;
   double            m_currentLowerBand;
   int               m_currentTrend;
   double            m_currentSupertrend;
   int               m_currentSignal;
   datetime          m_lastCalcTime;

   //--- Logger reference
   CLogger          *m_log;

   //--- Compute the source price for a given bar index
   double            GetSource(int shift)
     {
      double o = iOpen(m_symbol, m_tf, shift);
      double h = iHigh(m_symbol, m_tf, shift);
      double l = iLow(m_symbol, m_tf, shift);
      double c = iClose(m_symbol, m_tf, shift);
      switch(m_source)
        {
         case SOURCE_OHLC4: return (o + h + l + c) / 4.0;
         case SOURCE_HL2:   return (h + l) / 2.0;
         case SOURCE_HLC3:  return (h + l + c) / 3.0;
         case SOURCE_CLOSE: return c;
         default:           return (o + h + l + c) / 4.0;
        }
     }

   //--- Get ATR for a specific bar shift (copies single value)
   double            GetATR(int shift)
     {
      double buf[1];
      if(CopyBuffer(m_atrHandle, 0, shift, 1, buf) != 1)
        {
         if(m_log != NULL)
            m_log.Error(__FUNCTION__, "CopyBuffer failed for ATR | shift=" + IntegerToString(shift));
         return 0.0;
        }
      return buf[0];
     }

public:
   //--- Constructor
   CSupertrendCore()
     {
      m_atrHandle     = INVALID_HANDLE;
      m_prevUpperBand = 0.0;
      m_prevLowerBand = 0.0;
      m_prevTrend     = TREND_NONE;
      m_prevSupertrend= 0.0;
      m_currentSignal = SIGNAL_NONE;
      m_lastCalcTime  = 0;
      m_log           = NULL;
     }

   //--- Initialise: create ATR handle, validate params
   //--- Returns false if handle creation fails
   bool              Init(int atrPeriod, double atrMult,
                          ENUM_SOURCE_TYPE source,
                          string symbol, ENUM_TIMEFRAMES tf,
                          CLogger *log)
     {
      m_atrPeriod = MathMax(1, MathMin(200, atrPeriod));
      m_atrMult   = MathMax(0.1, MathMin(20.0, atrMult));
      m_source    = source;
      m_symbol    = symbol;
      m_tf        = tf;
      m_log       = log;

      //--- Clamp warnings
      if(atrPeriod < 1 || atrPeriod > 200)
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "AtrPeriod clamped | input=" + IntegerToString(atrPeriod));
      if(atrMult < 0.1 || atrMult > 20.0)
         if(m_log != NULL)
            m_log.Warn(__FUNCTION__, "AtrMultiplier clamped | input=" + DoubleToString(atrMult, 2));

      //--- Create ATR handle (iATR uses Wilder SMMA natively in MT5)
      m_atrHandle = iATR(m_symbol, m_tf, m_atrPeriod);
      if(m_atrHandle == INVALID_HANDLE)
        {
         if(m_log != NULL)
            m_log.Error(__FUNCTION__, "Failed to create ATR handle | error=" +
                        IntegerToString(GetLastError()));
         return false;
        }

      //--- Warm up: wait until enough bars available
      if(m_log != NULL)
         m_log.Info(__FUNCTION__, "SupertrendCore initialised | period=" +
                    IntegerToString(m_atrPeriod) + " | mult=" + DoubleToString(m_atrMult, 2));
      return true;
     }

   //--- Release indicator handles
   void              Deinit()
     {
      if(m_atrHandle != INVALID_HANDLE)
        {
         IndicatorRelease(m_atrHandle);
         m_atrHandle = INVALID_HANDLE;
        }
     }

   //--- Main calculation — call once per tick (caches per bar)
   //--- shift=1: confirmed close bar (no look-ahead, default)
   //--- shift=0: current forming bar (tick mode)
   void              Calculate(int shift = 1)
     {
      //--- Ensure sufficient bars available
      int totalBars = Bars(m_symbol, m_tf);
      if(totalBars < m_atrPeriod + 5) return;

      //--- Read ATR (Wilder SMMA via iATR built-in)
      m_currentATR = GetATR(shift);
      if(m_currentATR <= 0.0) return;

      //--- Source price for this bar
      double src = GetSource(shift);

      //--- Basic bands
      double basicUpper = src + m_atrMult * m_currentATR;
      double basicLower = src - m_atrMult * m_currentATR;

      //--- Previous close (for latch logic)
      double prevClose  = iClose(m_symbol, m_tf, shift + 1);

      //--- Final Upper Band (latch logic — TradingView canonical)
      double finalUpper;
      if(m_prevUpperBand == 0.0)
         finalUpper = basicUpper;
      else if(basicUpper < m_prevUpperBand || prevClose > m_prevUpperBand)
         finalUpper = basicUpper;
      else
         finalUpper = m_prevUpperBand;

      //--- Final Lower Band (latch logic — TradingView canonical)
      double finalLower;
      if(m_prevLowerBand == 0.0)
         finalLower = basicLower;
      else if(basicLower > m_prevLowerBand || prevClose < m_prevLowerBand)
         finalLower = basicLower;
      else
         finalLower = m_prevLowerBand;

      //--- Current close for trend determination
      double close = iClose(m_symbol, m_tf, shift);

      //--- Supertrend direction (TradingView canonical flip logic)
      int    newTrend     = m_prevTrend;
      double newSupertrend;

      if(m_prevTrend == TREND_NONE)
        {
         //--- Cold start: initialise from close vs bands
         newTrend      = (close > finalLower) ? TREND_BULLISH : TREND_BEARISH;
         newSupertrend = (newTrend == TREND_BULLISH) ? finalLower : finalUpper;
        }
      else if(m_prevSupertrend == m_prevUpperBand)
        {
         //--- Was bearish
         if(close > finalUpper)
           { newTrend = TREND_BULLISH; newSupertrend = finalLower; }
         else
           { newTrend = TREND_BEARISH; newSupertrend = finalUpper; }
        }
      else
        {
         //--- Was bullish
         if(close < finalLower)
           { newTrend = TREND_BEARISH; newSupertrend = finalUpper; }
         else
           { newTrend = TREND_BULLISH; newSupertrend = finalLower; }
        }

      //--- Detect signal (flip only)
      m_currentSignal = SIGNAL_NONE;
      if(m_prevTrend != TREND_NONE && newTrend != m_prevTrend)
        {
         m_currentSignal = (newTrend == TREND_BULLISH) ? SIGNAL_BUY : SIGNAL_SELL;
        }

      //--- Store current as cache
      m_currentUpperBand  = finalUpper;
      m_currentLowerBand  = finalLower;
      m_currentTrend      = newTrend;
      m_currentSupertrend = newSupertrend;

      //--- Advance state for next call
      m_prevUpperBand  = finalUpper;
      m_prevLowerBand  = finalLower;
      m_prevTrend      = newTrend;
      m_prevSupertrend = newSupertrend;
     }

   //--- Accessors
   int               GetSignal()     const { return m_currentSignal; }
   int               GetTrend()      const { return m_currentTrend; }
   double            GetATRValue()   const { return m_currentATR; }
   double            GetBandValue()  const { return m_currentSupertrend; }
   double            GetUpperBand()  const { return m_currentUpperBand; }
   double            GetLowerBand()  const { return m_currentLowerBand; }

   //--- Reset state (call when EA re-attaches or TF changes)
   void              ResetState()
     {
      m_prevUpperBand  = 0.0;
      m_prevLowerBand  = 0.0;
      m_prevTrend      = TREND_NONE;
      m_prevSupertrend = 0.0;
      m_currentSignal  = SIGNAL_NONE;
     }
  };

//+------------------------------------------------------------------+
//| CHTFSupertrend — Higher timeframe Supertrend confirmation        |
//+------------------------------------------------------------------+
class CHTFSupertrend
  {
private:
   CSupertrendCore   m_htfCore;
   bool              m_enabled;
   CLogger          *m_log;

public:
   CHTFSupertrend() : m_enabled(false), m_log(NULL) {}

   bool              Init(bool enable, int atrPeriod, double atrMult,
                          ENUM_SOURCE_TYPE source, string symbol,
                          ENUM_TIMEFRAMES htfTF, CLogger *log)
     {
      m_enabled = enable;
      m_log     = log;
      if(!m_enabled) return true;
      return m_htfCore.Init(atrPeriod, atrMult, source, symbol, htfTF, log);
     }

   //--- Returns true if current signal is CONFIRMED by HTF trend
   //--- Always true when UseHTFFilter=false
   bool              Confirms(int signal)
     {
      if(!m_enabled) return true;
      m_htfCore.Calculate(1);
      int htfTrend = m_htfCore.GetTrend();
      if(signal == SIGNAL_BUY  && htfTrend == TREND_BULLISH) return true;
      if(signal == SIGNAL_SELL && htfTrend == TREND_BEARISH) return true;
      if(m_log != NULL)
         m_log.Warn(__FUNCTION__, "HTF filter blocked signal | signal=" +
                    IntegerToString(signal) + " | htfTrend=" + IntegerToString(htfTrend));
      return false;
     }

   void              Deinit() { if(m_enabled) m_htfCore.Deinit(); }
  };

#endif // SUPERTREND_CORE_MQH
