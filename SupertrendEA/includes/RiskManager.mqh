//+------------------------------------------------------------------+
//|                                                  RiskManager.mqh |
//|                                                        Meet Shah |
//|                                      https://www.metatrader5.com |
//+------------------------------------------------------------------+
#property copyright "Meet Shah"
#property link      "https://www.metatrader5.com"
#property version   "1.00"

#include "Constants.mqh"
#include "Logger.mqh"

//+------------------------------------------------------------------+
//| CRiskManager class                                               |
//+------------------------------------------------------------------+
class CRiskManager
  {
private:
   double               m_max_dd_usd;
   bool                 m_close_on_max_dd;
   ENUM_LADDER_LOT_MODE m_lot_mode;
   double               m_fixed_lot;
   string               m_lot_sequence;
   double               m_martingale_mult;
   double               m_auto_risk_pct;
   
   double               m_seq_lots[];
   
   ENUM_SL_MODE         m_sl_mode;
   int                  m_fixed_sl_pts;
   double               m_atr_sl_mult;
   
   CLogger              *m_logger;
   
   void                 ParseLotSequence();

public:
                        CRiskManager(double max_dd, bool close_on_dd, 
                                     ENUM_LADDER_LOT_MODE mode, double fixed_lot, string seq, double mart_mult, double auto_risk,
                                     ENUM_SL_MODE sl_mode, int fixed_sl, double atr_mult, CLogger *logger);
                       ~CRiskManager();
                       
   bool                 CheckMaxDrawdown(double current_floating_pl);
   double               GetLotForLevel(int ladder_index, double entry_price, double sl_price);
   double               CalculateStopLoss(ENUM_TREND_DIRECTION dir, double entry_price, double st_value, double current_atr);
  };

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CRiskManager::CRiskManager(double max_dd, bool close_on_dd, 
                           ENUM_LADDER_LOT_MODE mode, double fixed_lot, string seq, double mart_mult, double auto_risk,
                           ENUM_SL_MODE sl_mode, int fixed_sl, double atr_mult, CLogger *logger)
  {
   m_max_dd_usd = max_dd;
   m_close_on_max_dd = close_on_dd;
   m_lot_mode = mode;
   m_fixed_lot = fixed_lot;
   m_lot_sequence = seq;
   m_martingale_mult = mart_mult;
   m_auto_risk_pct = auto_risk;
   
   m_sl_mode = sl_mode;
   m_fixed_sl_pts = fixed_sl;
   m_atr_sl_mult = atr_mult;
   
   m_logger = logger;
   
   if(m_lot_mode == LOT_SEQUENCE)
      ParseLotSequence();
  }

//+------------------------------------------------------------------+
//| Destructor                                                       |
//+------------------------------------------------------------------+
CRiskManager::~CRiskManager()
  {
  }

//+------------------------------------------------------------------+
//| Parse comma-separated lot sequence                               |
//+------------------------------------------------------------------+
void CRiskManager::ParseLotSequence()
  {
   string elements[];
   int count = StringSplit(m_lot_sequence, ',', elements);
   ArrayResize(m_seq_lots, count);
   for(int i=0; i<count; i++)
     {
      m_seq_lots[i] = StringToDouble(elements[i]);
     }
   if(count == 0)
     {
      ArrayResize(m_seq_lots, 1);
      m_seq_lots[0] = m_fixed_lot; // fallback
     }
  }

//+------------------------------------------------------------------+
//| Check max drawdown                                               |
//+------------------------------------------------------------------+
bool CRiskManager::CheckMaxDrawdown(double current_floating_pl)
  {
   if(m_close_on_max_dd && m_max_dd_usd > 0)
     {
      if(current_floating_pl < 0 && MathAbs(current_floating_pl) >= m_max_dd_usd)
        {
         m_logger.AlertMsg("Max Drawdown limit reached! PnL: $" + DoubleToString(current_floating_pl, 2));
         return true; // Breached
        }
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Get Lot size for the current ladder index (0-based)              |
//+------------------------------------------------------------------+
double CRiskManager::GetLotForLevel(int ladder_index, double entry_price, double sl_price)
  {
   double lot = m_fixed_lot;
   
   switch(m_lot_mode)
     {
      case LOT_FIXED:
         lot = m_fixed_lot;
         break;
         
      case LOT_SEQUENCE:
        {
         int sz = ArraySize(m_seq_lots);
         if(sz > 0)
           {
            if(ladder_index < sz) lot = m_seq_lots[ladder_index];
            else lot = m_seq_lots[sz-1]; // repeat last
           }
        }
        break;
        
      case LOT_MARTINGALE:
         lot = m_fixed_lot * MathPow(m_martingale_mult, ladder_index);
         break;
         
      case LOT_AUTO_RISK:
        {
         double balance = AccountInfoDouble(ACCOUNT_BALANCE);
         double risk_amount = balance * (m_auto_risk_pct / 100.0);
         double tick_val = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
         double tick_sz = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
         if(tick_sz > 0 && tick_val > 0 && sl_price != 0 && sl_price != entry_price)
           {
            double sl_points = MathAbs(entry_price - sl_price) / tick_sz;
            double lot_calc = risk_amount / (sl_points * tick_val);
            
            double min_lot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
            double max_lot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
            double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
            
            lot = MathFloor(lot_calc / step) * step;
            if(lot < min_lot) lot = min_lot;
            if(lot > max_lot) lot = max_lot;
           }
         else lot = m_fixed_lot; // fallback
        }
        break;
     }
     
   // Normalize lot size
   double min_lot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double max_lot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   lot = MathFloor(lot / step) * step;
   if(lot < min_lot) lot = min_lot;
   if(lot > max_lot) lot = max_lot;
   
   return NormalizeDouble(lot, 2);
  }

//+------------------------------------------------------------------+
//| Calculate dynamic Stop Loss based on selected mode               |
//+------------------------------------------------------------------+
double CRiskManager::CalculateStopLoss(ENUM_TREND_DIRECTION dir, double entry_price, double st_value, double current_atr)
  {
   double sl = 0.0;
   
   switch(m_sl_mode)
     {
      case SL_NONE:
         return 0.0;
         
      case SL_FIXED:
         if(m_fixed_sl_pts > 0)
           {
            if(dir == TREND_BULLISH)
               sl = entry_price - (m_fixed_sl_pts * _Point);
            else if(dir == TREND_BEARISH)
               sl = entry_price + (m_fixed_sl_pts * _Point);
           }
         break;
         
      case SL_BELOW_ABOVE_ST:
         sl = st_value;
         break;
         
      case SL_ATR_BASED:
         if(dir == TREND_BULLISH)
            sl = entry_price - (current_atr * m_atr_sl_mult);
         else if(dir == TREND_BEARISH)
            sl = entry_price + (current_atr * m_atr_sl_mult);
         break;
     }
     
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   if(sl > 0) sl = NormalizeDouble(sl, digits);
   
   return sl;
  }
//+------------------------------------------------------------------+
