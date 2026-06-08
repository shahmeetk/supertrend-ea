//+------------------------------------------------------------------+
//|  Constants.mqh — Shared signal and trend constants               |
//|  SupertrendEA_MT5  v1.0.0                                        |
//|                                                                  |
//|  Include this in any .mqh file that uses SIGNAL_* / TREND_*     |
//|  Provides include-guard safety for multi-file compilation.       |
//+------------------------------------------------------------------+
#ifndef CONSTANTS_MQH
#define CONSTANTS_MQH

//--- Signal direction constants
#define SIGNAL_NONE   0
#define SIGNAL_BUY    1
#define SIGNAL_SELL   2

//--- Trend state constants
#define TREND_BULLISH  1
#define TREND_BEARISH -1
#define TREND_NONE     0

//--- Close modes
enum ENUM_CLOSE_MODE
  {
   CLOSE_SINGLE = 0,
   CLOSE_BASKET = 1
  };

//--- Exit modes
enum ENUM_EXIT_MODE
  {
   EXIT_ON_TREND_CHANGE = 0, // Exit ONLY on Trend Change
   EXIT_ON_TP_SL        = 1  // Exit on TP/SL (Normal)
  };

#endif // CONSTANTS_MQH
