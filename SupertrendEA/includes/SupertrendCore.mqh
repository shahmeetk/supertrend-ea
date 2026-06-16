//+------------------------------------------------------------------+
//|                                              SupertrendCore.mqh |
//|                                                        Meet Shah |
//|                                      https://www.metatrader5.com |
//+------------------------------------------------------------------+
#property copyright "Meet Shah"
#property link      "https://www.metatrader5.com"
#property version   "1.00"

#include "Constants.mqh"
#include "Logger.mqh"

//+------------------------------------------------------------------+
//| CSupertrendCore class                                            |
//+------------------------------------------------------------------+
class CSupertrendCore
  {
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_period;
   int               m_atr_period;
   double            m_multiplier;
   
   int               m_atr_handle;
   double            m_atr_buffer[];
   
   bool              m_draw_line;
   color             m_bullish_color;
   color             m_bearish_color;
   int               m_line_thickness;
   string            m_prefix;
   
   // State variables
   ENUM_TREND_DIRECTION m_current_trend;
   ENUM_TREND_DIRECTION m_previous_trend;
   
   double            m_current_st_value;
   double            m_prev_st_value;
   double            m_prev_lower_band;
   double            m_prev_upper_band;
   double            m_prev_close;
   
   CLogger           *m_logger;
   
   bool              GetATR(int index, double &atr_val);
   void              DrawLineSegment(int index, double value1, double value2, ENUM_TREND_DIRECTION dir);

public:
                     CSupertrendCore(string symbol, ENUM_TIMEFRAMES period, int atr_period, double multiplier, 
                                     bool draw_line, color bull_color, color bear_color, int thickness, string prefix, CLogger *logger);
                    ~CSupertrendCore();
                    
   bool              Init();
   void              CalculateHistorical(int bars_to_calc=500);
   bool              CalculateCurrentBar(int shift); // 1 for confirmed bar, 0 for current tick
   
   ENUM_TREND_DIRECTION GetCurrentTrend()   const { return m_current_trend; }
   ENUM_TREND_DIRECTION GetPreviousTrend()  const { return m_previous_trend; }
   double               GetCurrentSTValue() const { return m_current_st_value; }
   double               GetPreviousSTValue() const { return m_prev_st_value; }
   
   //--- Mid-candle flip detection (reads bar 0 without modifying permanent state)
   bool              CheckMidCandleFlip(ENUM_TREND_DIRECTION &new_trend, double &new_st_value);
   
   void              CleanUpObjects();
  };

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CSupertrendCore::CSupertrendCore(string symbol, ENUM_TIMEFRAMES period, int atr_period, double multiplier, 
                                 bool draw_line, color bull_color, color bear_color, int thickness, string prefix, CLogger *logger)
  {
   m_symbol = symbol;
   m_period = period;
   m_atr_period = atr_period;
   m_multiplier = multiplier;
   
   m_draw_line = draw_line;
   m_bullish_color = bull_color;
   m_bearish_color = bear_color;
   m_line_thickness = thickness;
   m_prefix = prefix;
   m_logger = logger;
   
   m_current_trend = TREND_NONE;
   m_previous_trend = TREND_NONE;
   m_current_st_value = 0.0;
   m_prev_st_value = 0.0;
   m_prev_lower_band = 0.0;
   m_prev_upper_band = 0.0;
   m_prev_close = 0.0;
   
   m_atr_handle = INVALID_HANDLE;
   ArraySetAsSeries(m_atr_buffer, true);
  }

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CSupertrendCore::~CSupertrendCore()
  {
   if(m_atr_handle != INVALID_HANDLE)
      IndicatorRelease(m_atr_handle);
      
   if(m_draw_line)
      CleanUpObjects();
  }

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+
bool CSupertrendCore::Init()
  {
   m_atr_handle = iATR(m_symbol, m_period, m_atr_period);
   if(m_atr_handle == INVALID_HANDLE)
     {
      m_logger.Error("Failed to create ATR indicator handle.");
      return false;
     }
   m_logger.Info("SupertrendCore initialized successfully.");
   return true;
  }

//+------------------------------------------------------------------+
//| Get ATR value                                                    |
//+------------------------------------------------------------------+
bool CSupertrendCore::GetATR(int index, double &atr_val)
  {
   if(CopyBuffer(m_atr_handle, 0, index, 1, m_atr_buffer) <= 0)
      return false;
   atr_val = m_atr_buffer[0];
   return true;
  }

//+------------------------------------------------------------------+
//| Calculate historical data for charting and state                 |
//+------------------------------------------------------------------+
void CSupertrendCore::CalculateHistorical(int bars_to_calc)
  {
   if(bars_to_calc > iBars(m_symbol, m_period))
      bars_to_calc = iBars(m_symbol, m_period) - 1;
      
   m_current_trend = TREND_BULLISH;
   m_prev_lower_band = 0;
   m_prev_upper_band = 0;
   m_prev_close = 0;
   m_current_st_value = 0;
   
   double atr_val;
   for(int i = bars_to_calc; i >= 1; i--)
     {
      double high = iHigh(m_symbol, m_period, i);
      double low = iLow(m_symbol, m_period, i);
      double close = iClose(m_symbol, m_period, i);
      
      if(!GetATR(i, atr_val)) continue;
      
      double median = (high + low) / 2.0;
      double upperBand = median + (m_multiplier * atr_val);
      double lowerBand = median - (m_multiplier * atr_val);
      
      double finalLower = lowerBand;
      if(m_prev_lower_band != 0 && (lowerBand < m_prev_lower_band) && m_prev_close > m_prev_lower_band)
         finalLower = m_prev_lower_band;
         
      double finalUpper = upperBand;
      if(m_prev_upper_band != 0 && (upperBand > m_prev_upper_band) && m_prev_close < m_prev_upper_band)
         finalUpper = m_prev_upper_band;
         
      m_prev_st_value = m_current_st_value;
      if(i == bars_to_calc)
        {
         m_current_trend = TREND_BULLISH;
         m_current_st_value = finalLower;
         m_prev_st_value = finalLower;
        }
      else
        {
         if(m_current_trend == TREND_BEARISH && close > finalUpper)
           {
            m_current_trend = TREND_BULLISH;
            m_current_st_value = finalLower;
           }
         else if(m_current_trend == TREND_BULLISH && close < finalLower)
           {
            m_current_trend = TREND_BEARISH;
            m_current_st_value = finalUpper;
           }
         else
           {
            if(m_current_trend == TREND_BEARISH) m_current_st_value = finalUpper;
            else m_current_st_value = finalLower;
           }
        }
        
      if(m_draw_line && i < bars_to_calc)
        {
         DrawLineSegment(i, m_prev_st_value, m_current_st_value, m_current_trend);
        }
        
      m_prev_lower_band = finalLower;
      m_prev_upper_band = finalUpper;
      m_prev_close = close;
      m_previous_trend = m_current_trend;
     }
  }

//+------------------------------------------------------------------+
//| Calculate for a specific bar shift                               |
//+------------------------------------------------------------------+
bool CSupertrendCore::CalculateCurrentBar(int shift)
  {
   double high = iHigh(m_symbol, m_period, shift);
   double low = iLow(m_symbol, m_period, shift);
   double close = iClose(m_symbol, m_period, shift);
   
   double atr_val;
   if(!GetATR(shift, atr_val)) return false;
   
   double median = (high + low) / 2.0;
   double upperBand = median + (m_multiplier * atr_val);
   double lowerBand = median - (m_multiplier * atr_val);
   
   double finalLower = lowerBand;
   if(m_prev_lower_band != 0 && (lowerBand < m_prev_lower_band) && m_prev_close > m_prev_lower_band)
      finalLower = m_prev_lower_band;
      
   double finalUpper = upperBand;
   if(m_prev_upper_band != 0 && (upperBand > m_prev_upper_band) && m_prev_close < m_prev_upper_band)
      finalUpper = m_prev_upper_band;
      
   m_previous_trend = m_current_trend;
   m_prev_st_value = m_current_st_value;
   
   if(m_current_trend == TREND_BEARISH && close > finalUpper)
     {
      m_current_trend = TREND_BULLISH;
      m_current_st_value = finalLower;
     }
   else if(m_current_trend == TREND_BULLISH && close < finalLower)
     {
      m_current_trend = TREND_BEARISH;
      m_current_st_value = finalUpper;
     }
   else
     {
      if(m_current_trend == TREND_BEARISH) m_current_st_value = finalUpper;
      else m_current_st_value = finalLower;
     }
     
   if(m_draw_line)
      DrawLineSegment(shift, m_prev_st_value, m_current_st_value, m_current_trend);
      
   m_prev_lower_band = finalLower;
   m_prev_upper_band = finalUpper;
   m_prev_close = close;
   
   return true;
  }

//+------------------------------------------------------------------+
//| Check for mid-candle trend flip on bar 0 (tick-level)            |
//| Evaluates the FORMING candle without altering confirmed state.   |
//| Returns true if the current bar 0 would flip the trend.          |
//+------------------------------------------------------------------+
bool CSupertrendCore::CheckMidCandleFlip(ENUM_TREND_DIRECTION &new_trend, double &new_st_value)
  {
   // Only check if we already have a confirmed trend
   if(m_current_trend == TREND_NONE) return false;
   
   double high = iHigh(m_symbol, m_period, 0);
   double low  = iLow(m_symbol, m_period, 0);
   double close = iClose(m_symbol, m_period, 0);
   
   double atr_val;
   if(!GetATR(0, atr_val)) return false;
   
   double median = (high + low) / 2.0;
   double upperBand = median + (m_multiplier * atr_val);
   double lowerBand = median - (m_multiplier * atr_val);
   
   // Apply band continuity using the last confirmed bar's bands
   double finalLower = lowerBand;
   if(m_prev_lower_band != 0 && (lowerBand < m_prev_lower_band) && m_prev_close > m_prev_lower_band)
      finalLower = m_prev_lower_band;
      
   double finalUpper = upperBand;
   if(m_prev_upper_band != 0 && (upperBand > m_prev_upper_band) && m_prev_close < m_prev_upper_band)
      finalUpper = m_prev_upper_band;
   
   // Check if bar 0's close would trigger a flip
   if(m_current_trend == TREND_BULLISH && close < finalLower)
     {
      new_trend = TREND_BEARISH;
      new_st_value = finalUpper;
      return true;
     }
   else if(m_current_trend == TREND_BEARISH && close > finalUpper)
     {
      new_trend = TREND_BULLISH;
      new_st_value = finalLower;
      return true;
     }
   
   return false;
  }


//+------------------------------------------------------------------+
//| Draw line segment                                                |
//+------------------------------------------------------------------+
void CSupertrendCore::DrawLineSegment(int index, double value1, double value2, ENUM_TREND_DIRECTION dir)
  {
   datetime time1 = iTime(m_symbol, m_period, index+1);
   datetime time2 = iTime(m_symbol, m_period, index);
   string obj_name = m_prefix + "ST_Line_" + IntegerToString(time2);
   
   if(ObjectFind(0, obj_name) < 0)
     {
      ObjectCreate(0, obj_name, OBJ_TREND, 0, time1, value1, time2, value2);
      ObjectSetInteger(0, obj_name, OBJPROP_RAY_RIGHT, false);
      ObjectSetInteger(0, obj_name, OBJPROP_WIDTH, m_line_thickness);
      ObjectSetInteger(0, obj_name, OBJPROP_BACK, true);
     }
   else
     {
      ObjectMove(0, obj_name, 0, time1, value1);
      ObjectMove(0, obj_name, 1, time2, value2);
     }
     
   color clr = (dir == TREND_BULLISH) ? m_bullish_color : m_bearish_color;
   ObjectSetInteger(0, obj_name, OBJPROP_COLOR, clr);
  }

//+------------------------------------------------------------------+
//| Clean up chart objects                                           |
//+------------------------------------------------------------------+
void CSupertrendCore::CleanUpObjects()
  {
   ObjectsDeleteAll(0, m_prefix + "ST_Line_");
  }
//+------------------------------------------------------------------+
