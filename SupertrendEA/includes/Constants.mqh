//+------------------------------------------------------------------+
//|                                                    Constants.mqh |
//|                                                        Meet Shah |
//|                                      https://www.metatrader5.com |
//+------------------------------------------------------------------+
#property copyright "Meet Shah"
#property link      "https://www.metatrader5.com"
#property version   "1.00"

//--- Trend Directions
enum ENUM_TREND_DIRECTION
  {
   TREND_NONE     = 0, // No Trend
   TREND_BULLISH  = 1, // Bullish
   TREND_BEARISH  = -1 // Bearish
  };

//--- Entry Confirmation Modes
enum ENUM_ENTRY_CONFIRMATION
  {
   ENTRY_CANDLE_CLOSE = 0, // On Candle Close
   ENTRY_IMMEDIATE    = 1, // Immediate
   ENTRY_MID_CANDLE   = 2  // Mid Candle
  };

//--- First Trade Start Mode
enum ENUM_START_MODE
  {
   START_IMMEDIATELY  = 0, // Start Immediately
   START_ON_FLIP      = 1  // Wait for Trend Change
  };

//--- Bounce Confirmation Modes
enum ENUM_BOUNCE_CONFIRMATION
  {
   BOUNCE_CANDLE_CLOSE           = 0, // Candle Close
   BOUNCE_WICK_TOUCH_NEXT_CANDLE = 1  // Wick Touch + Next Candle
  };

//--- Ladder Lot Modes
enum ENUM_LADDER_LOT_MODE
  {
   LOT_FIXED      = 0, // Fixed Lot
   LOT_SEQUENCE   = 1, // Lot Sequence
   LOT_MARTINGALE = 2, // Martingale
   LOT_AUTO_RISK  = 3  // Auto Risk %
  };

//--- Take Profit Logic
enum ENUM_TP_LOGIC
  {
   TP_TREND_CHANGE = 0, // On Trend Change
   TP_FIXED        = 1, // Fixed TP
   TP_BASKET       = 2, // Basket TP
   TP_TRAILING     = 3, // Trailing
   TP_COMBINED     = 4  // Combined
  };

//--- Stop Loss Modes
enum ENUM_SL_MODE
  {
   SL_NONE           = 0, // None
   SL_FIXED          = 1, // Fixed SL
   SL_BELOW_ABOVE_ST = 2, // Below/Above Supertrend
   SL_ATR_BASED      = 3  // ATR-Based
  };

//--- Session Filter Modes
enum ENUM_SESSION_FILTER
  {
   SESSION_ALL     = 0, // All Sessions
   SESSION_LONDON  = 1, // London
   SESSION_NY      = 2, // New York
   SESSION_ASIAN   = 3, // Asian
   SESSION_OVERLAP = 4  // Overlap
  };

// (Removed ENUM_DASHBOARD_CORNER to use built-in ENUM_BASE_CORNER)
//+------------------------------------------------------------------+
