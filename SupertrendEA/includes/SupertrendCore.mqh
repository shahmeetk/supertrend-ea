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
#include "Constants.mqh"

//--- Source price enumeration (matches TradingView options)
enum ENUM_SOURCE_TYPE
  {
   SOURCE_OHLC4 = 0,  // (O+H+L+C)/4  — TradingView default
   SOURCE_HL2   = 1,  // (H+L)/2
   SOURCE_HLC3  = 2,  // (H+L+C)/3
   SOURCE_CLOSE = 3   // Close price
  };
// Signal and trend constants are defined in Constants.mqh (included above)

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

   //--- Stateless Supertrend Calculation matching TradingView
   double            GetSupertrendStateless(int targetShift, int &outTrend, double &outUpperBand, double &outLowerBand)
     {
      int count = 150; // scanning 150 bars back to allow latch logic to fully stabilize
      int totalBars = Bars(m_symbol, m_tf);
      if(totalBars < m_atrPeriod + targetShift + count + 5)
        {
         outTrend = TREND_NONE;
         outUpperBand = 0.0;
         outLowerBand = 0.0;
         return 0.0;
        }

      double prevUpper = 0.0;
      double prevLower = 0.0;
      int prevTrend = TREND_NONE;
      double prevST = 0.0;

      int startShift = targetShift + count;
      for(int shift = startShift; shift >= targetShift; shift--)
        {
         double atr = GetATR(shift);
         if(atr <= 0.0) continue;

         double src = GetSource(shift);
         double basicUpper = src + m_atrMult * atr;
         double basicLower = src - m_atrMult * atr;
         double prevClose = iClose(m_symbol, m_tf, shift + 1);

         double finalUpper;
         if(prevUpper == 0.0)
            finalUpper = basicUpper;
         else if(basicUpper < prevUpper || prevClose > prevUpper)
            finalUpper = basicUpper;
         else
            finalUpper = prevUpper;

         double finalLower;
         if(prevLower == 0.0)
            finalLower = basicLower;
         else if(basicLower > prevLower || prevClose < prevLower)
            finalLower = basicLower;
         else
            finalLower = prevLower;

         double close = iClose(m_symbol, m_tf, shift);
         int newTrend = prevTrend;
         double newSupertrend = prevST;

         if(prevTrend == TREND_NONE)
           {
            newTrend = (close > finalLower) ? TREND_BULLISH : TREND_BEARISH;
            newSupertrend = (newTrend == TREND_BULLISH) ? finalLower : finalUpper;
           }
         else if(prevST == prevUpper) // was bearish
           {
            if(close > finalUpper)
              { newTrend = TREND_BULLISH; newSupertrend = finalLower; }
            else
              { newTrend = TREND_BEARISH; newSupertrend = finalUpper; }
           }
         else // was bullish
           {
            if(close < finalLower)
              { newTrend = TREND_BEARISH; newSupertrend = finalUpper; }
            else
              { newTrend = TREND_BULLISH; newSupertrend = finalLower; }
           }

         prevUpper = finalUpper;
         prevLower = finalLower;
         prevTrend = newTrend;
         prevST = newSupertrend;
        }

      outTrend = prevTrend;
      outUpperBand = prevUpper;
      outLowerBand = prevLower;
      return prevST;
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
      if(totalBars < m_atrPeriod + shift + 10) return;

      //--- Read ATR
      m_currentATR = GetATR(shift);
      if(m_currentATR <= 0.0) return;

      // Calculate current bar's Supertrend statelessly
      double stValue = GetSupertrendStateless(shift, m_currentTrend, m_currentUpperBand, m_currentLowerBand);
      m_currentSupertrend = stValue;

      // Calculate previous bar's trend to check for signal flip
      int trendPrevious = TREND_NONE;
      double dummyUpper, dummyLower;
      GetSupertrendStateless(shift + 1, trendPrevious, dummyUpper, dummyLower);

      m_currentSignal = SIGNAL_NONE;
      if(trendPrevious != TREND_NONE && m_currentTrend != trendPrevious)
        {
         m_currentSignal = (m_currentTrend == TREND_BULLISH) ? SIGNAL_BUY : SIGNAL_SELL;
        }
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

   //--- Calculate historical Supertrend values for charting
   void              CalculateHistory(double &stValues[], int &trends[], int maxBars)
     {
      ArrayResize(stValues, maxBars);
      ArrayResize(trends, maxBars);
      ArrayInitialize(stValues, 0.0);
      ArrayInitialize(trends, 0);

      int totalBars = Bars(m_symbol, m_tf);
      if(totalBars < m_atrPeriod + maxBars + 10) return;

      for(int shift = 0; shift < maxBars; shift++)
        {
         int t = TREND_NONE;
         double ub = 0.0, lb = 0.0;
         stValues[shift] = GetSupertrendStateless(shift, t, ub, lb);
         trends[shift] = t;
        }
     }
  };

#endif // SUPERTREND_CORE_MQH
